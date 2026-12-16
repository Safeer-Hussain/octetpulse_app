import 'package:equatable/equatable.dart';

import '../../../domain/entities/field_agent.dart';

abstract class DispatchEvent extends Equatable {
  const DispatchEvent();

  @override
  List<Object?> get props => [];
}

class LoadDispatchData extends DispatchEvent {
  const LoadDispatchData();
}

class ToggleSimulationEvent extends DispatchEvent {
  const ToggleSimulationEvent();
}

class SimulationTickEvent extends DispatchEvent {
  const SimulationTickEvent();
}

class SelectFieldAgentEvent extends DispatchEvent {
  final FieldAgent? agent;

  const SelectFieldAgentEvent(this.agent);

  @override
  List<Object?> get props => [agent];
}

class AssignNewTaskEvent extends DispatchEvent {
  final String agentId;
  final String agentName;
  final String title;
  final String clientName;
  final String locationAddress;
  final double latitude;
  final double longitude;
  final String priority;
  final DateTime slaDeadline;

  const AssignNewTaskEvent({
    required this.agentId,
    required this.agentName,
    required this.title,
    required this.clientName,
    required this.locationAddress,
    required this.latitude,
    required this.longitude,
    required this.priority,
    required this.slaDeadline,
  });

  @override
  List<Object?> get props => [
    agentId,
    agentName,
    title,
    clientName,
    locationAddress,
    latitude,
    longitude,
    priority,
    slaDeadline,
  ];
}

class UpdateTaskStatusEvent extends DispatchEvent {
  final String taskId;
  final String status;

  const UpdateTaskStatusEvent({required this.taskId, required this.status});

  @override
  List<Object?> get props => [taskId, status];
}

class TogglePolygonEditorEvent extends DispatchEvent {
  final bool? forceState;

  const TogglePolygonEditorEvent({this.forceState});

  @override
  List<Object?> get props => [forceState];
}

class AddPolygonVertexEvent extends DispatchEvent {
  final double latitude;
  final double longitude;

  const AddPolygonVertexEvent({
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object?> get props => [latitude, longitude];
}

class UndoPolygonVertexEvent extends DispatchEvent {
  const UndoPolygonVertexEvent();
}

class ClearPolygonDraftEvent extends DispatchEvent {
  const ClearPolygonDraftEvent();
}

class SavePolygonZoneEvent extends DispatchEvent {
  final String name;
  final String description;
  final String colorHex;

  const SavePolygonZoneEvent({
    required this.name,
    required this.description,
    this.colorHex = '#1E88E5',
  });

  @override
  List<Object?> get props => [name, description, colorHex];
}

class SetActiveGeofenceZoneEvent extends DispatchEvent {
  final String zoneId;

  const SetActiveGeofenceZoneEvent({required this.zoneId});

  @override
  List<Object?> get props => [zoneId];
}

class DeleteGeofenceZoneEvent extends DispatchEvent {
  final String zoneId;

  const DeleteGeofenceZoneEvent({required this.zoneId});

  @override
  List<Object?> get props => [zoneId];
}

class OptimizeAgentRouteEvent extends DispatchEvent {
  final String agentId;
  final bool respectPriority;

  const OptimizeAgentRouteEvent({
    required this.agentId,
    this.respectPriority = false,
  });

  @override
  List<Object?> get props => [agentId, respectPriority];
}

class AddDispatchWaypointEvent extends DispatchEvent {
  final String agentId;
  final String clientName;
  final String address;
  final double latitude;
  final double longitude;
  final String priority;
  final int estimatedServiceMins;

  const AddDispatchWaypointEvent({
    required this.agentId,
    required this.clientName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.priority,
    this.estimatedServiceMins = 25,
  });

  @override
  List<Object?> get props => [
    agentId,
    clientName,
    address,
    latitude,
    longitude,
    priority,
    estimatedServiceMins,
  ];
}

class ToggleWaypointCompleteEvent extends DispatchEvent {
  final String waypointId;

  const ToggleWaypointCompleteEvent({required this.waypointId});

  @override
  List<Object?> get props => [waypointId];
}

class DeleteDispatchWaypointEvent extends DispatchEvent {
  final String waypointId;

  const DeleteDispatchWaypointEvent({required this.waypointId});

  @override
  List<Object?> get props => [waypointId];
}

class ToggleRouteOverlayEvent extends DispatchEvent {
  final bool? forceState;

  const ToggleRouteOverlayEvent({this.forceState});

  @override
  List<Object?> get props => [forceState];
}
