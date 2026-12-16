import 'dart:math';

import '../entities/route_waypoint.dart';
import 'geofence_engine.dart';

/// Offline route optimization engine combining Dijkstra shortest-path graph
/// traversal with Nearest-Neighbor + 2-Opt Travelling Salesperson (TSP) heuristics.
class RouteOptimizer {
  static const double defaultCruisingSpeedKmh = 36.0;
  static const double defaultFuelLitersPerKm = 0.095;
  static const double defaultFuelPriceUsdPerLiter = 1.08;

  /// Offline road network of major Lahore tech corridors and arterial junctions.
  static const Map<String, RoadNetworkNode> lahoreCorridorNodes = {
    'ASTP_HQ': RoadNetworkNode(
      id: 'ASTP_HQ',
      label: 'Arfa Tech Park HQ (Ferozepur Rd)',
      latitude: 31.4754,
      longitude: 74.3436,
    ),
    'KALMA': RoadNetworkNode(
      id: 'KALMA',
      label: 'Kalma Chowk Flyover',
      latitude: 31.5034,
      longitude: 74.3292,
    ),
    'MODEL_TOWN': RoadNetworkNode(
      id: 'MODEL_TOWN',
      label: 'Model Town Link Rd',
      latitude: 31.4840,
      longitude: 74.3150,
    ),
    'JOHAR_EXPO': RoadNetworkNode(
      id: 'JOHAR_EXPO',
      label: 'Johar Town Expo Center',
      latitude: 31.4680,
      longitude: 74.2680,
    ),
    'LIBERTY': RoadNetworkNode(
      id: 'LIBERTY',
      label: 'Liberty Roundabout (Gulberg III)',
      latitude: 31.5112,
      longitude: 74.3422,
    ),
    'GULBERG_BLVD': RoadNetworkNode(
      id: 'GULBERG_BLVD',
      label: 'Main Boulevard Gulberg',
      latitude: 31.5204,
      longitude: 74.3587,
    ),
    'CAVALRY': RoadNetworkNode(
      id: 'CAVALRY',
      label: 'Cavalry Ground Bridge',
      latitude: 31.5015,
      longitude: 74.3665,
    ),
    'DHA_P5': RoadNetworkNode(
      id: 'DHA_P5',
      label: 'DHA Phase 5 Ring Rd Node',
      latitude: 31.4820,
      longitude: 74.4010,
    ),
    'AIRPORT': RoadNetworkNode(
      id: 'AIRPORT',
      label: 'Allama Iqbal Airport Gateway',
      latitude: 31.5216,
      longitude: 74.4036,
    ),
    'SYSTEMS_JT': RoadNetworkNode(
      id: 'SYSTEMS_JT',
      label: 'Johar Town E-1 Commercial',
      latitude: 31.4697,
      longitude: 74.3164,
    ),
  };

  /// Undirected weighted adjacency list constructed dynamically from corridor topology.
  static Map<String, List<RoadNetworkEdge>> buildLahoreCorridorGraph() {
    const connections = <List<String>>[
      ['ASTP_HQ', 'MODEL_TOWN'],
      ['ASTP_HQ', 'KALMA'],
      ['ASTP_HQ', 'DHA_P5'],
      ['ASTP_HQ', 'SYSTEMS_JT'],
      ['MODEL_TOWN', 'SYSTEMS_JT'],
      ['MODEL_TOWN', 'KALMA'],
      ['SYSTEMS_JT', 'JOHAR_EXPO'],
      ['KALMA', 'LIBERTY'],
      ['KALMA', 'CAVALRY'],
      ['LIBERTY', 'GULBERG_BLVD'],
      ['LIBERTY', 'CAVALRY'],
      ['GULBERG_BLVD', 'CAVALRY'],
      ['GULBERG_BLVD', 'AIRPORT'],
      ['CAVALRY', 'DHA_P5'],
      ['DHA_P5', 'AIRPORT'],
    ];

    final graph = <String, List<RoadNetworkEdge>>{
      for (final id in lahoreCorridorNodes.keys) id: <RoadNetworkEdge>[],
    };

    for (final pair in connections) {
      final a = lahoreCorridorNodes[pair[0]]!;
      final b = lahoreCorridorNodes[pair[1]]!;
      final km = distanceKm(a.latitude, a.longitude, b.latitude, b.longitude);
      graph[a.id]!.add(RoadNetworkEdge(toNodeId: b.id, weightKm: km));
      graph[b.id]!.add(RoadNetworkEdge(toNodeId: a.id, weightKm: km));
    }
    return graph;
  }

