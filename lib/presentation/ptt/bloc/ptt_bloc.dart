import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/entities/ptt_channel.dart';
import '../../../domain/repositories/ptt_repository.dart';
import '../../../domain/services/ptt_arbitrator.dart';
import 'ptt_event.dart';
import 'ptt_state.dart';

class PttBloc extends Bloc<PttEvent, PttState> {
  final PttRepository _repository;
  final Uuid _uuid = const Uuid();
  final DateTime Function() _nowProvider;
  Timer? _spurtTimer;

  PttBloc(this._repository, {DateTime Function()? nowProvider})
    : _nowProvider = nowProvider ?? DateTime.now,
      super(const PttState()) {
    on<LoadPttChannelsEvent>(_onLoadChannels);
    on<SwitchPttChannelEvent>(_onSwitchChannel);
    on<PressPttButtonEvent>(_onPressPtt);
    on<ReleasePttButtonEvent>(_onReleasePtt);
    on<CancelPttQueueEvent>(_onCancelQueue);
    on<SimulatePeerTransmissionEvent>(_onSimulatePeerTransmission);
    on<SimulatePeerReleaseEvent>(_onSimulatePeerRelease);
    on<PttTickEvent>(_onTick);
    on<ClearPttLogsEvent>(_onClearLogs);
  }

  Future<void> _onLoadChannels(
    LoadPttChannelsEvent event,
    Emitter<PttState> emit,
  ) async {
    emit(state.copyWith(status: PttLoadStatus.loading));
    try {
      final channels = await _repository.getChannels();
      final logs = await _repository.getTalkSpurtLogs();
      final selected = state.activeChannel != null
          ? channels.firstWhere(
              (c) => c.id == state.activeChannel!.id,
              orElse: () =>
                  channels.isNotEmpty ? channels.first : state.activeChannel!,
            )
          : (channels.isNotEmpty ? channels.first : null);

      emit(
        state.copyWith(
          status: PttLoadStatus.loaded,
          channels: channels,
          activeChannel: selected,
          talkSpurtLogs: logs,
          floorState: _computeFloorState(
            channel: selected,
            locks: state.floorLocksByChannel,
            queues: state.queuesByChannel,
            localUserId: state.localUserId,
          ),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: PttLoadStatus.error,
          errorMessage: 'Failed to load PTT radio channels: $e',
        ),
      );
    }
  }

  Future<void> _onSwitchChannel(
    SwitchPttChannelEvent event,
    Emitter<PttState> emit,
  ) async {
    final matches = state.channels.where((c) => c.id == event.channelId);
    if (matches.isEmpty) {
      emit(state.copyWith(errorMessage: 'Requested PTT channel not found.'));
      return;
    }
    final target = matches.first;
    final previous = state.activeChannel;
    if (previous?.id == target.id) return;

    var updatedLocks = Map<String, PttFloorLock>.from(
      state.floorLocksByChannel,
    );
    var updatedQueues = Map<String, List<PttQueueEntry>>.from(
      state.queuesByChannel,
    );
    var updatedLogs = List<PttTalkSpurtLog>.from(state.talkSpurtLogs);

    // Release local operator floor lock cleanly when leaving previous channel
    if (previous != null) {
      final prevLock = updatedLocks[previous.id];
      if (prevLock != null && prevLock.holderId == state.localUserId) {
        final release = PttArbitrator.releaseFloor(
          channel: previous,
          requesterId: state.localUserId,
          currentLock: prevLock,
          currentQueue: updatedQueues[previous.id] ?? const [],
          now: _nowProvider(),
          logId: _newLogId(),
          latencyMs: state.lastLatencyMs,
        );
        if (release.nextLock != null) {
          updatedLocks[previous.id] = release.nextLock!;
        } else {
          updatedLocks.remove(previous.id);
        }
        updatedQueues[previous.id] = release.remainingQueue;
        if (release.completedLog != null) {
          await _repository.logTalkSpurt(release.completedLog!);
          updatedLogs.insert(0, release.completedLog!);
        }
      }
    }

    final targetLock = updatedLocks[target.id];
    final nextFloorState = _computeFloorState(
      channel: target,
      locks: updatedLocks,
      queues: updatedQueues,
      localUserId: state.localUserId,
    );

    if (targetLock == null) {
      _stopSpurtTimer();
    } else {
      _ensureSpurtTimer();
    }

    emit(
      state.copyWith(
        activeChannel: target,
        floorLocksByChannel: updatedLocks,
        queuesByChannel: updatedQueues,
        talkSpurtLogs: updatedLogs,
        floorState: nextFloorState,
        talkSpurtElapsedMs: targetLock != null
            ? _nowProvider()
                  .difference(targetLock.acquiredAt)
                  .inMilliseconds
                  .clamp(0, PttArbitrator.maxTalkSpurtSeconds * 1000)
            : 0,
        waveformLevels: PttArbitrator.generateWaveformLevels(
          tick: state.waveformTick,
          isActive: targetLock != null,
          isEmergency: target.priority == PttChannelPriority.emergency,
        ),
        feedbackMessage:
            'Switched to ${target.name} (${target.formattedFrequency}).',
      ),
    );
  }

