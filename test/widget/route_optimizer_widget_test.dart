import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octet_pulse_app/core/theme/app_theme.dart';
import 'package:octet_pulse_app/domain/entities/field_agent.dart';
import 'package:octet_pulse_app/domain/entities/route_waypoint.dart';
import 'package:octet_pulse_app/presentation/tracking/bloc/dispatch_bloc.dart';
import 'package:octet_pulse_app/presentation/tracking/bloc/dispatch_event.dart';
import 'package:octet_pulse_app/presentation/tracking/views/field_tracker_view.dart';
import 'package:octet_pulse_app/presentation/voip/bloc/voip_bloc.dart';

import '../fakes/fake_repositories.dart';

void main() {
  const sampleAgent = FieldAgent(
    id: 'AGT-01',
    name: 'Hamza Sheikh',
    department: 'Field Operations',
    role: 'Senior Field Engineer',
    currentLat: 31.4754,
    currentLng: 74.3436,
    speedKmh: 40.0,
    batteryLevelPercent: 90,
    isOnline: true,
    currentEtaMins: 12,
    destinationName: 'ASTP HQ',
  );

  final sampleWaypoints = [
    const DispatchWaypoint(
      id: 'WPT-1',
      agentId: 'AGT-01',
      clientName: 'Netsol Ring Road',
      address: 'Main Ring Road, Lahore',
      latitude: 31.5204,
      longitude: 74.3587,
      priority: 'High',
      sequenceOrder: 1,
    ),
    const DispatchWaypoint(
      id: 'WPT-2',
      agentId: 'AGT-01',
      clientName: 'Liberty Exchange',
      address: 'Liberty Market, Lahore',
      latitude: 31.5112,
      longitude: 74.3422,
      priority: 'Critical',
      sequenceOrder: 2,
    ),
  ];

  Widget createSubject({required bool isDark, required DispatchBloc bloc}) {
    final fakeVoip = FakeVoipRepository();

    return MultiBlocProvider(
      providers: [
        BlocProvider<DispatchBloc>.value(value: bloc),
        BlocProvider<VoipBloc>(create: (_) => VoipBloc(fakeVoip)),
      ],
      child: MaterialApp(
        theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: const Scaffold(body: FieldTrackerView()),
      ),
    );
  }

  testWidgets(
    'FieldTrackerView renders Multi-Stop Route Optimizer card and executes optimization',
    (WidgetTester tester) async {
      final dispatchRepo = FakeDispatchRepository();
      final geofenceRepo = FakeGeofenceRepository();
      dispatchRepo.agents = [sampleAgent];
      dispatchRepo.waypoints = List<DispatchWaypoint>.from(sampleWaypoints);

      final bloc = DispatchBloc(dispatchRepo, geofenceRepo)
        ..add(const LoadDispatchData());

      await tester.pumpWidget(createSubject(isDark: true, bloc: bloc));
      await tester.pumpAndSettle();

      expect(find.textContaining('Multi-Stop Route Optimizer'), findsOneWidget);
      expect(find.text('Optimize Route'), findsOneWidget);
      expect(find.text('Add Stop'), findsOneWidget);
      expect(find.text('Netsol Ring Road'), findsOneWidget);
      expect(find.text('Liberty Exchange'), findsOneWidget);

      await tester.ensureVisible(find.text('Optimize Route'));
      await tester.tap(find.text('Optimize Route'));
      await tester.pumpAndSettle();

      expect(bloc.state.selectedAgentRoutePlan?.isOptimized, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AddWaypointModal validates fields and appends new waypoint to DispatchBloc',
    (WidgetTester tester) async {
      final dispatchRepo = FakeDispatchRepository();
      final geofenceRepo = FakeGeofenceRepository();
      dispatchRepo.agents = [sampleAgent];
      dispatchRepo.waypoints = List<DispatchWaypoint>.from(sampleWaypoints);

      final bloc = DispatchBloc(dispatchRepo, geofenceRepo)
        ..add(const LoadDispatchData());

      await tester.pumpWidget(createSubject(isDark: false, bloc: bloc));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add Stop'));
      await tester.tap(find.text('Add Stop'));
      await tester.pumpAndSettle();

      expect(find.text('Add Waypoint: Hamza Sheikh'), findsOneWidget);

      // Submit empty form to trigger validation errors
      await tester.ensureVisible(find.text('Queue Dispatch Waypoint'));
      await tester.tap(find.text('Queue Dispatch Waypoint'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter at least 3 characters for client site name'),
        findsOneWidget,
      );

      // Select preset node chip and submit cleanly
      await tester.tap(find.text('KALMA'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Queue Dispatch Waypoint'));
      await tester.tap(find.text('Queue Dispatch Waypoint'));
      await tester.pumpAndSettle();

      expect(bloc.state.selectedAgentWaypoints.length, equals(3));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FieldTrackerView with Route Optimizer renders cleanly on 800x360 landscape viewport',
    (WidgetTester tester) async {
      final dispatchRepo = FakeDispatchRepository();
      final geofenceRepo = FakeGeofenceRepository();
      dispatchRepo.agents = [sampleAgent];
      dispatchRepo.waypoints = List<DispatchWaypoint>.from(sampleWaypoints);

      final bloc = DispatchBloc(dispatchRepo, geofenceRepo)
        ..add(const LoadDispatchData());

      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(createSubject(isDark: true, bloc: bloc));
      await tester.pumpAndSettle();

      expect(find.textContaining('Multi-Stop Route Optimizer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
