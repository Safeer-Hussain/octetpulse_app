import 'package:equatable/equatable.dart';

/// Operational priority tier governing half-duplex PTT floor arbitration.
enum PttChannelPriority {
  standard,
  operational,
  emergency;

  int get weight {
    switch (this) {
      case PttChannelPriority.standard:
        return 1;
      case PttChannelPriority.operational:
        return 2;
      case PttChannelPriority.emergency:
        return 3;
    }
  }

  String get displayLabel {
    switch (this) {
      case PttChannelPriority.standard:
        return 'STANDARD';
      case PttChannelPriority.operational:
        return 'OPS';
      case PttChannelPriority.emergency:
        return 'EMERGENCY';
    }
  }

  static PttChannelPriority fromName(String? value) {
    return PttChannelPriority.values.firstWhere(
      (p) => p.name == value,
      orElse: () => PttChannelPriority.operational,
    );
  }
}

/// Real-time half-duplex transceiver state for the local field operator.
enum PttFloorState {
  idle,
  acquiring,
  transmitting,
  receiving,
  queued,
  denied;

  String get badgeLabel {
    switch (this) {
      case PttFloorState.idle:
        return 'CHANNEL CLEAR';
      case PttFloorState.acquiring:
        return 'ACQUIRING';
      case PttFloorState.transmitting:
        return 'TRANSMITTING';
      case PttFloorState.receiving:
        return 'RX ACTIVE';
      case PttFloorState.queued:
        return 'QUEUED';
      case PttFloorState.denied:
        return 'FLOOR DENIED';
    }
  }
}

/// Represents a dedicated half-duplex Push-to-Talk radio channel.
class PttChannel extends Equatable {
  final String id;
  final String name;
  final double frequencyMhz;
  final String description;
  final PttChannelPriority priority;
  final int activeMembersCount;
  final String cipher;

  const PttChannel({
    required this.id,
    required this.name,
    required this.frequencyMhz,
    required this.description,
    required this.priority,
    required this.activeMembersCount,
    this.cipher = 'SRTP-AES256',
  });

  String get formattedFrequency => '${frequencyMhz.toStringAsFixed(3)} MHz';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'frequencyMhz': frequencyMhz,
      'description': description,
      'priority': priority.name,
      'activeMembersCount': activeMembersCount,
      'cipher': cipher,
    };
  }

  factory PttChannel.fromMap(Map<String, dynamic> map) {
    return PttChannel(
      id: map['id'] as String,
      name: map['name'] as String,
      frequencyMhz: (map['frequencyMhz'] as num).toDouble(),
      description: map['description'] as String,
      priority: PttChannelPriority.fromName(map['priority'] as String?),
      activeMembersCount: (map['activeMembersCount'] as num).toInt(),
      cipher: map['cipher'] as String? ?? 'SRTP-AES256',
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    frequencyMhz,
    description,
    priority,
    activeMembersCount,
    cipher,
  ];
}

/// Exclusive half-duplex transmit floor lock granted to a single speaker.
class PttFloorLock extends Equatable {
  final String channelId;
  final String holderId;
  final String holderName;
  final String holderRole;
  final DateTime acquiredAt;
  final DateTime expiresAt;
  final PttChannelPriority priority;
  final bool isLocalHolder;

  const PttFloorLock({
    required this.channelId,
    required this.holderId,
    required this.holderName,
    required this.holderRole,
    required this.acquiredAt,
    required this.expiresAt,
    required this.priority,
    this.isLocalHolder = false,
  });

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  int remainingSeconds(DateTime now) {
    final diffMs = expiresAt.difference(now).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000.0).ceil();
  }

  @override
  List<Object?> get props => [
    channelId,
    holderId,
    holderName,
    holderRole,
    acquiredAt,
    expiresAt,
    priority,
    isLocalHolder,
  ];
}

/// Pending floor access request held by the PTT queue arbitrator.
class PttQueueEntry extends Equatable {
  final String requestId;
  final String channelId;
  final String requesterId;
  final String requesterName;
  final String requesterRole;
  final PttChannelPriority priority;
  final DateTime requestedAt;
  final bool isLocalUser;

  const PttQueueEntry({
    required this.requestId,
    required this.channelId,
    required this.requesterId,
    required this.requesterName,
    required this.requesterRole,
    required this.priority,
    required this.requestedAt,
    this.isLocalUser = false,
  });

  @override
  List<Object?> get props => [
    requestId,
    channelId,
    requesterId,
    requesterName,
    requesterRole,
    priority,
    requestedAt,
    isLocalUser,
  ];
}

/// Immutable audit log record for a completed half-duplex talk-spurt.
class PttTalkSpurtLog extends Equatable {
  final String id;
  final String channelId;
  final String channelName;
  final String speakerId;
  final String speakerName;
  final String speakerRole;
  final DateTime startedAt;
  final int durationMs;
  final int latencyMs;
  final PttChannelPriority priority;
  final bool wasPreempted;

  const PttTalkSpurtLog({
    required this.id,
    required this.channelId,
    required this.channelName,
    required this.speakerId,
    required this.speakerName,
    required this.speakerRole,
    required this.startedAt,
    required this.durationMs,
    required this.latencyMs,
    required this.priority,
    this.wasPreempted = false,
  });

  String get formattedDuration {
    final secs = durationMs / 1000.0;
    return '${secs.toStringAsFixed(1)}s';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'channelId': channelId,
      'channelName': channelName,
      'speakerId': speakerId,
      'speakerName': speakerName,
      'speakerRole': speakerRole,
      'startedAt': startedAt.toIso8601String(),
      'durationMs': durationMs,
      'latencyMs': latencyMs,
      'priority': priority.name,
      'wasPreempted': wasPreempted ? 1 : 0,
    };
  }

  factory PttTalkSpurtLog.fromMap(Map<String, dynamic> map) {
    return PttTalkSpurtLog(
      id: map['id'] as String,
      channelId: map['channelId'] as String,
      channelName: map['channelName'] as String,
      speakerId: map['speakerId'] as String,
      speakerName: map['speakerName'] as String,
      speakerRole: map['speakerRole'] as String,
      startedAt: DateTime.parse(map['startedAt'] as String),
      durationMs: (map['durationMs'] as num).toInt(),
      latencyMs: (map['latencyMs'] as num).toInt(),
      priority: PttChannelPriority.fromName(map['priority'] as String?),
      wasPreempted: (map['wasPreempted'] as num? ?? 0) == 1,
    );
  }

  @override
  List<Object?> get props => [
    id,
    channelId,
    channelName,
    speakerId,
    speakerName,
    speakerRole,
    startedAt,
    durationMs,
    latencyMs,
    priority,
    wasPreempted,
  ];
}
