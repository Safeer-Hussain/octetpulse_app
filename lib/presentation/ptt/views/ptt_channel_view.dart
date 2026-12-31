import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/app_feedback.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../domain/entities/ptt_channel.dart';
import '../../../domain/services/ptt_arbitrator.dart';
import '../bloc/ptt_bloc.dart';
import '../bloc/ptt_event.dart';
import '../bloc/ptt_state.dart';

class PttChannelView extends StatelessWidget {
  const PttChannelView({super.key});

  String _formatSpurtElapsed(int ms) {
    final secs = ms ~/ 1000;
    final tenths = (ms % 1000) ~/ 100;
    final mins = (secs ~/ 60).toString().padLeft(2, '0');
    final remSecs = (secs % 60).toString().padLeft(2, '0');
    return '$mins:$remSecs.$tenths';
  }

  Color _stateBgColor(ColorScheme colorScheme, PttState state) {
    if (state.isLocalTransmitting) {
      return state.activeFloorLock?.priority == PttChannelPriority.emergency
          ? colorScheme.errorContainer
          : colorScheme.primaryContainer;
    }
    if (state.isLocalQueued) return colorScheme.tertiaryContainer;
    if (state.isPeerTransmitting) return colorScheme.secondaryContainer;
    if (state.floorState == PttFloorState.denied) {
      return colorScheme.errorContainer;
    }
    return colorScheme.surfaceContainerHighest;
  }