  Future<void> _onPressPtt(
    PressPttButtonEvent event,
    Emitter<PttState> emit,
  ) async {
    final channel = state.activeChannel;
    if (channel == null) {
      emit(
        state.copyWith(
          errorMessage: 'Select a PTT channel before transmitting.',
        ),
      );
      return;
    }

    final speakerId = event.speakerId ?? state.localUserId;
    final speakerName = event.speakerName ?? state.localUserName;
    final speakerRole = event.speakerRole ?? state.localUserRole;
    final isLocal = speakerId == state.localUserId;
    final priority = event.priorityOverride ?? channel.priority;
    final now = _nowProvider();
    final latency = _computeLatency(priority);

    final result = PttArbitrator.requestFloor(
      channel: channel,
      requesterId: speakerId,
      requesterName: speakerName,
      requesterRole: speakerRole,
      priority: priority,
      currentLock: state.floorLocksByChannel[channel.id],
      currentQueue: state.queuesByChannel[channel.id] ?? const [],
      isLocalUser: isLocal,
      now: now,
      logId: _newLogId(),
      requestId: _newRequestId(),
      latencyMs: latency,
    );

    final updatedLocks = Map<String, PttFloorLock>.from(
      state.floorLocksByChannel,
    );
    if (result.activeLock != null) {
      updatedLocks[channel.id] = result.activeLock!;
    } else {
      updatedLocks.remove(channel.id);
    }

    final updatedQueues = Map<String, List<PttQueueEntry>>.from(
      state.queuesByChannel,
    )..[channel.id] = result.queue;

    final updatedLogs = List<PttTalkSpurtLog>.from(state.talkSpurtLogs);
    if (result.preemptedLog != null) {
      await _repository.logTalkSpurt(result.preemptedLog!);
      updatedLogs.insert(0, result.preemptedLog!);
    }

    final nextFloorState = result.outcome == PttArbitrationOutcome.denied
        ? PttFloorState.denied
        : _computeFloorState(
            channel: channel,
            locks: updatedLocks,
            queues: updatedQueues,
            localUserId: state.localUserId,
          );

    if (result.activeLock != null) {
      _ensureSpurtTimer();
    }

    final isActive = result.activeLock != null;
    final nextTick = state.waveformTick + 1;

    emit(
      state.copyWith(
        floorLocksByChannel: updatedLocks,
        queuesByChannel: updatedQueues,
        talkSpurtLogs: updatedLogs,
        floorState: nextFloorState,
        talkSpurtElapsedMs:
            result.outcome == PttArbitrationOutcome.granted ||
                result.outcome == PttArbitrationOutcome.preempted
            ? 0
            : state.talkSpurtElapsedMs,
        lastLatencyMs: latency,
        waveformTick: nextTick,
        waveformLevels: PttArbitrator.generateWaveformLevels(
          tick: nextTick,
          isActive: isActive,
          isEmergency:
              result.activeLock?.priority == PttChannelPriority.emergency,
        ),
        feedbackMessage: result.outcome == PttArbitrationOutcome.denied
            ? null
            : result.message,
        errorMessage: result.outcome == PttArbitrationOutcome.denied
            ? result.message
            : null,
      ),
    );
  }

