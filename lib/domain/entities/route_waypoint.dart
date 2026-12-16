import 'package:equatable/equatable.dart';

/// Represents a scheduled enterprise field visit stop assigned to an agent.
class DispatchWaypoint extends Equatable {
  final String id;
  final String agentId;
  final String clientName;
  final String address;
  final double latitude;
  final double longitude;
  final String priority; // 'Critical', 'High', 'Standard'
  final int estimatedServiceMins;
  final int sequenceOrder;
  final bool isCompleted;
  final double distanceFromPrevKm;
  final int cumulativeEtaMins;

  const DispatchWaypoint({
    required this.id,
    required this.agentId,
    required this.clientName,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.priority,
    this.estimatedServiceMins = 25,
    this.sequenceOrder = 0,
    this.isCompleted = false,
    this.distanceFromPrevKm = 0.0,
    this.cumulativeEtaMins = 0,
  });

  DispatchWaypoint copyWith({
    String? id,
    String? agentId,
    String? clientName,
    String? address,
    double? latitude,
    double? longitude,
    String? priority,
    int? estimatedServiceMins,
    int? sequenceOrder,
    bool? isCompleted,
    double? distanceFromPrevKm,
    int? cumulativeEtaMins,
  }) {
    return DispatchWaypoint(
      id: id ?? this.id,
      agentId: agentId ?? this.agentId,
      clientName: clientName ?? this.clientName,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      priority: priority ?? this.priority,
      estimatedServiceMins: estimatedServiceMins ?? this.estimatedServiceMins,
      sequenceOrder: sequenceOrder ?? this.sequenceOrder,
      isCompleted: isCompleted ?? this.isCompleted,
      distanceFromPrevKm: distanceFromPrevKm ?? this.distanceFromPrevKm,
      cumulativeEtaMins: cumulativeEtaMins ?? this.cumulativeEtaMins,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'agentId': agentId,
      'clientName': clientName,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'priority': priority,
      'estimatedServiceMins': estimatedServiceMins,
      'sequenceOrder': sequenceOrder,
      'isCompleted': isCompleted ? 1 : 0,
      'distanceFromPrevKm': distanceFromPrevKm,
      'cumulativeEtaMins': cumulativeEtaMins,
    };
  }

  factory DispatchWaypoint.fromMap(Map<String, dynamic> map) {
    return DispatchWaypoint(
      id: map['id'] as String,
      agentId: map['agentId'] as String,
      clientName: map['clientName'] as String,
      address: map['address'] as String,
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      priority: map['priority'] as String,
      estimatedServiceMins: (map['estimatedServiceMins'] as num).toInt(),
      sequenceOrder: (map['sequenceOrder'] as num).toInt(),
      isCompleted: (map['isCompleted'] as num) == 1,
      distanceFromPrevKm:
          (map['distanceFromPrevKm'] as num?)?.toDouble() ?? 0.0,
      cumulativeEtaMins: (map['cumulativeEtaMins'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  List<Object?> get props => [
    id,
    agentId,
    clientName,
    address,
    latitude,
    longitude,
    priority,
    estimatedServiceMins,
    sequenceOrder,
    isCompleted,
    distanceFromPrevKm,
    cumulativeEtaMins,
  ];
}

/// Summary and ordered path computed by the offline Dijkstra + TSP route optimizer.
class OptimizedRoutePlan extends Equatable {
  final String agentId;
  final List<DispatchWaypoint> orderedWaypoints;
  final double totalDistanceKm;
  final double unoptimizedDistanceKm;
  final double distanceSavedKm;
  final int totalTravelTimeMins;
  final int totalMissionDurationMins;
  final double estimatedFuelLiters;
  final double estimatedFuelCostUsd;
  final List<List<double>> polylineCoordinates;
  final String algorithmUsed;
  final bool isOptimized;

  const OptimizedRoutePlan({
    required this.agentId,
    this.orderedWaypoints = const [],
    this.totalDistanceKm = 0.0,
    this.unoptimizedDistanceKm = 0.0,
    this.distanceSavedKm = 0.0,
    this.totalTravelTimeMins = 0,
    this.totalMissionDurationMins = 0,
    this.estimatedFuelLiters = 0.0,
    this.estimatedFuelCostUsd = 0.0,
    this.polylineCoordinates = const [],
    this.algorithmUsed = 'Dijkstra Corridor + 2-Opt TSP',
    this.isOptimized = false,
  });

  double get savingsPercent {
    if (unoptimizedDistanceKm <= 0.001 || distanceSavedKm <= 0) return 0.0;
    return (distanceSavedKm / unoptimizedDistanceKm) * 100.0;
  }

  @override
  List<Object?> get props => [
    agentId,
    orderedWaypoints,
    totalDistanceKm,
    unoptimizedDistanceKm,
    distanceSavedKm,
    totalTravelTimeMins,
    totalMissionDurationMins,
    estimatedFuelLiters,
    estimatedFuelCostUsd,
    polylineCoordinates,
    algorithmUsed,
    isOptimized,
  ];
}

/// Represents a road intersection node in the offline arterial road network graph.
class RoadNetworkNode extends Equatable {
  final String id;
  final String label;
  final double latitude;
  final double longitude;

  const RoadNetworkNode({
    required this.id,
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object?> get props => [id, label, latitude, longitude];
}

/// Represents a directed weighted edge in the arterial road network graph.
class RoadNetworkEdge extends Equatable {
  final String toNodeId;
  final double weightKm;

  const RoadNetworkEdge({required this.toNodeId, required this.weightKm});

  @override
  List<Object?> get props => [toNodeId, weightKm];
}

/// Output of a Dijkstra shortest-path query on a road network graph.
class CorridorPathResult extends Equatable {
  final List<String> nodeIds;
  final double totalDistanceKm;
  final bool reachable;

  const CorridorPathResult({
    required this.nodeIds,
    required this.totalDistanceKm,
    required this.reachable,
  });

  @override
  List<Object?> get props => [nodeIds, totalDistanceKm, reachable];
}
