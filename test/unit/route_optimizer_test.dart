import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octet_pulse_app/domain/entities/field_agent.dart';
import 'package:octet_pulse_app/domain/entities/route_waypoint.dart';
import 'package:octet_pulse_app/domain/services/route_optimizer.dart';
import 'package:octet_pulse_app/presentation/tracking/bloc/dispatch_bloc.dart';
import 'package:octet_pulse_app/presentation/tracking/bloc/dispatch_event.dart';
import 'package:octet_pulse_app/presentation/tracking/bloc/dispatch_state.dart';

import '../fakes/fake_repositories.dart';

void main() {
  group('RouteOptimizer Dijkstra & TSP Unit Tests', () {
    test('dijkstraShortestPath finds optimal multi-hop weighted path', () {
      final graph = <String, List<RoadNetworkEdge>>{
        'A': const [
          RoadNetworkEdge(toNodeId: 'B', weightKm: 2.0),
          RoadNetworkEdge(toNodeId: 'C', weightKm: 10.0),
        ],
        'B': const [RoadNetworkEdge(toNodeId: 'D', weightKm: 3.0)],
        'D': const [RoadNetworkEdge(toNodeId: 'C', weightKm: 1.5)],
        'C': const [],
      };

      final res = RouteOptimizer.dijkstraShortestPath(
        graph: graph,
        startNodeId: 'A',
        targetNodeId: 'C',
      );

      expect(res.reachable, isTrue);
      expect(res.nodeIds, equals(['A', 'B', 'D', 'C']));
      expect(res.totalDistanceKm, closeTo(6.5, 1e-6));
    });

    test(
      'dijkstraShortestPath handles unreachable node and identical start/end',
      () {
        final graph = <String, List<RoadNetworkEdge>>{
          'A': const [RoadNetworkEdge(toNodeId: 'B', weightKm: 4.0)],
          'B': const [],
          'ISOLATED': const [],
        };

        final same = RouteOptimizer.dijkstraShortestPath(
          graph: graph,
          startNodeId: 'A',
          targetNodeId: 'A',
        );
        expect(same.reachable, isTrue);
        expect(same.totalDistanceKm, equals(0.0));
        expect(same.nodeIds, equals(['A']));

        final unreachable = RouteOptimizer.dijkstraShortestPath(
          graph: graph,
          startNodeId: 'A',
          targetNodeId: 'ISOLATED',
        );
        expect(unreachable.reachable, isFalse);
        expect(unreachable.totalDistanceKm, equals(double.infinity));
        expect(unreachable.nodeIds, isEmpty);
      },
    );

    test(
      'Lahore corridor road graph resolves path from ASTP_HQ to AIRPORT',
      () {
        final graph = RouteOptimizer.buildLahoreCorridorGraph();
        final result = RouteOptimizer.dijkstraShortestPath(
          graph: graph,
          startNodeId: 'ASTP_HQ',
          targetNodeId: 'AIRPORT',
        );

        expect(result.reachable, isTrue);
        expect(result.nodeIds.first, equals('ASTP_HQ'));
        expect(result.nodeIds.last, equals('AIRPORT'));
        expect(result.totalDistanceKm, greaterThan(4.0));
        expect(result.totalDistanceKm, lessThan(15.0));
      },
    );

    test('TSP Nearest-Neighbor + 2-Opt orders collinear zigzag stops monotonically', () {
      // Origin at (31.4700, 74.3400); stops placed northward along 74.3400 in scrambled order
      final scrambled = [
        const DispatchWaypoint(
          id: 'W4',
          agentId: 'AGT-01',
          clientName: 'Farthest Stop',
          address: 'Stop 4',
          latitude: 31.5500,
          longitude: 74.3400,
          priority: 'Standard',
          sequenceOrder: 1,
        ),
        const DispatchWaypoint(
          id: 'W2',
          agentId: 'AGT-01',
          clientName: 'Middle North',
          address: 'Stop 2',
          latitude: 31.5100,
          longitude: 74.3400,
          priority: 'Standard',
          sequenceOrder: 2,
        ),
        const DispatchWaypoint(
          id: 'W3',
          agentId: 'AGT-01',
          clientName: 'Upper North',
          address: 'Stop 3',
          latitude: 31.5300,
          longitude: 74.3400,
          priority: 'Standard',
          sequenceOrder: 3,
        ),
        const DispatchWaypoint(
          id: 'W1',
          agentId: 'AGT-01',
          clientName: 'Closest Stop',
          address: 'Stop 1',
          latitude: 31.4900,
          longitude: 74.3400,
          priority: 'Standard',
          sequenceOrder: 4,
        ),
      ];

      final plan = RouteOptimizer.optimizeMultiStopRoute(
        agentId: 'AGT-01',
        originLat: 31.4700,
        originLng: 74.3400,
        waypoints: scrambled,
        useCorridorNetwork: false,
      );

      expect(plan.isOptimized, isTrue);
      expect(
        plan.orderedWaypoints.map((w) => w.id).toList(),
        equals(['W1', 'W2', 'W3', 'W4']),
      );
      expect(
        plan.orderedWaypoints.map((w) => w.sequenceOrder).toList(),
        equals([1, 2, 3, 4]),
      );
      expect(plan.totalDistanceKm, lessThan(plan.unoptimizedDistanceKm));
      expect(plan.distanceSavedKm, greaterThan(5.0));
    });

    test('TSP computes accurate travel time, cumulative client ETAs, and fuel burn', () {
      final stops = [
        const DispatchWaypoint(
          id: 'A',
          agentId: 'AGT-01',
          clientName: 'Client Alpha',
          address: 'Sector A',
          latitude: 31.5000,
          longitude: 74.3400,
          priority: 'High',
          estimatedServiceMins: 20,
        ),
        const DispatchWaypoint(
          id: 'B',
          agentId: 'AGT-01',
          clientName: 'Client Beta',
          address: 'Sector B',
          latitude: 31.5300,
          longitude: 74.3400,
          priority: 'Standard',
          estimatedServiceMins: 30,
        ),
      ];

      final plan = RouteOptimizer.optimizeMultiStopRoute(
        agentId: 'AGT-01',
        originLat: 31.4700,
        originLng: 74.3400,
        waypoints: stops,
        averageSpeedKmh: 40.0,
        fuelLitersPerKm: 0.10,
        useCorridorNetwork: false,
      );

      expect(plan.orderedWaypoints.length, equals(2));
      expect(plan.orderedWaypoints[0].id, equals('A'));
      expect(plan.orderedWaypoints[1].id, equals('B'));

      // ~6.67 km total -> 0.67 L fuel
      expect(plan.totalDistanceKm, closeTo(6.67, 0.2));
      expect(
        plan.estimatedFuelLiters,
        closeTo(plan.totalDistanceKm * 0.10, 0.02),
      );
      expect(plan.estimatedFuelCostUsd, greaterThan(0.5));

      // Second stop cumulative ETA must include first stop travel + 20m service + second leg travel
      final stop1Eta = plan.orderedWaypoints[0].cumulativeEtaMins;
      final stop2Eta = plan.orderedWaypoints[1].cumulativeEtaMins;
      expect(stop1Eta, greaterThan(0));
      expect(stop2Eta, greaterThanOrEqualTo(stop1Eta + 20 + 1));
      expect(
        plan.totalMissionDurationMins,
        equals(plan.totalTravelTimeMins + 20 + 30),
      );
    });

    test('Priority-tiered TSP orders Critical before High and Standard', () {
      final stops = [
        const DispatchWaypoint(
          id: 'STD-NEAR',
          agentId: 'AGT-01',
          clientName: 'Nearby Standard',
          address: 'Next Door',
          latitude: 31.4760,
          longitude: 74.3440,
          priority: 'Standard',
        ),
        const DispatchWaypoint(
          id: 'CRIT-FAR',
          agentId: 'AGT-01',
          clientName: 'Critical Outage',
          address: 'DHA Node',
          latitude: 31.4900,
          longitude: 74.4000,
          priority: 'Critical',
        ),
        const DispatchWaypoint(
          id: 'HIGH-MID',
          agentId: 'AGT-01',
          clientName: 'High SLA',
          address: 'Gulberg',
          latitude: 31.5150,
          longitude: 74.3500,
          priority: 'High',
        ),
      ];

      final plan = RouteOptimizer.optimizeMultiStopRoute(
        agentId: 'AGT-01',
        originLat: 31.4754,
        originLng: 74.3436,
        waypoints: stops,
        respectPriority: true,
        useCorridorNetwork: false,
      );

      expect(
        plan.orderedWaypoints.map((w) => w.id).toList(),
        equals(['CRIT-FAR', 'HIGH-MID', 'STD-NEAR']),
      );
    });

    test('completed waypoints are excluded from active route metrics', () {
      final stops = [
        const DispatchWaypoint(
          id: 'DONE-1',
          agentId: 'AGT-01',
          clientName: 'Already Visited',
          address: 'Far away',
          latitude: 31.6000,
          longitude: 74.4500,
          priority: 'High',
          isCompleted: true,
        ),
        const DispatchWaypoint(
          id: 'PEND-1',
          agentId: 'AGT-01',
          clientName: 'Next Client',
          address: 'Nearby',
          latitude: 31.4854,
          longitude: 74.3436,
          priority: 'Standard',
          isCompleted: false,
        ),
      ];

      final plan = RouteOptimizer.optimizeMultiStopRoute(
        agentId: 'AGT-01',
        originLat: 31.4754,
        originLng: 74.3436,
        waypoints: stops,
        useCorridorNetwork: false,
      );

      expect(plan.orderedWaypoints.first.id, equals('PEND-1'));
      expect(plan.orderedWaypoints.last.id, equals('DONE-1'));
      expect(plan.totalDistanceKm, lessThan(2.0));
    });

    test(
      'DispatchWaypoint toMap and fromMap roundtrip preserves attributes',
      () {
        const wp = DispatchWaypoint(
          id: 'WPT-900',
          agentId: 'AGT-02',
          clientName: 'Systems HQ',
          address: 'Johar Town',
          latitude: 31.4697,
          longitude: 74.3164,
          priority: 'Critical',
          estimatedServiceMins: 40,
          sequenceOrder: 2,
          isCompleted: false,
          distanceFromPrevKm: 3.45,
          cumulativeEtaMins: 38,
        );

        final restored = DispatchWaypoint.fromMap(wp.toMap());
        expect(restored, equals(wp));
      },
    );
  });

  group('DispatchBloc Multi-Stop Route Optimization State Tests', () {
    late FakeDispatchRepository dispatchRepo;
    late FakeGeofenceRepository geofenceRepo;

    const agent = FieldAgent(
      id: 'AGT-01',
      name: 'Hamza Sheikh',
      department: 'Field Operations',
      role: 'Senior Field Engineer',
      currentLat: 31.4754,
      currentLng: 74.3436,
      speedKmh: 36.0,
      batteryLevelPercent: 88,
      isOnline: true,
      currentEtaMins: 14,
      destinationName: 'ASTP HQ',
    );

    final initialWaypoints = [
      const DispatchWaypoint(
        id: 'WPT-FAR',
        agentId: 'AGT-01',
        clientName: 'Far North Client',
        address: 'Zone C',
        latitude: 31.5400,
        longitude: 74.3436,
        priority: 'Standard',
        sequenceOrder: 1,
      ),
      const DispatchWaypoint(
        id: 'WPT-NEAR',
        agentId: 'AGT-01',
        clientName: 'Near Client',
        address: 'Zone A',
        latitude: 31.4900,
        longitude: 74.3436,
        priority: 'High',
        sequenceOrder: 2,
      ),
    ];

    setUp(() {
      dispatchRepo = FakeDispatchRepository();
      geofenceRepo = FakeGeofenceRepository();
      dispatchRepo.agents = [agent];
      dispatchRepo.waypoints = List<DispatchWaypoint>.from(initialWaypoints);
    });

    blocTest<DispatchBloc, DispatchState>(
      'optimizes agent waypoints on OptimizeAgentRouteEvent and persists sequence',
      build: () => DispatchBloc(dispatchRepo, geofenceRepo),
      act: (bloc) async {
        bloc.add(const LoadDispatchData());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const OptimizeAgentRouteEvent(agentId: 'AGT-01'));
      },
      verify: (bloc) {
        final plan = bloc.state.selectedAgentRoutePlan;
        expect(plan, isNotNull);
        expect(plan!.isOptimized, isTrue);
        expect(plan.orderedWaypoints.first.id, equals('WPT-NEAR'));
        expect(plan.orderedWaypoints.last.id, equals('WPT-FAR'));
        expect(
          bloc.state.selectedAgent?.destinationName,
          equals('Near Client'),
        );
        expect(dispatchRepo.waypoints.first.id, equals('WPT-NEAR'));
      },
    );

    blocTest<DispatchBloc, DispatchState>(
      'adds, toggles completion, and deletes waypoints',
      build: () => DispatchBloc(dispatchRepo, geofenceRepo),
      act: (bloc) async {
        bloc.add(const LoadDispatchData());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(
          const AddDispatchWaypointEvent(
            agentId: 'AGT-01',
            clientName: 'New Enterprise Stop',
            address: 'Gulberg III, Lahore',
            latitude: 31.5120,
            longitude: 74.3480,
            priority: 'Critical',
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const ToggleWaypointCompleteEvent(waypointId: 'WPT-NEAR'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const DeleteDispatchWaypointEvent(waypointId: 'WPT-FAR'));
      },
      verify: (bloc) {
        expect(bloc.state.selectedAgentWaypoints.length, equals(2));
        expect(
          bloc.state.selectedAgentWaypoints.any(
            (w) => w.clientName == 'New Enterprise Stop',
          ),
          isTrue,
        );
        final toggled = bloc.state.selectedAgentWaypoints.firstWhere(
          (w) => w.id == 'WPT-NEAR',
        );
        expect(toggled.isCompleted, isTrue);
      },
    );
  });
}
