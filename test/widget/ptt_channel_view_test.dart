import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octet_pulse_app/core/theme/app_theme.dart';
import 'package:octet_pulse_app/presentation/ptt/bloc/ptt_bloc.dart';
import 'package:octet_pulse_app/presentation/ptt/bloc/ptt_event.dart';
import 'package:octet_pulse_app/presentation/ptt/views/ptt_channel_view.dart';
import 'package:octet_pulse_app/presentation/voip/bloc/voip_bloc.dart';
import 'package:octet_pulse_app/presentation/voip/bloc/voip_event.dart';
import 'package:octet_pulse_app/presentation/voip/views/voip_hub_view.dart';

import '../fakes/fake_repositories.dart';

void main() {
  Widget createVoipSubject({
    required bool isDark,
    required FakePttRepository pttRepo,
  }) {
    final voipRepo = FakeVoipRepository();
    return MultiBlocProvider(
      providers: [
        BlocProvider<VoipBloc>(
          create: (_) =>
              VoipBloc(voipRepo)..add(const LoadVoipDirectoryAndLogs()),
        ),
        BlocProvider<PttBloc>(
          create: (_) => PttBloc(pttRepo)..add(const LoadPttChannelsEvent()),
        ),
      ],
      child: MaterialApp(
        theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: const Scaffold(body: VoipHubView()),
      ),
    );
  }

  Widget createPttSubject({required bool isDark, required PttBloc pttBloc}) {
    return BlocProvider<PttBloc>(
      create: (_) => pttBloc,
      child: MaterialApp(
        theme: isDark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: const Scaffold(body: PttChannelView()),
      ),
    );
  }

  testWidgets(
    'VoipHubView switches to PTT Walkie-Talkie channels and displays 3 tactical nets',
    (WidgetTester tester) async {
      final pttRepo = FakePttRepository();
      await tester.pumpWidget(
        createVoipSubject(isDark: true, pttRepo: pttRepo),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('PTT Walkie-Talkie'));
      await tester.pumpAndSettle();

      expect(find.text('Tactical PTT Channels'), findsOneWidget);
      expect(find.text('Gulberg Dispatch'), findsWidgets);
      expect(find.text('DHA Operations'), findsOneWidget);
      expect(find.text('Emergency Response'), findsOneWidget);
      expect(find.text('PUSH TO TALK'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PttChannelView locks and releases floor on PTT button taps and logs transmission',
    (WidgetTester tester) async {
      final pttRepo = FakePttRepository();
      final pttBloc = PttBloc(pttRepo)..add(const LoadPttChannelsEvent());

      await tester.pumpWidget(
        createPttSubject(isDark: false, pttBloc: pttBloc),
      );
      await tester.pumpAndSettle();

      // Switch to DHA Operations
      await tester.tap(find.text('DHA Operations'));
      await tester.pumpAndSettle();
      expect(pttBloc.state.activeChannel?.id, equals('PTT-DHA'));

      // Press PTT to acquire floor lock
      final pttBtn = find.byKey(const Key('ptt_primary_button'));
      await tester.ensureVisible(pttBtn);
      await tester.tap(pttBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(pttBloc.state.isLocalTransmitting, isTrue);
      expect(find.text('TRANSMITTING'), findsOneWidget);
      expect(find.text('RELEASE FLOOR'), findsOneWidget);

      // Tap again to release floor cleanly
      await tester.tap(pttBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(pttBloc.state.isLocalTransmitting, isFalse);
      expect(find.text('CHANNEL CLEAR'), findsOneWidget);
      expect(pttRepo.logs.length, equals(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PttChannelView handles peer TX queue arbitration and promotes local speaker on release',
    (WidgetTester tester) async {
      final pttRepo = FakePttRepository();
      final pttBloc = PttBloc(pttRepo)..add(const LoadPttChannelsEvent());

      await tester.pumpWidget(createPttSubject(isDark: true, pttBloc: pttBloc));
      await tester.pumpAndSettle();

      // Simulate peer occupying Gulberg Dispatch floor
      final simBtn = find.text('Sim Peer TX');
      await tester.ensureVisible(simBtn);
      await tester.tap(simBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(pttBloc.state.isPeerTransmitting, isTrue);
      expect(find.text('RX ACTIVE'), findsOneWidget);
      expect(find.text('JOIN QUEUE'), findsOneWidget);

      // Local operator taps JOIN QUEUE
      final pttBtn = find.byKey(const Key('ptt_primary_button'));
      await tester.ensureVisible(pttBtn);
      await tester.tap(pttBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(pttBloc.state.isLocalQueued, isTrue);
      expect(find.text('QUEUED #1'), findsWidgets);

      // Peer releases -> local operator promoted automatically
      final releasePeerBtn = find.text('Release Peer');
      await tester.ensureVisible(releasePeerBtn);
      await tester.tap(releasePeerBtn);
      await tester.pump(const Duration(milliseconds: 200));

      expect(pttBloc.state.isLocalTransmitting, isTrue);
      expect(find.text('TRANSMITTING'), findsOneWidget);

      // Clean release before closing bloc
      await tester.tap(pttBtn);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PttChannelView renders cleanly on 800x360 landscape viewport with zero overflow',
    (WidgetTester tester) async {
      final pttRepo = FakePttRepository();
      final pttBloc = PttBloc(pttRepo)..add(const LoadPttChannelsEvent());

      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createPttSubject(isDark: true, pttBloc: pttBloc));
      await tester.pumpAndSettle();

      expect(find.text('Tactical PTT Channels'), findsOneWidget);
      expect(find.text('PUSH TO TALK'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