  Future<void> _onReleasePtt(
    ReleasePttButtonEvent event,
    Emitter<PttState> emit,
  ) async {
    final channel = state.activeChannel;
    if (channel == null) return;

    final speakerId = event.speakerId ?? state.localUserId;
    final currentLock = state.floorLocksByChannel[channel.id];
    final currentQueue = state.queuesByChannel[channel.id] ?? const [];

    final release = PttArbitrator.releaseFloor(
      channel: channel,
      requesterId: speakerId,
      currentLock: currentLock,
      currentQueue: currentQueue,
      now: _nowProvider(),
      logId: _newLogId(),
      latencyMs: state.lastLatencyMs,
    );

    if (!release.released) {
      return;
    }

    final updatedLocks = Map<String, PttFloorLock>.from(
      state.floorLocksByChannel,
    );
    if (release.nextLock != null) {
      updatedLocks[channel.id] = release.nextLock!;
    } else {
      updatedLocks.remove(channel.id);
    }

    final updatedQueues = Map<String, List<PttQueueEntry>>.from(
      state.queuesByChannel,
    )..[channel.id] = release.remainingQueue;

    final updatedLogs = List<PttTalkSpurtLog>.from(state.talkSpurtLogs);
    if (release.completedLog != null) {
      await _repository.logTalkSpurt(release.completedLog!);
      updatedLogs.insert(0, release.completedLog!);
    }

    final nextFloorState = _computeFloorState(
      channel: channel,
      locks: updatedLocks,
      queues: updatedQueues,
      localUserId: state.localUserId,
    );

    if (release.nextLock == null) {
      _stopSpurtTimer();
    } else {
      _ensureSpurtTimer();
    }

    emit(
      state.copyWith(
        floorLocksByChannel: updatedLocks,
        queuesByChannel: updatedQueues,
        talkSpurtLogs: updatedLogs,
        floorState: nextFloorState,
        talkSpurtElapsedMs: 0,
        waveformLevels: PttArbitrator.generateWaveformLevels(
          tick: state.waveformTick + 1,
          isActive: release.nextLock != null,
          isEmergency:
              release.nextLock?.priority == PttChannelPriority.emergency,
        ),
        feedbackMessage: release.message,
      ),
    );
  }

  void _onCancelQueue(CancelPttQueueEvent event, Emitter<PttState> emit) {
    final channel = state.activeChannel;
    if (channel == null) return;
    final targetId = event.requesterId ?? state.localUserId;
    final updatedQueue = PttArbitrator.cancelQueueRequest(
      currentQueue: state.queuesByChannel[channel.id] ?? const [],
      requesterId: targetId,
    );
    final updatedQueues = Map<String, List<PttQueueEntry>>.from(
      state.queuesByChannel,
    )..[channel.id] = updatedQueue;

    emit(
      state.copyWith(
        queuesByChannel: updatedQueues,
        floorState: _computeFloorState(
          channel: channel,
          locks: state.floorLocksByChannel,
          queues: updatedQueues,
          localUserId: state.localUserId,
        ),
        feedbackMessage: 'Removed from ${channel.name} arbitration queue.',
      ),
    );
  }

  Future<void> _onSimulatePeerTransmission(
    SimulatePeerTransmissionEvent event,
    Emitter<PttState> emit,
  ) async {
    await _onPressPtt(
      PressPttButtonEvent(
        speakerId: event.peerId,
        speakerName: event.peerName,
        speakerRole: event.peerRole,
        priorityOverride: event.priority,
      ),
      emit,
    );
  }

  Future<void> _onSimulatePeerRelease(
    SimulatePeerReleaseEvent event,
    Emitter<PttState> emit,
  ) async {
    final channel = state.activeChannel;
    if (channel == null) return;
    final lock = state.floorLocksByChannel[channel.id];
    if (lock == null || lock.holderId == state.localUserId) return;
    await _onReleasePtt(ReleasePttButtonEvent(speakerId: lock.holderId), emit);
  }

