import 'dart:math';

import '../entities/ptt_channel.dart';

/// Outcome returned by [PttArbitrator] when a speaker requests floor access.
enum PttArbitrationOutcome { granted, queued, preempted, denied }

/// Immutable result of a PTT floor arbitration request.
class PttArbitrationResult {
  final PttArbitrationOutcome outcome;
  final PttFloorLock? activeLock;
  final List<PttQueueEntry> queue;
  final int? queuePosition;
  final String message;
  final PttTalkSpurtLog? preemptedLog;

  const PttArbitrationResult({
    required this.outcome,
    required this.activeLock,
    required this.queue,
    this.queuePosition,
    required this.message,
    this.preemptedLog,
  });
}

/// Immutable result of releasing or expiring a PTT floor lock.
class PttReleaseResult {
  final bool released;
  final PttFloorLock? nextLock;
  final List<PttQueueEntry> remainingQueue;
  final PttTalkSpurtLog? completedLog;
  final String message;

  const PttReleaseResult({
    required this.released,
    required this.nextLock,
    required this.remainingQueue,
    this.completedLog,
    required this.message,
  });
}

/// Deterministic half-duplex Push-to-Talk floor arbitrator.
///
/// Enforces single-speaker exclusivity per channel, priority preemption for
/// emergency traffic, priority-FIFO wait queue ordering, and talk-spurt TTL.
class PttArbitrator {
  static const int maxTalkSpurtSeconds = 30;
  static const int nominalAcquireLatencyMs = 42;
  static const int maxQueueDepth = 8;

  /// Evaluates a floor acquisition request against current lock and wait queue.
  static PttArbitrationResult requestFloor({
    required PttChannel channel,
    required String requesterId,
    required String requesterName,
    required String requesterRole,
    required PttChannelPriority priority,
    required PttFloorLock? currentLock,
    required List<PttQueueEntry> currentQueue,
    required bool isLocalUser,
    required DateTime now,
    required String logId,
    required String requestId,
    int latencyMs = nominalAcquireLatencyMs,
  }) {
    final queueCopy = List<PttQueueEntry>.from(currentQueue);

    // 1. Floor is idle or previous talk-spurt lock expired
    if (currentLock == null || currentLock.isExpired(now)) {
      queueCopy.removeWhere((e) => e.requesterId == requesterId);
      final newLock = PttFloorLock(
        channelId: channel.id,
        holderId: requesterId,
        holderName: requesterName,
        holderRole: requesterRole,
        acquiredAt: now,
        expiresAt: now.add(const Duration(seconds: maxTalkSpurtSeconds)),
        priority: priority,
        isLocalHolder: isLocalUser,
      );
      return PttArbitrationResult(
        outcome: PttArbitrationOutcome.granted,
        activeLock: newLock,
        queue: queueCopy,
        message:
            'Floor locked on ${channel.name} (${latencyMs}ms RTT). Half-duplex TX active.',
      );
    }

    // 2. Idempotent re-entry if caller already owns the lock
    if (currentLock.holderId == requesterId) {
      return PttArbitrationResult(
        outcome: PttArbitrationOutcome.granted,
        activeLock: currentLock,
        queue: queueCopy,
        message: 'You already hold the floor on ${channel.name}.',
      );
    }

    // 3. Emergency priority preempts any non-emergency transmission immediately
    if (priority == PttChannelPriority.emergency &&
        currentLock.priority != PttChannelPriority.emergency) {
      final elapsedMs = max(
        100,
        now.difference(currentLock.acquiredAt).inMilliseconds,
      );
      final preemptedLog = PttTalkSpurtLog(
        id: logId,
        channelId: channel.id,
        channelName: channel.name,
        speakerId: currentLock.holderId,
        speakerName: currentLock.holderName,
        speakerRole: currentLock.holderRole,
        startedAt: currentLock.acquiredAt,
        durationMs: elapsedMs,
        latencyMs: latencyMs,
        priority: currentLock.priority,
        wasPreempted: true,
      );

      queueCopy.removeWhere((e) => e.requesterId == requesterId);
      final emergencyLock = PttFloorLock(
        channelId: channel.id,
        holderId: requesterId,
        holderName: requesterName,
        holderRole: requesterRole,
        acquiredAt: now,
        expiresAt: now.add(const Duration(seconds: maxTalkSpurtSeconds)),
        priority: priority,
        isLocalHolder: isLocalUser,
      );

      return PttArbitrationResult(
        outcome: PttArbitrationOutcome.preempted,
        activeLock: emergencyLock,
        queue: queueCopy,
        preemptedLog: preemptedLog,
        message:
            'Emergency override granted on ${channel.name}; preempted ${currentLock.holderName}.',
      );
    }

    // 4. Channel busy: enqueue requester in priority-FIFO order (deduplicated)
    final existingIdx = queueCopy.indexWhere(
      (e) => e.requesterId == requesterId,
    );
    if (existingIdx >= 0) {
      return PttArbitrationResult(
        outcome: PttArbitrationOutcome.queued,
        activeLock: currentLock,
        queue: queueCopy,
        queuePosition: existingIdx + 1,
        message:
            'Already queued at position #${existingIdx + 1} behind ${currentLock.holderName}.',
      );
    }

    if (queueCopy.length >= maxQueueDepth) {
      return PttArbitrationResult(
        outcome: PttArbitrationOutcome.denied,
        activeLock: currentLock,
        queue: queueCopy,
        message:
            'Arbitration queue full ($maxQueueDepth max) on ${channel.name}.',
      );
    }

    queueCopy.add(
      PttQueueEntry(
        requestId: requestId,
        channelId: channel.id,
        requesterId: requesterId,
        requesterName: requesterName,
        requesterRole: requesterRole,
        priority: priority,
        requestedAt: now,
        isLocalUser: isLocalUser,
      ),
    );
    _sortQueue(queueCopy);

    final pos = queueCopy.indexWhere((e) => e.requesterId == requesterId) + 1;
    return PttArbitrationResult(
      outcome: PttArbitrationOutcome.queued,
      activeLock: currentLock,
      queue: queueCopy,
      queuePosition: pos,
      message:
          'Channel busy (${currentLock.holderName}). Queued at position #$pos.',
    );
  }

