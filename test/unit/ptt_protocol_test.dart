import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:octet_pulse_app/domain/entities/ptt_channel.dart';
import 'package:octet_pulse_app/domain/services/ptt_arbitrator.dart';
import 'package:octet_pulse_app/presentation/ptt/bloc/ptt_bloc.dart';
import 'package:octet_pulse_app/presentation/ptt/bloc/ptt_event.dart';
import 'package:octet_pulse_app/presentation/ptt/bloc/ptt_state.dart';

import '../fakes/fake_repositories.dart';

void main() {
  const gulbergChannel = PttChannel(
    id: 'PTT-GULBERG',
    name: 'Gulberg Dispatch',
    frequencyMhz: 446.025,
    description: 'Gulberg sector radio.',
    priority: PttChannelPriority.operational,
    activeMembersCount: 14,
  );

  const emergencyChannel = PttChannel(
    id: 'PTT-EMERGENCY',
    name: 'Emergency Response',
    frequencyMhz: 446.150,
    description: 'Emergency preemption channel.',
    priority: PttChannelPriority.emergency,
    activeMembersCount: 26,
  );

  group('PTT Entities & Serialization Tests', () {
    test('PttChannel toMap and fromMap roundtrip preserves fields', () {
      final restored = PttChannel.fromMap(gulbergChannel.toMap());
      expect(restored, equals(gulbergChannel));
      expect(restored.formattedFrequency, equals('446.025 MHz'));
    });

    test(
      'PttTalkSpurtLog toMap and fromMap roundtrip preserves attributes',
      () {
        final log = PttTalkSpurtLog(
          id: 'PTT-LOG-001',
          channelId: 'PTT-EMERGENCY',
          channelName: 'Emergency Response',
          speakerId: 'EMP-101',
          speakerName: 'Safeer Hussain',
          speakerRole: 'Principal Architect',
          startedAt: DateTime(2026, 12, 31, 14, 0, 0),
          durationMs: 3450,
          latencyMs: 29,
          priority: PttChannelPriority.emergency,
          wasPreempted: true,
        );

        final restored = PttTalkSpurtLog.fromMap(log.toMap());
        expect(restored, equals(log));
        expect(restored.formattedDuration, equals('3.5s'));
      },
    );
  });

  group('PttArbitrator Floor Control & Queue Unit Tests', () {
    final t0 = DateTime(2026, 12, 31, 12, 0, 0);

    test('grants floor lock when channel is idle', () {
      final res = PttArbitrator.requestFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-101',
        requesterName: 'Safeer Hussain',
        requesterRole: 'Principal Architect',
        priority: PttChannelPriority.operational,
        currentLock: null,
        currentQueue: const [],
        isLocalUser: true,
        now: t0,
        logId: 'L1',
        requestId: 'R1',
      );

      expect(res.outcome, equals(PttArbitrationOutcome.granted));
      expect(res.activeLock, isNotNull);
      expect(res.activeLock!.holderId, equals('EMP-101'));
      expect(res.activeLock!.isLocalHolder, isTrue);
      expect(
        res.activeLock!.remainingSeconds(t0),
        equals(PttArbitrator.maxTalkSpurtSeconds),
      );
    });

    test('idempotent re-entry preserves existing floor lock', () {
      final lock = PttFloorLock(
        channelId: gulbergChannel.id,
        holderId: 'EMP-101',
        holderName: 'Safeer Hussain',
        holderRole: 'Principal Architect',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.operational,
        isLocalHolder: true,
      );

      final res = PttArbitrator.requestFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-101',
        requesterName: 'Safeer Hussain',
        requesterRole: 'Principal Architect',
        priority: PttChannelPriority.operational,
        currentLock: lock,
        currentQueue: const [],
        isLocalUser: true,
        now: t0.add(const Duration(seconds: 2)),
        logId: 'L2',
        requestId: 'R2',
      );

      expect(res.outcome, equals(PttArbitrationOutcome.granted));
      expect(res.activeLock, equals(lock));
    });

    test('queues busy channel requests ordered by priority then FIFO', () {
      final lock = PttFloorLock(
        channelId: gulbergChannel.id,
        holderId: 'EMP-107',
        holderName: 'Hamza Sheikh',
        holderRole: 'Senior Field Engineer',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.emergency,
      );

      final r1 = PttArbitrator.requestFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-102',
        requesterName: 'Standard First',
        requesterRole: 'Engineer',
        priority: PttChannelPriority.standard,
        currentLock: lock,
        currentQueue: const [],
        isLocalUser: false,
        now: t0.add(const Duration(seconds: 1)),
        logId: 'L1',
        requestId: 'R1',
      );
      expect(r1.outcome, equals(PttArbitrationOutcome.queued));
      expect(r1.queuePosition, equals(1));

      final r2 = PttArbitrator.requestFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-103',
        requesterName: 'Ops Second',
        requesterRole: 'Lead',
        priority: PttChannelPriority.operational,
        currentLock: lock,
        currentQueue: r1.queue,
        isLocalUser: false,
        now: t0.add(const Duration(seconds: 2)),
        logId: 'L2',
        requestId: 'R2',
      );
      expect(r2.outcome, equals(PttArbitrationOutcome.queued));
      expect(r2.queuePosition, equals(1));
      expect(
        r2.queue.map((e) => e.requesterId).toList(),
        equals(['EMP-103', 'EMP-102']),
      );
    });

    test('denies new requests when arbitration queue hits max depth', () {
      final lock = PttFloorLock(
        channelId: gulbergChannel.id,
        holderId: 'HOLDER',
        holderName: 'Active Speaker',
        holderRole: 'Engineer',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.operational,
      );

      var queue = <PttQueueEntry>[];
      for (int i = 0; i < PttArbitrator.maxQueueDepth; i++) {
        queue = PttArbitrator.requestFloor(
          channel: gulbergChannel,
          requesterId: 'U-$i',
          requesterName: 'User $i',
          requesterRole: 'Ops',
          priority: PttChannelPriority.operational,
          currentLock: lock,
          currentQueue: queue,
          isLocalUser: false,
          now: t0.add(Duration(milliseconds: i * 100)),
          logId: 'L-$i',
          requestId: 'R-$i',
        ).queue;
      }

      final denied = PttArbitrator.requestFloor(
        channel: gulbergChannel,
        requesterId: 'OVERFLOW',
        requesterName: 'Extra User',
        requesterRole: 'Ops',
        priority: PttChannelPriority.operational,
        currentLock: lock,
        currentQueue: queue,
        isLocalUser: true,
        now: t0.add(const Duration(seconds: 5)),
        logId: 'L-X',
        requestId: 'R-X',
      );
      expect(denied.outcome, equals(PttArbitrationOutcome.denied));
      expect(denied.queue.length, equals(PttArbitrator.maxQueueDepth));
    });

    test('emergency priority preempts non-emergency active speaker', () {
      final opsLock = PttFloorLock(
        channelId: emergencyChannel.id,
        holderId: 'EMP-107',
        holderName: 'Hamza Sheikh',
        holderRole: 'Field Engineer',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.operational,
      );

      final res = PttArbitrator.requestFloor(
        channel: emergencyChannel,
        requesterId: 'EMP-101',
        requesterName: 'Safeer Hussain',
        requesterRole: 'Principal Architect',
        priority: PttChannelPriority.emergency,
        currentLock: opsLock,
        currentQueue: const [],
        isLocalUser: true,
        now: t0.add(const Duration(seconds: 4)),
        logId: 'L-PRE',
        requestId: 'R-PRE',
        latencyMs: 29,
      );

      expect(res.outcome, equals(PttArbitrationOutcome.preempted));
      expect(res.activeLock?.holderId, equals('EMP-101'));
      expect(res.activeLock?.priority, equals(PttChannelPriority.emergency));
      expect(res.preemptedLog?.speakerId, equals('EMP-107'));
      expect(res.preemptedLog?.wasPreempted, isTrue);
      expect(res.preemptedLog?.durationMs, equals(4000));
    });

    test('release rejects non-holder and promotes next queued peer on holder release', () {
      final holderLock = PttFloorLock(
        channelId: gulbergChannel.id,
        holderId: 'EMP-107',
        holderName: 'Hamza Sheikh',
        holderRole: 'Field Engineer',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.operational,
      );

      final waiting = [
        PttQueueEntry(
          requestId: 'REQ-1',
          channelId: gulbergChannel.id,
          requesterId: 'EMP-101',
          requesterName: 'Safeer Hussain',
          requesterRole: 'Principal Architect',
          priority: PttChannelPriority.operational,
          requestedAt: t0.add(const Duration(seconds: 1)),
          isLocalUser: true,
        ),
      ];

      final unauthorized = PttArbitrator.releaseFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-999',
        currentLock: holderLock,
        currentQueue: waiting,
        now: t0.add(const Duration(seconds: 5)),
        logId: 'LOG-NO',
      );
      expect(unauthorized.released, isFalse);
      expect(unauthorized.nextLock?.holderId, equals('EMP-107'));

      final released = PttArbitrator.releaseFloor(
        channel: gulbergChannel,
        requesterId: 'EMP-107',
        currentLock: holderLock,
        currentQueue: waiting,
        now: t0.add(const Duration(seconds: 5)),
        logId: 'LOG-OK',
      );
      expect(released.released, isTrue);
      expect(released.completedLog?.speakerId, equals('EMP-107'));
      expect(released.completedLog?.durationMs, equals(5000));
      expect(released.nextLock?.holderId, equals('EMP-101'));
      expect(released.nextLock?.isLocalHolder, isTrue);
      expect(released.remainingQueue, isEmpty);
    });

    test('checkFloorTimeout expires lock past TTL and generateWaveformLevels clamps bounds', () {
      final lock = PttFloorLock(
        channelId: gulbergChannel.id,
        holderId: 'EMP-101',
        holderName: 'Safeer Hussain',
        holderRole: 'Principal Architect',
        acquiredAt: t0,
        expiresAt: t0.add(const Duration(seconds: 30)),
        priority: PttChannelPriority.operational,
        isLocalHolder: true,
      );

      expect(
        PttArbitrator.checkFloorTimeout(
          channel: gulbergChannel,
          currentLock: lock,
          currentQueue: const [],
          now: t0.add(const Duration(seconds: 20)),
          logId: 'L1',
        ),
        isNull,
      );

      final expired = PttArbitrator.checkFloorTimeout(
        channel: gulbergChannel,
        currentLock: lock,
        currentQueue: const [],
        now: t0.add(const Duration(seconds: 31)),
        logId: 'L2',
      );
      expect(expired, isNotNull);
      expect(expired!.released, isTrue);
      expect(expired.nextLock, isNull);

      final idleBars = PttArbitrator.generateWaveformLevels(
        tick: 3,
        isActive: false,
      );
      expect(idleBars.every((v) => v == 0.12), isTrue);

      final activeBars = PttArbitrator.generateWaveformLevels(
        tick: 3,
        isActive: true,
        isEmergency: true,
      );
      expect(activeBars.length, equals(20));
      expect(activeBars.any((v) => v > 0.3), isTrue);
      expect(activeBars.every((v) => v >= 0.12 && v <= 1.0), isTrue);
    });
  });

  group('PttBloc State Transitions & Channel Switching Tests', () {
    late FakePttRepository repository;
    late DateTime clock;

    setUp(() {
      repository = FakePttRepository();
      clock = DateTime(2026, 12, 31, 13, 0, 0);
    });

    blocTest<PttBloc, PttState>(
      'loads 3 seeded channels and defaults to Gulberg Dispatch',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) => bloc.add(const LoadPttChannelsEvent()),
      verify: (bloc) {
        expect(bloc.state.status, equals(PttLoadStatus.loaded));
        expect(bloc.state.channels.length, equals(3));
        expect(bloc.state.activeChannel?.name, equals('Gulberg Dispatch'));
        expect(bloc.state.floorState, equals(PttFloorState.idle));
      },
    );

    blocTest<PttBloc, PttState>(
      'locks floor on press and logs talk-spurt on release',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) async {
        bloc.add(const LoadPttChannelsEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const PressPttButtonEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        clock = clock.add(const Duration(seconds: 3));
        bloc.add(const ReleasePttButtonEvent());
      },
      verify: (bloc) {
        expect(bloc.state.floorState, equals(PttFloorState.idle));
        expect(bloc.state.isLocalTransmitting, isFalse);
        expect(repository.logs.length, equals(1));
        expect(repository.logs.first.durationMs, equals(3000));
        expect(repository.logs.first.channelId, equals('PTT-GULBERG'));
      },
    );

    blocTest<PttBloc, PttState>(
      'switching channels while transmitting releases old lock and logs spurt',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) async {
        bloc.add(const LoadPttChannelsEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const PressPttButtonEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        clock = clock.add(const Duration(seconds: 2));
        bloc.add(const SwitchPttChannelEvent('PTT-DHA'));
      },
      verify: (bloc) {
        expect(bloc.state.activeChannel?.id, equals('PTT-DHA'));
        expect(bloc.state.floorLocksByChannel['PTT-GULBERG'], isNull);
        expect(bloc.state.floorState, equals(PttFloorState.idle));
        expect(repository.logs.length, equals(1));
        expect(repository.logs.first.channelId, equals('PTT-GULBERG'));
      },
    );

    blocTest<PttBloc, PttState>(
      'peer lock queues local press and peer release promotes local operator',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) async {
        bloc.add(const LoadPttChannelsEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const SimulatePeerTransmissionEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const PressPttButtonEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(bloc.state.floorState, equals(PttFloorState.queued));
        expect(bloc.state.localQueuePosition, equals(1));
        clock = clock.add(const Duration(seconds: 4));
        bloc.add(const SimulatePeerReleaseEvent());
      },
      verify: (bloc) {
        expect(bloc.state.floorState, equals(PttFloorState.transmitting));
        expect(bloc.state.isLocalTransmitting, isTrue);
        expect(bloc.state.activeQueue, isEmpty);
        expect(repository.logs.first.speakerId, equals('EMP-107'));
      },
    );

    blocTest<PttBloc, PttState>(
      'emergency channel local press preempts non-emergency peer speaker',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) async {
        bloc.add(const LoadPttChannelsEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const SwitchPttChannelEvent('PTT-EMERGENCY'));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(
          const SimulatePeerTransmissionEvent(
            priority: PttChannelPriority.operational,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        clock = clock.add(const Duration(seconds: 2));
        bloc.add(const PressPttButtonEvent());
      },
      verify: (bloc) {
        expect(bloc.state.isLocalTransmitting, isTrue);
        expect(
          bloc.state.activeFloorLock?.priority,
          equals(PttChannelPriority.emergency),
        );
        expect(repository.logs.first.wasPreempted, isTrue);
      },
    );

    blocTest<PttBloc, PttState>(
      'tick releases expired talk-spurt TTL automatically',
      build: () => PttBloc(repository, nowProvider: () => clock),
      act: (bloc) async {
        bloc.add(const LoadPttChannelsEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const PressPttButtonEvent());
        await Future<void>.delayed(const Duration(milliseconds: 10));
        clock = clock.add(
          const Duration(seconds: PttArbitrator.maxTalkSpurtSeconds + 1),
        );
        bloc.add(const PttTickEvent());
      },
      verify: (bloc) {
        expect(bloc.state.floorState, equals(PttFloorState.idle));
        expect(bloc.state.activeFloorLock, isNull);
        expect(repository.logs.length, equals(1));
      },
    );
  });
}