  Future<void> _onTick(PttTickEvent event, Emitter<PttState> emit) async {
    final channel = state.activeChannel;
    if (channel == null) {
      _stopSpurtTimer();
      return;
    }

    final lock = state.floorLocksByChannel[channel.id];
    if (lock == null) {
      _stopSpurtTimer();
      return;
    }

    final now = _nowProvider();
    final timeoutRelease = PttArbitrator.checkFloorTimeout(
      channel: channel,
      currentLock: lock,
      currentQueue: state.queuesByChannel[channel.id] ?? const [],
      now: now,
      logId: _newLogId(),
      latencyMs: state.lastLatencyMs,
    );

    if (timeoutRelease != null) {
      final updatedLocks = Map<String, PttFloorLock>.from(
        state.floorLocksByChannel,
      );
      if (timeoutRelease.nextLock != null) {
        updatedLocks[channel.id] = timeoutRelease.nextLock!;
      } else {
        updatedLocks.remove(channel.id);
        _stopSpurtTimer();
      }
      final updatedQueues = Map<String, List<PttQueueEntry>>.from(
        state.queuesByChannel,
      )..[channel.id] = timeoutRelease.remainingQueue;
      final updatedLogs = List<PttTalkSpurtLog>.from(state.talkSpurtLogs);
      if (timeoutRelease.completedLog != null) {
        await _repository.logTalkSpurt(timeoutRelease.completedLog!);
        updatedLogs.insert(0, timeoutRelease.completedLog!);
      }

      emit(
        state.copyWith(
          floorLocksByChannel: updatedLocks,
          queuesByChannel: updatedQueues,
          talkSpurtLogs: updatedLogs,
          floorState: _computeFloorState(
            channel: channel,
            locks: updatedLocks,
            queues: updatedQueues,
            localUserId: state.localUserId,
          ),
          talkSpurtElapsedMs: 0,
          waveformLevels: PttArbitrator.generateWaveformLevels(
            tick: state.waveformTick + 1,
            isActive: timeoutRelease.nextLock != null,
          ),
          feedbackMessage: 'Talk-spurt TTL reached. ${timeoutRelease.message}',
        ),
      );
      return;
    }

    final nextTick = state.waveformTick + 1;
    final elapsedMs = now
        .difference(lock.acquiredAt)
        .inMilliseconds
        .clamp(0, PttArbitrator.maxTalkSpurtSeconds * 1000);

    emit(
      state.copyWith(
        waveformTick: nextTick,
        talkSpurtElapsedMs: elapsedMs,
        waveformLevels: PttArbitrator.generateWaveformLevels(
          tick: nextTick,
          isActive: true,
          isEmergency: lock.priority == PttChannelPriority.emergency,
        ),
      ),
    );
  }

  Future<void> _onClearLogs(
    ClearPttLogsEvent event,
    Emitter<PttState> emit,
  ) async {
    final targetChannelId = event.activeChannelOnly
        ? state.activeChannel?.id
        : null;
    try {
      await _repository.clearTalkSpurtLogs(channelId: targetChannelId);
      final remaining = targetChannelId == null
          ? <PttTalkSpurtLog>[]
          : state.talkSpurtLogs
                .where((l) => l.channelId != targetChannelId)
                .toList();
      emit(
        state.copyWith(
          talkSpurtLogs: remaining,
          feedbackMessage: 'PTT talk-spurt history cleared.',
        ),
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to clear PTT history: $e'));
    }
  }

  PttFloorState _computeFloorState({
    required PttChannel? channel,
    required Map<String, PttFloorLock> locks,
    required Map<String, List<PttQueueEntry>> queues,
    required String localUserId,
  }) {
    if (channel == null) return PttFloorState.idle;
    final lock = locks[channel.id];
    final queue = queues[channel.id] ?? const [];
    if (lock != null) {
      if (lock.holderId == localUserId) return PttFloorState.transmitting;
      if (queue.any((e) => e.requesterId == localUserId)) {
        return PttFloorState.queued;
      }
      return PttFloorState.receiving;
    }
    return PttFloorState.idle;
  }

  int _computeLatency(PttChannelPriority priority) {
    if (priority == PttChannelPriority.emergency) return 29;
    return PttArbitrator.nominalAcquireLatencyMs;
  }

  void _ensureSpurtTimer() {
    if (_spurtTimer != null && _spurtTimer!.isActive) return;
    _spurtTimer = Timer.periodic(const Duration(milliseconds: 140), (_) {
      if (!isClosed) {
        add(const PttTickEvent());
      }
    });
  }

  void _stopSpurtTimer() {
    _spurtTimer?.cancel();
    _spurtTimer = null;
  }

  String _newLogId() => 'PTT-LOG-${_uuid.v4().substring(0, 6).toUpperCase()}';

  String _newRequestId() =>
      'PTT-REQ-${_uuid.v4().substring(0, 6).toUpperCase()}';

  @override
  Future<void> close() {
    _stopSpurtTimer();
    return super.close();
  }
}
