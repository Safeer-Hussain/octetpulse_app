import 'package:equatable/equatable.dart';

import '../../../domain/entities/ptt_channel.dart';

enum PttLoadStatus { initial, loading, loaded, error }

class PttState extends Equatable {
  final PttLoadStatus status;
  final List<PttChannel> channels;
  final PttChannel? activeChannel;
  final Map<String, PttFloorLock> floorLocksByChannel;
  final Map<String, List<PttQueueEntry>> queuesByChannel;
  final List<PttTalkSpurtLog> talkSpurtLogs;
  final PttFloorState floorState;
  final String localUserId;
  final String localUserName;
  final String localUserRole;
  final int talkSpurtElapsedMs;
  final int lastLatencyMs;
  final int waveformTick;
  final List<double> waveformLevels;
  final String? feedbackMessage;
  final String? errorMessage;

  const PttState({
    this.status = PttLoadStatus.initial,
    this.channels = const [],
    this.activeChannel,
    this.floorLocksByChannel = const {},
    this.queuesByChannel = const {},
    this.talkSpurtLogs = const [],
    this.floorState = PttFloorState.idle,
    this.localUserId = 'EMP-101',
    this.localUserName = 'Safeer Hussain',
    this.localUserRole = 'Principal Architect',
    this.talkSpurtElapsedMs = 0,
    this.lastLatencyMs = 42,
    this.waveformTick = 0,
    this.waveformLevels = const [
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
      0.12,
    ],
    this.feedbackMessage,
    this.errorMessage,
  });

  PttFloorLock? get activeFloorLock {
    final ch = activeChannel;
    if (ch == null) return null;
    return floorLocksByChannel[ch.id];
  }

  List<PttQueueEntry> get activeQueue {
    final ch = activeChannel;
    if (ch == null) return const [];
    return queuesByChannel[ch.id] ?? const [];
  }

  bool get isLocalTransmitting =>
      activeFloorLock != null && activeFloorLock!.holderId == localUserId;

  bool get isPeerTransmitting =>
      activeFloorLock != null && activeFloorLock!.holderId != localUserId;

  bool get isLocalQueued =>
      activeQueue.any((e) => e.requesterId == localUserId);

  int get localQueuePosition {
    final idx = activeQueue.indexWhere((e) => e.requesterId == localUserId);
    return idx >= 0 ? idx + 1 : 0;
  }

  int get totalQueuedCount {
    var total = 0;
    for (final list in queuesByChannel.values) {
      total += list.length;
    }
    return total;
  }

  List<PttTalkSpurtLog> get activeChannelLogs {
    final ch = activeChannel;
    if (ch == null) return const [];
    return talkSpurtLogs.where((l) => l.channelId == ch.id).toList();
  }

  bool get isHalfDuplexRxMuted => isLocalTransmitting;

  PttState copyWith({
    PttLoadStatus? status,
    List<PttChannel>? channels,
    PttChannel? activeChannel,
    Map<String, PttFloorLock>? floorLocksByChannel,
    Map<String, List<PttQueueEntry>>? queuesByChannel,
    List<PttTalkSpurtLog>? talkSpurtLogs,
    PttFloorState? floorState,
    String? localUserId,
    String? localUserName,
    String? localUserRole,
    int? talkSpurtElapsedMs,
    int? lastLatencyMs,
    int? waveformTick,
    List<double>? waveformLevels,
    String? feedbackMessage,
    String? errorMessage,
  }) {
    return PttState(
      status: status ?? this.status,
      channels: channels ?? this.channels,
      activeChannel: activeChannel ?? this.activeChannel,
      floorLocksByChannel: floorLocksByChannel ?? this.floorLocksByChannel,
      queuesByChannel: queuesByChannel ?? this.queuesByChannel,
      talkSpurtLogs: talkSpurtLogs ?? this.talkSpurtLogs,
      floorState: floorState ?? this.floorState,
      localUserId: localUserId ?? this.localUserId,
      localUserName: localUserName ?? this.localUserName,
      localUserRole: localUserRole ?? this.localUserRole,
      talkSpurtElapsedMs: talkSpurtElapsedMs ?? this.talkSpurtElapsedMs,
      lastLatencyMs: lastLatencyMs ?? this.lastLatencyMs,
      waveformTick: waveformTick ?? this.waveformTick,
      waveformLevels: waveformLevels ?? this.waveformLevels,
      feedbackMessage: feedbackMessage,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    channels,
    activeChannel,
    floorLocksByChannel,
    queuesByChannel,
    talkSpurtLogs,
    floorState,
    localUserId,
    localUserName,
    localUserRole,
    talkSpurtElapsedMs,
    lastLatencyMs,
    waveformTick,
    waveformLevels,
    feedbackMessage,
    errorMessage,
  ];
}
