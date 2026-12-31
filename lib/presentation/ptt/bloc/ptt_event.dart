import 'package:equatable/equatable.dart';

import '../../../domain/entities/ptt_channel.dart';

abstract class PttEvent extends Equatable {
  const PttEvent();

  @override
  List<Object?> get props => [];
}

class LoadPttChannelsEvent extends PttEvent {
  const LoadPttChannelsEvent();
}

class SwitchPttChannelEvent extends PttEvent {
  final String channelId;

  const SwitchPttChannelEvent(this.channelId);

  @override
  List<Object?> get props => [channelId];
}

class PressPttButtonEvent extends PttEvent {
  final String? speakerId;
  final String? speakerName;
  final String? speakerRole;
  final PttChannelPriority? priorityOverride;

  const PressPttButtonEvent({
    this.speakerId,
    this.speakerName,
    this.speakerRole,
    this.priorityOverride,
  });

  @override
  List<Object?> get props => [
    speakerId,
    speakerName,
    speakerRole,
    priorityOverride,
  ];
}

class ReleasePttButtonEvent extends PttEvent {
  final String? speakerId;

  const ReleasePttButtonEvent({this.speakerId});

  @override
  List<Object?> get props => [speakerId];
}

class CancelPttQueueEvent extends PttEvent {
  final String? requesterId;

  const CancelPttQueueEvent({this.requesterId});

  @override
  List<Object?> get props => [requesterId];
}

class SimulatePeerTransmissionEvent extends PttEvent {
  final String peerId;
  final String peerName;
  final String peerRole;
  final PttChannelPriority priority;

  const SimulatePeerTransmissionEvent({
    this.peerId = 'EMP-107',
    this.peerName = 'Hamza Sheikh',
    this.peerRole = 'Senior Field Engineer',
    this.priority = PttChannelPriority.operational,
  });

  @override
  List<Object?> get props => [peerId, peerName, peerRole, priority];
}

class SimulatePeerReleaseEvent extends PttEvent {
  const SimulatePeerReleaseEvent();
}

class PttTickEvent extends PttEvent {
  const PttTickEvent();
}

class ClearPttLogsEvent extends PttEvent {
  final bool activeChannelOnly;

  const ClearPttLogsEvent({this.activeChannelOnly = true});

  @override
  List<Object?> get props => [activeChannelOnly];
}
