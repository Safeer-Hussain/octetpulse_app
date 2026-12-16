import '../entities/dispatch_task.dart';
import '../entities/field_agent.dart';
import '../entities/route_waypoint.dart';

abstract class DispatchRepository {
  Future<List<FieldAgent>> getFieldAgents();
  Future<List<DispatchTask>> getDispatchTasks();
  Future<void> updateAgentLocation(
    String agentId,
    double lat,
    double lng,
    double speed,
  );
  Future<DispatchTask> assignTask(DispatchTask task);
  Future<DispatchTask> updateTaskStatus(String taskId, String status);

  Future<List<DispatchWaypoint>> getWaypoints({String? agentId});
  Future<DispatchWaypoint> addWaypoint(DispatchWaypoint waypoint);
  Future<void> saveOptimizedWaypoints(
    String agentId,
    List<DispatchWaypoint> orderedWaypoints,
    List<List<double>> polylineCoordinates,
    int totalEtaMins,
  );
  Future<DispatchWaypoint> toggleWaypointCompletion(
    String waypointId,
    bool isCompleted,
  );
  Future<void> deleteWaypoint(String waypointId);
}