  /// Releases the active floor lock if owned by [requesterId] (or when [force] is true)
  /// and automatically promotes the highest-priority waiting entry in the queue.
  static PttReleaseResult releaseFloor({
    required PttChannel channel,
    required String requesterId,
    required PttFloorLock? currentLock,
    required List<PttQueueEntry> currentQueue,
    required DateTime now,
    required String logId,
    int latencyMs = nominalAcquireLatencyMs,
    bool force = false,
  }) {
    final queueCopy = List<PttQueueEntry>.from(currentQueue);

    if (currentLock == null) {
      return PttReleaseResult(
        released: false,
        nextLock: null,
        remainingQueue: queueCopy,
        message: 'Channel ${channel.name} is already clear.',
      );
    }

    if (!force && currentLock.holderId != requesterId) {
      return PttReleaseResult(
        released: false,
        nextLock: currentLock,
        remainingQueue: queueCopy,
        message: 'Cannot release floor locked by ${currentLock.holderName}.',
      );
    }

    final durationMs = max(
      120,
      now.difference(currentLock.acquiredAt).inMilliseconds,
    );
    final completedLog = PttTalkSpurtLog(
      id: logId,
      channelId: channel.id,
      channelName: channel.name,
      speakerId: currentLock.holderId,
      speakerName: currentLock.holderName,
      speakerRole: currentLock.holderRole,
      startedAt: currentLock.acquiredAt,
      durationMs: durationMs,
      latencyMs: latencyMs,
      priority: currentLock.priority,
      wasPreempted: false,
    );

    _sortQueue(queueCopy);
    PttFloorLock? nextLock;
    String message;

    if (queueCopy.isNotEmpty) {
      final promoted = queueCopy.removeAt(0);
      nextLock = PttFloorLock(
        channelId: channel.id,
        holderId: promoted.requesterId,
        holderName: promoted.requesterName,
        holderRole: promoted.requesterRole,
        acquiredAt: now,
        expiresAt: now.add(const Duration(seconds: maxTalkSpurtSeconds)),
        priority: promoted.priority,
        isLocalHolder: promoted.isLocalUser,
      );
      message =
          'Floor released. Promoted ${promoted.requesterName} from arbitration queue.';
    } else {
      message =
          'Floor released on ${channel.name} (${completedLog.formattedDuration}).';
    }

    return PttReleaseResult(
      released: true,
      nextLock: nextLock,
      remainingQueue: queueCopy,
      completedLog: completedLog,
      message: message,
    );
  }

  /// Removes a pending speaker request from the channel wait queue.
  static List<PttQueueEntry> cancelQueueRequest({
    required List<PttQueueEntry> currentQueue,
    required String requesterId,
  }) {
    return currentQueue.where((e) => e.requesterId != requesterId).toList();
  }

  /// Evaluates TTL expiration on [currentLock] and promotes next queued speaker if expired.
  static PttReleaseResult? checkFloorTimeout({
    required PttChannel channel,
    required PttFloorLock? currentLock,
    required List<PttQueueEntry> currentQueue,
    required DateTime now,
    required String logId,
    int latencyMs = nominalAcquireLatencyMs,
  }) {
    if (currentLock == null || !currentLock.isExpired(now)) return null;
    return releaseFloor(
      channel: channel,
      requesterId: currentLock.holderId,
      currentLock: currentLock,
      currentQueue: currentQueue,
      now: now,
      logId: logId,
      latencyMs: latencyMs,
      force: true,
    );
  }

  /// Generates smooth visual talk-spurt waveform bars for low-latency audio feedback.
  static List<double> generateWaveformLevels({
    required int tick,
    required bool isActive,
    bool isEmergency = false,
    int barCount = 20,
  }) {
    if (!isActive) {
      return List<double>.filled(barCount, 0.12);
    }
    return List<double>.generate(barCount, (idx) {
      final phase = (tick * 0.65) + (idx * 0.45);
      final envelope = sin((idx / (barCount - 1)) * pi);
      final carrier = 0.35 + (0.65 * sin(phase).abs());
      final gain = isEmergency ? 1.0 : 0.88;
      return (0.14 + (envelope * carrier * gain * 0.86)).clamp(0.12, 1.0);
    });
  }

  /// Sorts wait queue by descending priority weight, then FIFO request timestamp.
  static void _sortQueue(List<PttQueueEntry> queue) {
    queue.sort((a, b) {
      final weightCompare = b.priority.weight.compareTo(a.priority.weight);
      if (weightCompare != 0) return weightCompare;
      return a.requestedAt.compareTo(b.requestedAt);
    });
  }
}