  Color _stateFgColor(ColorScheme colorScheme, PttState state) {
    if (state.isLocalTransmitting) {
      return state.activeFloorLock?.priority == PttChannelPriority.emergency
          ? colorScheme.onErrorContainer
          : colorScheme.onPrimaryContainer;
    }
    if (state.isLocalQueued) return colorScheme.onTertiaryContainer;
    if (state.isPeerTransmitting) return colorScheme.onSecondaryContainer;
    if (state.floorState == PttFloorState.denied) {
      return colorScheme.onErrorContainer;
    }
    return colorScheme.onSurfaceVariant;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PttBloc, PttState>(
      listener: (context, state) {
        if (state.feedbackMessage != null) {
          AppFeedback.showInfo(context, state.feedbackMessage!);
        }
        if (state.errorMessage != null) {
          AppFeedback.showError(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        final isLandscape =
            MediaQuery.of(context).orientation == Orientation.landscape;

        if (isLandscape) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTransceiverCard(context, state, compact: true),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildChannelSelectorCard(context, state, compact: true),
                      const SizedBox(height: 10),
                      _buildArbitrationQueueCard(context, state),
                      const SizedBox(height: 10),
                      _buildTalkSpurtLogCard(context, state),
                      const SizedBox(height: 60),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildChannelSelectorCard(context, state, compact: false),
              const SizedBox(height: 12),
              _buildTransceiverCard(context, state, compact: false),
              const SizedBox(height: 12),
              _buildArbitrationQueueCard(context, state),
              const SizedBox(height: 12),
              _buildTalkSpurtLogCard(context, state),
              const SizedBox(height: 80),
            ],
          ),
        );
      },
    );
  }

  Widget _buildChannelSelectorCard(
    BuildContext context,
    PttState state, {
    required bool compact,
  }) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 10 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.settings_input_antenna,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Tactical PTT Channels',
                      style: TextStyle(
                        fontSize: compact ? 12 : 14,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'HALF-DUPLEX',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (state.channels.isEmpty)
              Text(
                'Loading field radio channels...',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Column(
                children: state.channels.map((ch) {
                  final isSelected = state.activeChannel?.id == ch.id;
                  final isEmergency =
                      ch.priority == PttChannelPriority.emergency;
                  final channelLock = state.floorLocksByChannel[ch.id];
                  final queueLen =
                      (state.queuesByChannel[ch.id] ?? const []).length;

                  final accentColor = isEmergency
                      ? colorScheme.error
                      : colorScheme.primary;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () {
                        context.read<PttBloc>().add(
                          SwitchPttChannelEvent(ch.id),
                        );
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 10 : 12,
                          vertical: compact ? 8 : 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isEmergency
                                    ? colorScheme.errorContainer.withValues(
                                        alpha: 0.38,
                                      )
                                    : colorScheme.primaryContainer.withValues(
                                        alpha: 0.35,
                                      ))
                              : colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? accentColor
                                : colorScheme.outlineVariant,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: compact ? 14 : 16,
                              backgroundColor: isSelected
                                  ? accentColor
                                  : colorScheme.surfaceContainerHighest,
                              child: Icon(
                                isEmergency
                                    ? Icons.warning_amber_rounded
                                    : Icons.cell_tower,
                                size: compact ? 14 : 16,
                                color: isSelected
                                    ? (isEmergency
                                          ? colorScheme.onError
                                          : colorScheme.onPrimary)
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        ch.name,
                                        style: TextStyle(
                                          fontSize: compact ? 12 : 13,
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.onSurface,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isEmergency
                                              ? colorScheme.errorContainer
                                              : colorScheme.secondaryContainer,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          ch.priority.displayLabel,
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.bold,
                                            color: isEmergency
                                                ? colorScheme.onErrorContainer
                                                : colorScheme
                                                      .onSecondaryContainer,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${ch.formattedFrequency} • ${ch.activeMembersCount} units • ${ch.cipher}',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontFamily: 'monospace',
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            if (channelLock != null || queueLen > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  channelLock != null
                                      ? (queueLen > 0
                                            ? 'TX Q:$queueLen'
                                            : 'BUSY')
                                      : 'Q:$queueLen',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransceiverCard(
    BuildContext context,
    PttState state, {
    required bool compact,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final channel = state.activeChannel;
    final lock = state.activeFloorLock;
    final isEmergencyChannel =
        channel?.priority == PttChannelPriority.emergency;
    final isTx = state.isLocalTransmitting;
    final isRx = state.isPeerTransmitting;
    final isQueued = state.isLocalQueued;

    final statusBg = _stateBgColor(colorScheme, state);
    final statusFg = _stateFgColor(colorScheme, state);
    final activeBarColor = isTx
        ? (lock?.priority == PttChannelPriority.emergency
              ? colorScheme.error
              : colorScheme.primary)
        : (isRx ? colorScheme.secondary : colorScheme.outlineVariant);

    final ttlProgress = lock != null
        ? (1.0 -
                  (state.talkSpurtElapsedMs /
                      (PttArbitrator.maxTalkSpurtSeconds * 1000.0)))
              .clamp(0.0, 1.0)
        : 0.0;

    final buttonColor = isTx
        ? (isEmergencyChannel ? colorScheme.error : colorScheme.primary)
        : (isEmergencyChannel && isRx
              ? colorScheme.error
              : (isQueued
                    ? colorScheme.tertiary
                    : colorScheme.secondaryContainer));
    final buttonFg = isTx
        ? (isEmergencyChannel ? colorScheme.onError : colorScheme.onPrimary)
        : (isEmergencyChannel && isRx
              ? colorScheme.onError
              : (isQueued
                    ? colorScheme.onTertiary
                    : colorScheme.onSecondaryContainer));

    final pttLabel = isTx
        ? 'RELEASE FLOOR'
        : (isEmergencyChannel && isRx
              ? 'OVERRIDE TX'
              : (isQueued
                    ? 'QUEUED #${state.localQueuePosition}'
                    : (isRx ? 'JOIN QUEUE' : 'PUSH TO TALK')));

    return Card(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isTx
                            ? Icons.mic
                            : (isRx
                                  ? Icons.hearing
                                  : (isQueued
                                        ? Icons.hourglass_top
                                        : Icons.radio)),
                        size: 13,
                        color: statusFg,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isQueued
                            ? 'QUEUED #${state.localQueuePosition}'
                            : state.floorState.badgeLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.4,
                          color: statusFg,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${state.lastLatencyMs} ms RTT • ${state.isHalfDuplexRxMuted ? 'RX MUTED' : 'RX OPEN'}',
                    style: TextStyle(
                      fontSize: 10,
                      fontFamily: 'monospace',
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 8 : 12),
            Text(
              channel?.name ?? 'No Channel Selected',
              style: TextStyle(
                fontSize: compact ? 15 : 17,
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurface,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              lock != null
                  ? 'Active Speaker: ${lock.holderName} (${lock.holderRole})'
                  : (channel?.description ??
                        'Select a tactical radio channel to acquire transmit floor.'),
              style: TextStyle(
                fontSize: compact ? 10 : 11,
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            SizedBox(height: compact ? 8 : 14),
            // Low-latency visual talk-spurt equalizer
            Container(
              height: compact ? 36 : 48,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: lock != null
                      ? activeBarColor.withValues(alpha: 0.5)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: state.waveformLevels.map((amp) {
                  final maxH = compact ? 22.0 : 34.0;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 110),
                        height: (amp * maxH).clamp(4.0, maxH),
                        decoration: BoxDecoration(
                          color: activeBarColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            if (lock != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: ttlProgress,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
                color: activeBarColor,
                backgroundColor: colorScheme.surfaceContainerHighest,
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Talk-Spurt: ${_formatSpurtElapsed(state.talkSpurtElapsedMs)}',
                    style: TextStyle(
                      fontSize: 10,
                      fontFamily: 'monospace',
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'TTL ${PttArbitrator.maxTalkSpurtSeconds}s max',
                    style: TextStyle(
                      fontSize: 10,
                      fontFamily: 'monospace',
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
            SizedBox(height: compact ? 10 : 16),
            // Primary tactile PTT Hold-to-Talk & Tap Latch Control
            Center(
              child: _PttTransmitButton(
                compact: compact,
                enabled: channel != null,
                isTx: isTx,
                isRx: isRx,
                isQueued: isQueued,
                buttonColor: buttonColor,
                buttonFg: buttonFg,
                label: pttLabel,
                onPressLock: () {
                  context.read<PttBloc>().add(const PressPttButtonEvent());
                },
                onReleaseLock: () {
                  context.read<PttBloc>().add(const ReleasePttButtonEvent());
                },
                onCancelQueue: () {
                  context.read<PttBloc>().add(const CancelPttQueueEvent());
                },
              ),
            ),
            SizedBox(height: compact ? 8 : 12),
            // Queue Arbitrator & Field Peer Simulation Controls
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                if (!isPeerActive(state))
                  OutlinedButton.icon(
                    onPressed: channel == null
                        ? null
                        : () {
                            context.read<PttBloc>().add(
                              const SimulatePeerTransmissionEvent(
                                peerId: 'EMP-107',
                                peerName: 'Hamza Sheikh',
                                peerRole: 'Senior Field Engineer',
                                priority: PttChannelPriority.operational,
                              ),
                            );
                          },
                    icon: const Icon(Icons.record_voice_over, size: 15),
                    label: const Text(
                      'Sim Peer TX',
                      style: TextStyle(fontSize: 11),
                    ),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: () {
                      context.read<PttBloc>().add(
                        const SimulatePeerReleaseEvent(),
                      );
                    },
                    icon: const Icon(Icons.voice_over_off, size: 15),
                    label: const Text(
                      'Release Peer',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                if (isQueued)
                  TextButton.icon(
                    onPressed: () {
                      context.read<PttBloc>().add(const CancelPttQueueEvent());
                    },
                    icon: const Icon(Icons.exit_to_app, size: 15),
                    label: const Text(
                      'Leave Queue',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
                if (isTx)
                  TextButton.icon(
                    onPressed: () {
                      context.read<PttBloc>().add(
                        const ReleasePttButtonEvent(),
                      );
                    },
                    icon: const Icon(Icons.lock_open, size: 15),
                    label: const Text(
                      'Release Lock',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool isPeerActive(PttState state) => state.isPeerTransmitting;

  Widget _buildArbitrationQueueCard(BuildContext context, PttState state) {
    final colorScheme = Theme.of(context).colorScheme;
    final queue = state.activeQueue;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.queue, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Floor Arbitration Queue (${queue.length})',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  'Max ${PttArbitrator.maxQueueDepth}',
                  style: TextStyle(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (queue.isEmpty)
              Text(
                'No speakers waiting for the transmit floor on this channel.',
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: queue.length,
                separatorBuilder: (_, _) =>
                    Divider(color: colorScheme.outlineVariant, height: 10),
                itemBuilder: (ctx, idx) {
                  final entry = queue[idx];
                  final isEmerg =
                      entry.priority == PttChannelPriority.emergency;
                  return Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: isEmerg
                            ? colorScheme.errorContainer
                            : colorScheme.tertiaryContainer,
                        child: Text(
                          '${idx + 1}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isEmerg
                                ? colorScheme.onErrorContainer
                                : colorScheme.onTertiaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.isLocalUser
                                  ? '${entry.requesterName} (You)'
                                  : entry.requesterName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              '${entry.requesterRole} • ${entry.priority.displayLabel}',
                              style: TextStyle(
                                fontSize: 10,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remove from queue',
                        icon: Icon(
                          Icons.close,
                          size: 16,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () {
                          context.read<PttBloc>().add(
                            CancelPttQueueEvent(requesterId: entry.requesterId),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTalkSpurtLogCard(BuildContext context, PttState state) {
    final colorScheme = Theme.of(context).colorScheme;
    final logs = state.activeChannelLogs;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.history, size: 18, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Talk-Spurt Audit Log (${logs.length})',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                if (logs.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      context.read<PttBloc>().add(const ClearPttLogsEvent());
                    },
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Clear', style: TextStyle(fontSize: 11)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (logs.isEmpty)
              Text(
                'No recorded talk-spurts yet on this channel.',
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length > 6 ? 6 : logs.length,
                separatorBuilder: (_, _) =>
                    Divider(color: colorScheme.outlineVariant, height: 10),
                itemBuilder: (ctx, idx) {
                  final log = logs[idx];
                  return Row(
                    children: [
                      Icon(
                        log.wasPreempted
                            ? Icons.priority_high
                            : Icons.graphic_eq,
                        size: 16,
                        color: log.wasPreempted
                            ? colorScheme.error
                            : colorScheme.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  log.speakerName,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                if (log.wasPreempted)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.errorContainer,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      'PREEMPTED',
                                      style: TextStyle(
                                        fontSize: 8,
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.onErrorContainer,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              '${AppFormatters.formatTime(log.startedAt)} • ${log.priority.displayLabel} • ${log.latencyMs}ms',
                              style: TextStyle(
                                fontSize: 10,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        log.formattedDuration,
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                          color: colorScheme.primary,
                        ),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _PttTransmitButton extends StatefulWidget {
  final bool compact;
  final bool enabled;
  final bool isTx;
  final bool isRx;
  final bool isQueued;
  final Color buttonColor;
  final Color buttonFg;
  final String label;
  final VoidCallback onPressLock;
  final VoidCallback onReleaseLock;
  final VoidCallback onCancelQueue;

  const _PttTransmitButton({
    required this.compact,
    required this.enabled,
    required this.isTx,
    required this.isRx,
    required this.isQueued,
    required this.buttonColor,
    required this.buttonFg,
    required this.label,
    required this.onPressLock,
    required this.onReleaseLock,
    required this.onCancelQueue,
  });

  @override
  State<_PttTransmitButton> createState() => _PttTransmitButtonState();
}

class _PttTransmitButtonState extends State<_PttTransmitButton> {
  DateTime? _downAt;
  bool _startedTxOnDown = false;

  void _handlePointerDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    _downAt = DateTime.now();
    _startedTxOnDown = false;
    if (!widget.isTx && !widget.isRx && !widget.isQueued) {
      _startedTxOnDown = true;
      widget.onPressLock();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (_startedTxOnDown && widget.isTx) {
      widget.onReleaseLock();
    }
    _downAt = null;
    _startedTxOnDown = false;
  }

  void _handlePressed() {
    if (!widget.enabled) return;
    final heldMs = _downAt != null
        ? DateTime.now().difference(_downAt!).inMilliseconds
        : 0;
    final startedHere = _startedTxOnDown;
    _downAt = null;
    _startedTxOnDown = false;

    if (startedHere) {
      // Quick tap keeps floor latched; sustained hold (>= 350ms) releases on lift.
      if (heldMs >= 350) {
        widget.onReleaseLock();
      }
      return;
    }

    if (widget.isTx) {
      widget.onReleaseLock();
    } else if (widget.isQueued) {
      widget.onCancelQueue();
    } else {
      widget.onPressLock();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _handlePointerDown,
      onPointerCancel: _handlePointerCancel,
      child: SizedBox(
        width: widget.compact ? 185 : 220,
        height: widget.compact ? 48 : 58,
        child: FilledButton.icon(
          key: const Key('ptt_primary_button'),
          onPressed: widget.enabled ? _handlePressed : null,
          style: FilledButton.styleFrom(
            backgroundColor: widget.buttonColor,
            foregroundColor: widget.buttonFg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          icon: Icon(
            widget.isTx
                ? Icons.stop_circle
                : (widget.isQueued ? Icons.cancel_outlined : Icons.mic),
            size: widget.compact ? 20 : 24,
          ),
          label: Text(
            widget.label,
            style: TextStyle(
              fontSize: widget.compact ? 12 : 13,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
            ),
          ),
        ),
      ),
    );
  }
}
