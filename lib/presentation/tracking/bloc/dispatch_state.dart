import 'package:equatable/equatable.dart';

import '../../../domain/entities/dispatch_task.dart';
import '../../../domain/entities/field_agent.dart';
import '../../../domain/entities/geofence_zone.dart';
import '../../../domain/entities/route_waypoint.dart';

enum DispatchStatusState { initial, loading, loaded, error }

class DispatchState extends Equatable {
  final DispatchStatusState status;
  final List<FieldAgent> agents;
  final List<DispatchTask> tasks;
  final List<DispatchWaypoint> waypoints;
  final Map<String, OptimizedRoutePlan> routePlansByAgent;
  final bool showOptimizedRoutes;
  final FieldAgent? selectedAgent;
  final bool isSimulatingMovement;
  final int simulationStep;
  final List<GeofenceZone> geofenceZones;
  final GeofenceZone? activeGeofenceZone;
  final bool isPolygonEditorActive;
  final List<List<double>> draftPolygonVertices;
  final String? feedbackMessage;
  final String? errorMessage;

  const DispatchState({
    this.status = DispatchStatusState.initial,
    this.agents = const [],
    this.tasks = const [],
    this.waypoints = const [],
    this.routePlansByAgent = const {},
    this.showOptimizedRoutes = true,
    this.selectedAgent,
    this.isSimulatingMovement = false,
    this.simulationStep = 0,
    this.geofenceZones = const [],
    this.activeGeofenceZone,
    this.isPolygonEditorActive = false,
    this.draftPolygonVertices = const [],
    this.feedbackMessage,
    this.errorMessage,
  });

  DispatchTask? get selectedAgentTask {
    if (selectedAgent == null || selectedAgent!.activeTaskId == null) {
      return null;
    }
    try {
      return tasks.firstWhere((t) => t.id == selectedAgent!.activeTaskId);
    } catch (_) {
      return null;
    }
  }

  List<DispatchWaypoint> waypointsForAgent(String agentId) {
    final list = waypoints.where((w) => w.agentId == agentId).toList();
    list.sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    return list;
  }

  List<DispatchWaypoint> get selectedAgentWaypoints {
    if (selectedAgent == null) return const [];
    return waypointsForAgent(selectedAgent!.id);
  }

  OptimizedRoutePlan? get selectedAgentRoutePlan {
    if (selectedAgent == null) return null;
    return routePlansByAgent[selectedAgent!.id];
  }

  bool isAgentInsideActiveGeofence(FieldAgent agent) {
    if (activeGeofenceZone == null || activeGeofenceZone!.vertices.length < 3) {
      return true;
    }
    return activeGeofenceZone!.containsPoint(
      agent.currentLat,
      agent.currentLng,
    );
  }

  DispatchState copyWith({
    DispatchStatusState? status,
    List<FieldAgent>? agents,
    List<DispatchTask>? tasks,
    List<DispatchWaypoint>? waypoints,
    Map<String, OptimizedRoutePlan>? routePlansByAgent,
    bool? showOptimizedRoutes,
    FieldAgent? selectedAgent,
    bool clearSelectedAgent = false,
    bool? isSimulatingMovement,
    int? simulationStep,
    List<GeofenceZone>? geofenceZones,
    GeofenceZone? activeGeofenceZone,
    bool clearActiveGeofenceZone = false,
    bool? isPolygonEditorActive,
    List<List<double>>? draftPolygonVertices,
    String? feedbackMessage,
    String? errorMessage,
  }) {
    return DispatchState(
      status: status ?? this.status,
      agents: agents ?? this.agents,
      tasks: tasks ?? this.tasks,
      waypoints: waypoints ?? this.waypoints,
      routePlansByAgent: routePlansByAgent ?? this.routePlansByAgent,
      showOptimizedRoutes: showOptimizedRoutes ?? this.showOptimizedRoutes,
      selectedAgent: clearSelectedAgent
          ? null
          : (selectedAgent ?? this.selectedAgent),
      isSimulatingMovement: isSimulatingMovement ?? this.isSimulatingMovement,
      simulationStep: simulationStep ?? this.simulationStep,
      geofenceZones: geofenceZones ?? this.geofenceZones,
      activeGeofenceZone: clearActiveGeofenceZone
          ? null
          : (activeGeofenceZone ?? this.activeGeofenceZone),
      isPolygonEditorActive:
          isPolygonEditorActive ?? this.isPolygonEditorActive,
      draftPolygonVertices: draftPolygonVertices ?? this.draftPolygonVertices,
      feedbackMessage: feedbackMessage,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    agents,
    tasks,
    waypoints,
    routePlansByAgent,
    showOptimizedRoutes,
    selectedAgent,
    isSimulatingMovement,
    simulationStep,
    geofenceZones,
    activeGeofenceZone,
    isPolygonEditorActive,
    draftPolygonVertices,
    feedbackMessage,
    errorMessage,
  ];
}
