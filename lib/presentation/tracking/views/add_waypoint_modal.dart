import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/app_feedback.dart';
import '../../../domain/entities/field_agent.dart';
import '../../../domain/services/route_optimizer.dart';
import '../bloc/dispatch_bloc.dart';
import '../bloc/dispatch_event.dart';

class AddWaypointModal extends StatefulWidget {
  final FieldAgent agent;

  const AddWaypointModal({super.key, required this.agent});

  @override
  State<AddWaypointModal> createState() => _AddWaypointModalState();
}

class _AddWaypointModalState extends State<AddWaypointModal> {
  final _formKey = GlobalKey<FormState>();
  final _clientController = TextEditingController();
  final _addressController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  String _selectedPriority = 'High';
  int _serviceMins = 25;

  @override
  void initState() {
    super.initState();
    _latController.text = (widget.agent.currentLat + 0.012).toStringAsFixed(4);
    _lngController.text = (widget.agent.currentLng + 0.015).toStringAsFixed(4);
  }

  @override
  void dispose() {
    _clientController.dispose();
    _addressController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _applyPresetNode(String nodeId) {
    final node = RouteOptimizer.lahoreCorridorNodes[nodeId];
    if (node == null) return;
    setState(() {
      _clientController.text = node.label;
      _addressController.text = '${node.label}, Lahore Corridor';
      _latController.text = node.latitude.toStringAsFixed(4);
      _lngController.text = node.longitude.toStringAsFixed(4);
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final lat = double.parse(_latController.text.trim());
    final lng = double.parse(_lngController.text.trim());

    context.read<DispatchBloc>().add(
      AddDispatchWaypointEvent(
        agentId: widget.agent.id,
        clientName: _clientController.text.trim(),
        address: _addressController.text.trim(),
        latitude: lat,
        longitude: lng,
        priority: _selectedPriority,
        estimatedServiceMins: _serviceMins,
      ),
    );

    Navigator.of(context).pop();
    AppFeedback.showSuccess(
      context,
      'Queued waypoint for ${widget.agent.name}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final presets = [
      'KALMA',
      'LIBERTY',
      'GULBERG_BLVD',
      'DHA_P5',
      'JOHAR_EXPO',
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.add_location_alt,
                      color: colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Add Waypoint: ${widget.agent.name}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'QUICK PRESET CORRIDOR NODES',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.7,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: presets.map((id) {
                    final node = RouteOptimizer.lahoreCorridorNodes[id]!;
                    return ActionChip(
                      label: Text(
                        node.id.replaceAll('_', ' '),
                        style: const TextStyle(fontSize: 10),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyPresetNode(id),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _clientController,
                  decoration: InputDecoration(
                    labelText: 'Client Site / Node Name',
                    hintText: 'e.g. Netsol IT Tower',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().length < 3) {
                      return 'Enter at least 3 characters for client site name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _addressController,
                  decoration: InputDecoration(
                    labelText: 'Location Address',
                    hintText: 'e.g. Ring Road Tech Corridor, Lahore',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().length < 5) {
                      return 'Enter a valid street or corridor address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Latitude',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        validator: (val) {
                          final parsed = double.tryParse(val?.trim() ?? '');
                          if (parsed == null || parsed < -90 || parsed > 90) {
                            return 'Valid lat (-90..90)';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _lngController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Longitude',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        validator: (val) {
                          final parsed = double.tryParse(val?.trim() ?? '');
                          if (parsed == null || parsed < -180 || parsed > 180) {
                            return 'Valid lng (-180..180)';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'SLA Priority & On-Site Duration',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['Critical', 'High', 'Standard'].map((p) {
                    return ChoiceChip(
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      selected: _selectedPriority == p,
                      onSelected: (_) => setState(() => _selectedPriority = p),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [15, 25, 40, 60].map((mins) {
                    return ChoiceChip(
                      label: Text(
                        '${mins}m service',
                        style: const TextStyle(fontSize: 11),
                      ),
                      selected: _serviceMins == mins,
                      onSelected: (_) => setState(() => _serviceMins = mins),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.add_location),
                  label: const Text('Queue Dispatch Waypoint'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