  /// Calculates geodesic distance in kilometers between two geographic coordinates.
  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    return GeofenceEngine.calculateDistanceMeters(lat1, lng1, lat2, lng2) /
        1000.0;
  }

  /// Runs Dijkstra's single-source shortest path algorithm on any weighted directed graph.
  static CorridorPathResult dijkstraShortestPath({
    required Map<String, List<RoadNetworkEdge>> graph,
    required String startNodeId,
    required String targetNodeId,
  }) {
    if (!graph.containsKey(startNodeId) || !graph.containsKey(targetNodeId)) {
      return const CorridorPathResult(
        nodeIds: [],
        totalDistanceKm: double.infinity,
        reachable: false,
      );
    }

    if (startNodeId == targetNodeId) {
      return CorridorPathResult(
        nodeIds: [startNodeId],
        totalDistanceKm: 0.0,
        reachable: true,
      );
    }

    final distances = <String, double>{
      for (final node in graph.keys) node: double.infinity,
    };
    final previous = <String, String?>{};
    final unvisited = Set<String>.from(graph.keys);
    distances[startNodeId] = 0.0;

    while (unvisited.isNotEmpty) {
      String? current;
      double bestDist = double.infinity;
      for (final candidate in unvisited) {
        final d = distances[candidate] ?? double.infinity;
        if (d < bestDist) {
          bestDist = d;
          current = candidate;
        }
      }

      if (current == null || bestDist == double.infinity) {
        break;
      }

      if (current == targetNodeId) {
        break;
      }

      unvisited.remove(current);

      for (final edge in graph[current] ?? const <RoadNetworkEdge>[]) {
        if (!unvisited.contains(edge.toNodeId)) continue;
        final alt = bestDist + edge.weightKm;
        if (alt < (distances[edge.toNodeId] ?? double.infinity)) {
          distances[edge.toNodeId] = alt;
          previous[edge.toNodeId] = current;
        }
      }
    }

    final finalDist = distances[targetNodeId] ?? double.infinity;
    if (finalDist == double.infinity) {
      return const CorridorPathResult(
        nodeIds: [],
        totalDistanceKm: double.infinity,
        reachable: false,
      );
    }

    final path = <String>[];
    String? cursor = targetNodeId;
    while (cursor != null) {
      path.insert(0, cursor);
      cursor = previous[cursor];
    }

    return CorridorPathResult(
      nodeIds: path,
      totalDistanceKm: finalDist,
      reachable: true,
    );
  }

  /// Optimizes an agent's multi-stop dispatch waypoints starting from `(originLat, originLng)`.
  ///
  /// Uses Nearest-Neighbor constructive TSP followed by 2-Opt local edge swap refinement.
  /// Completed waypoints are preserved after active stops without inflating remaining transit metrics.
  static OptimizedRoutePlan optimizeMultiStopRoute({
    required String agentId,
    required double originLat,
    required double originLng,
    required List<DispatchWaypoint> waypoints,
    double averageSpeedKmh = defaultCruisingSpeedKmh,
    double fuelLitersPerKm = defaultFuelLitersPerKm,
    bool respectPriority = false,
    bool useCorridorNetwork = true,
  }) {
    final pending = waypoints.where((w) => !w.isCompleted).toList();
    final completed = waypoints.where((w) => w.isCompleted).toList();

    if (pending.isEmpty) {
      final preservedCompleted = <DispatchWaypoint>[];
      for (int i = 0; i < completed.length; i++) {
        preservedCompleted.add(
          completed[i].copyWith(
            sequenceOrder: i + 1,
            distanceFromPrevKm: 0.0,
            cumulativeEtaMins: 0,
          ),
        );
      }
      return OptimizedRoutePlan(
        agentId: agentId,
        orderedWaypoints: preservedCompleted,
        totalDistanceKm: 0.0,
        unoptimizedDistanceKm: 0.0,
        distanceSavedKm: 0.0,
        totalTravelTimeMins: 0,
        totalMissionDurationMins: 0,
        estimatedFuelLiters: 0.0,
        estimatedFuelCostUsd: 0.0,
        polylineCoordinates: [
          [originLat, originLng],
        ],
        isOptimized: waypoints.isNotEmpty,
      );
    }

    final baselineDist = _computeOpenTourDistance(
      originLat,
      originLng,
      pending,
    );

    List<DispatchWaypoint> optimizedPending;
    if (respectPriority) {
      optimizedPending = _optimizeByPriorityTiers(
        originLat: originLat,
        originLng: originLng,
        pending: pending,
      );
    } else {
      optimizedPending = _solveTspOpenPath(
        originLat: originLat,
        originLng: originLng,
        stops: pending,
      );
      // Guarantee we never return a sequence longer than the input baseline
      final optDist = _computeOpenTourDistance(
        originLat,
        originLng,
        optimizedPending,
      );
      if (baselineDist < optDist - 1e-6) {
        optimizedPending = List<DispatchWaypoint>.from(pending);
      }
    }

    final effectiveSpeed = averageSpeedKmh > 5.0
        ? averageSpeedKmh
        : defaultCruisingSpeedKmh;

    final corridorGraph = useCorridorNetwork
        ? buildLahoreCorridorGraph()
        : const <String, List<RoadNetworkEdge>>{};

    final polyline = <List<double>>[
      [originLat, originLng],
    ];

    final scoredWaypoints = <DispatchWaypoint>[];
    double prevLat = originLat;
    double prevLng = originLng;
    double cumulativeDistanceKm = 0.0;
    int cumulativeTravelMins = 0;
    int cumulativeServiceMinsBeforeStop = 0;

    for (int i = 0; i < optimizedPending.length; i++) {
      final stop = optimizedPending[i];
      double legKm;

      if (useCorridorNetwork) {
        final corridorLeg = _traceCorridorLeg(
          fromLat: prevLat,
          fromLng: prevLng,
          toLat: stop.latitude,
          toLng: stop.longitude,
          graph: corridorGraph,
        );
        legKm = corridorLeg.distanceKm;
        // Skip first coordinate if identical to prev point, always end at exact stop coordinate
        for (int ptIdx = 1; ptIdx < corridorLeg.points.length; ptIdx++) {
          polyline.add(corridorLeg.points[ptIdx]);
        }
      } else {
        legKm = distanceKm(prevLat, prevLng, stop.latitude, stop.longitude);
        polyline.add([stop.latitude, stop.longitude]);
      }

      cumulativeDistanceKm += legKm;

      final legTravelMins = legKm > 0.05
          ? max(1, ((legKm / effectiveSpeed) * 60.0).round())
          : 0;
      cumulativeTravelMins += legTravelMins;

      final etaAtStop = cumulativeTravelMins + cumulativeServiceMinsBeforeStop;
      cumulativeServiceMinsBeforeStop += stop.estimatedServiceMins;

      scoredWaypoints.add(
        stop.copyWith(
          sequenceOrder: i + 1,
          distanceFromPrevKm: double.parse(legKm.toStringAsFixed(2)),
          cumulativeEtaMins: etaAtStop,
        ),
      );

      prevLat = stop.latitude;
      prevLng = stop.longitude;
    }

    // Re-append completed stops at the end cleanly
    for (int j = 0; j < completed.length; j++) {
      scoredWaypoints.add(
        completed[j].copyWith(
          sequenceOrder: optimizedPending.length + j + 1,
          distanceFromPrevKm: 0.0,
          cumulativeEtaMins: 0,
        ),
      );
    }

    final totalDistRounded = double.parse(
      cumulativeDistanceKm.toStringAsFixed(2),
    );
    final baselineComparisonKm = max(
      totalDistRounded,
      double.parse(baselineDist.toStringAsFixed(2)),
    );
    // When corridor network adds arterial curvature, compare direct TSP saved vs direct baseline saved
    final directOptDist = _computeOpenTourDistance(
      originLat,
      originLng,
      optimizedPending,
    );
    final savedKm = double.parse(
      max(0.0, baselineDist - directOptDist).toStringAsFixed(2),
    );

    final fuelLiters = double.parse(
      (totalDistRounded * fuelLitersPerKm).toStringAsFixed(2),
    );
    final fuelCostUsd = double.parse(
      (fuelLiters * defaultFuelPriceUsdPerLiter).toStringAsFixed(2),
    );

    return OptimizedRoutePlan(
      agentId: agentId,
      orderedWaypoints: scoredWaypoints,
      totalDistanceKm: totalDistRounded,
      unoptimizedDistanceKm: baselineComparisonKm,
      distanceSavedKm: savedKm,
      totalTravelTimeMins: cumulativeTravelMins,
      totalMissionDurationMins:
          cumulativeTravelMins + cumulativeServiceMinsBeforeStop,
      estimatedFuelLiters: fuelLiters,
      estimatedFuelCostUsd: fuelCostUsd,
      polylineCoordinates: polyline,
      algorithmUsed: respectPriority
          ? 'Priority-Tiered + 2-Opt TSP'
          : (useCorridorNetwork
                ? 'Dijkstra Corridor + 2-Opt TSP'
                : 'Nearest-Neighbor + 2-Opt TSP'),
      isOptimized: true,
    );
  }

  /// Evaluates current waypoint order metrics without reordering waypoints.
  static OptimizedRoutePlan evaluateCurrentRoute({
    required String agentId,
    required double originLat,
    required double originLng,
    required List<DispatchWaypoint> waypoints,
    double averageSpeedKmh = defaultCruisingSpeedKmh,
    double fuelLitersPerKm = defaultFuelLitersPerKm,
  }) {
    final sorted = List<DispatchWaypoint>.from(waypoints)
      ..sort((a, b) => a.sequenceOrder.compareTo(b.sequenceOrder));
    final pending = sorted.where((w) => !w.isCompleted).toList();

    if (pending.isEmpty) {
      return OptimizedRoutePlan(
        agentId: agentId,
        orderedWaypoints: sorted,
        polylineCoordinates: [
          [originLat, originLng],
        ],
      );
    }

    final effectiveSpeed = averageSpeedKmh > 5.0
        ? averageSpeedKmh
        : defaultCruisingSpeedKmh;

    final polyline = <List<double>>[
      [originLat, originLng],
    ];
    double prevLat = originLat;
    double prevLng = originLng;
    double totalKm = 0.0;
    int totalTravelMins = 0;
    int totalServiceMins = 0;
    final annotated = <DispatchWaypoint>[];

    for (int i = 0; i < pending.length; i++) {
      final stop = pending[i];
      final legKm = distanceKm(prevLat, prevLng, stop.latitude, stop.longitude);
      totalKm += legKm;
      final legMins = legKm > 0.05
          ? max(1, ((legKm / effectiveSpeed) * 60.0).round())
          : 0;
      totalTravelMins += legMins;
      final eta = totalTravelMins + totalServiceMins;
      totalServiceMins += stop.estimatedServiceMins;

      annotated.add(
        stop.copyWith(
          sequenceOrder: i + 1,
          distanceFromPrevKm: double.parse(legKm.toStringAsFixed(2)),
          cumulativeEtaMins: eta,
        ),
      );
      polyline.add([stop.latitude, stop.longitude]);
      prevLat = stop.latitude;
      prevLng = stop.longitude;
    }

    final completed = sorted.where((w) => w.isCompleted).toList();
    for (int j = 0; j < completed.length; j++) {
      annotated.add(
        completed[j].copyWith(
          sequenceOrder: pending.length + j + 1,
          distanceFromPrevKm: 0.0,
          cumulativeEtaMins: 0,
        ),
      );
    }

    final totalRounded = double.parse(totalKm.toStringAsFixed(2));
    final fuelLiters = double.parse(
      (totalRounded * fuelLitersPerKm).toStringAsFixed(2),
    );
    final fuelCost = double.parse(
      (fuelLiters * defaultFuelPriceUsdPerLiter).toStringAsFixed(2),
    );

    return OptimizedRoutePlan(
      agentId: agentId,
      orderedWaypoints: annotated,
      totalDistanceKm: totalRounded,
      unoptimizedDistanceKm: totalRounded,
      distanceSavedKm: 0.0,
      totalTravelTimeMins: totalTravelMins,
      totalMissionDurationMins: totalTravelMins + totalServiceMins,
      estimatedFuelLiters: fuelLiters,
      estimatedFuelCostUsd: fuelCost,
      polylineCoordinates: polyline,
      isOptimized: false,
    );
  }

  static List<DispatchWaypoint> _optimizeByPriorityTiers({
    required double originLat,
    required double originLng,
    required List<DispatchWaypoint> pending,
  }) {
    final critical = pending.where((w) => w.priority == 'Critical').toList();
    final high = pending.where((w) => w.priority == 'High').toList();
    final standard = pending
        .where((w) => w.priority != 'Critical' && w.priority != 'High')
        .toList();

    final ordered = <DispatchWaypoint>[];
    double curLat = originLat;
    double curLng = originLng;

    for (final tier in [critical, high, standard]) {
      if (tier.isEmpty) continue;
      final tierOrdered = _solveTspOpenPath(
        originLat: curLat,
        originLng: curLng,
        stops: tier,
      );
      ordered.addAll(tierOrdered);
      curLat = tierOrdered.last.latitude;
      curLng = tierOrdered.last.longitude;
    }
    return ordered;
  }

  /// Nearest-Neighbor heuristic followed by 2-Opt edge reversal on open TSP tour.
  static List<DispatchWaypoint> _solveTspOpenPath({
    required double originLat,
    required double originLng,
    required List<DispatchWaypoint> stops,
  }) {
    if (stops.length <= 1) {
      return List<DispatchWaypoint>.from(stops);
    }

    // Step 1: Nearest Neighbor construction starting from (originLat, originLng)
    final remaining = List<DispatchWaypoint>.from(stops);
    final tour = <DispatchWaypoint>[];
    double curLat = originLat;
    double curLng = originLng;

    while (remaining.isNotEmpty) {
      int bestIdx = 0;
      double bestDist = double.infinity;
      for (int i = 0; i < remaining.length; i++) {
        final d = distanceKm(
          curLat,
          curLng,
          remaining[i].latitude,
          remaining[i].longitude,
        );
        if (d < bestDist) {
          bestDist = d;
          bestIdx = i;
        }
      }
      final next = remaining.removeAt(bestIdx);
      tour.add(next);
      curLat = next.latitude;
      curLng = next.longitude;
    }

    // Step 2: 2-Opt local search refinement (origin stays fixed before index 0)
    if (tour.length >= 2) {
      bool improved = true;
      int guard = 0;
      while (improved && guard < 100) {
        improved = false;
        guard++;
        for (int i = 0; i < tour.length - 1; i++) {
          for (int k = i + 1; k < tour.length; k++) {
            final currentDist = _computeOpenTourDistance(
              originLat,
              originLng,
              tour,
            );
            final candidate = _twoOptSwap(tour, i, k);
            final candidateDist = _computeOpenTourDistance(
              originLat,
              originLng,
              candidate,
            );
            if (candidateDist + 1e-6 < currentDist) {
              tour
                ..clear()
                ..addAll(candidate);
              improved = true;
            }
          }
        }
      }
    }

    return tour;
  }

  static List<DispatchWaypoint> _twoOptSwap(
    List<DispatchWaypoint> tour,
    int i,
    int k,
  ) {
    final result = <DispatchWaypoint>[];
    result.addAll(tour.sublist(0, i));
    final reversedSegment = tour.sublist(i, k + 1).reversed;
    result.addAll(reversedSegment);
    if (k + 1 < tour.length) {
      result.addAll(tour.sublist(k + 1));
    }
    return result;
  }

  static double _computeOpenTourDistance(
    double originLat,
    double originLng,
    List<DispatchWaypoint> stops,
  ) {
    if (stops.isEmpty) return 0.0;
    double sum = 0.0;
    double prevLat = originLat;
    double prevLng = originLng;
    for (final s in stops) {
      sum += distanceKm(prevLat, prevLng, s.latitude, s.longitude);
      prevLat = s.latitude;
      prevLng = s.longitude;
    }
    return sum;
  }

  /// Snaps two endpoints onto the nearest Lahore road corridor nodes when appropriate
  /// and runs Dijkstra shortest-path traversal so polylines follow arterial hubs.
  static ({List<List<double>> points, double distanceKm}) _traceCorridorLeg({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
    required Map<String, List<RoadNetworkEdge>> graph,
  }) {
    final directKm = distanceKm(fromLat, fromLng, toLat, toLng);
    final directPoints = <List<double>>[
      [fromLat, fromLng],
      [toLat, toLng],
    ];

    if (graph.isEmpty || directKm < 1.2) {
      return (points: directPoints, distanceKm: directKm);
    }

    final startNode = _nearestCorridorNode(fromLat, fromLng);
    final endNode = _nearestCorridorNode(toLat, toLng);

    if (startNode == null ||
        endNode == null ||
        startNode.node.id == endNode.node.id ||
        startNode.distKm > 3.5 ||
        endNode.distKm > 3.5) {
      return (points: directPoints, distanceKm: directKm);
    }

    final dijkstra = dijkstraShortestPath(
      graph: graph,
      startNodeId: startNode.node.id,
      targetNodeId: endNode.node.id,
    );

    if (!dijkstra.reachable || dijkstra.nodeIds.length < 2) {
      return (points: directPoints, distanceKm: directKm);
    }

    final stitchedKm =
        startNode.distKm + dijkstra.totalDistanceKm + endNode.distKm;

    // Avoid unnatural detours if direct corridor path is significantly longer
    if (stitchedKm > directKm * 1.35) {
      return (points: directPoints, distanceKm: directKm);
    }

    final points = <List<double>>[
      [fromLat, fromLng],
    ];
    for (final nodeId in dijkstra.nodeIds) {
      final node = lahoreCorridorNodes[nodeId];
      if (node != null) {
        final last = points.last;
        if (distanceKm(last[0], last[1], node.latitude, node.longitude) >
            0.15) {
          points.add([node.latitude, node.longitude]);
        }
      }
    }
    final lastPt = points.last;
    if (distanceKm(lastPt[0], lastPt[1], toLat, toLng) > 0.05) {
      points.add([toLat, toLng]);
    } else {
      points[points.length - 1] = [toLat, toLng];
    }

    return (points: points, distanceKm: stitchedKm);
  }

  static ({RoadNetworkNode node, double distKm})? _nearestCorridorNode(
    double lat,
    double lng,
  ) {
    RoadNetworkNode? bestNode;
    double bestDist = double.infinity;
    for (final node in lahoreCorridorNodes.values) {
      final d = distanceKm(lat, lng, node.latitude, node.longitude);
      if (d < bestDist) {
        bestDist = d;
        bestNode = node;
      }
    }
    if (bestNode == null) return null;
    return (node: bestNode, distKm: bestDist);
  }
}
