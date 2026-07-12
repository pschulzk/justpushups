import 'package:flutter/material.dart';
import 'dart:io';
import '../models/training.dart';
import '../models/workout_plan.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/workout_preview.dart';
import '../services/database_service.dart';
import '../services/rep_calculator.dart';
import '../services/health_service.dart';
import '../widgets/max_reps_field.dart';
import '../widgets/sets_stepper.dart';

class SettingsScreen extends StatefulWidget {
  final Training training;

  const SettingsScreen({super.key, required this.training});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _maxRepsController;
  late int _setsCount;
  final _dbService = DatabaseService();
  final _healthService = HealthService();
  WorkoutPlan _plan = WorkoutPlan.empty;
  bool _healthKitEnabled = false;

  @override
  void initState() {
    super.initState();
    _maxRepsController = TextEditingController(
      text: widget.training.maxReps.toString(),
    );
    _setsCount = widget.training.setsCount;
    _calculateReps();
    _healthKitEnabled = Platform.isIOS && _healthService.isSyncEnabled;
  }

  /// Turns Health sync on or off.
  ///
  /// The switch follows the state the service actually reached, not the one the
  /// user asked for, so it cannot claim a sync that HealthKit has denied.
  Future<void> _setHealthKitEnabled(bool requested) async {
    final enabled = await _healthService.setSyncEnabled(requested);
    if (!mounted) return;

    setState(() {
      _healthKitEnabled = enabled;
    });

    if (requested && !enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Allow Health access in Settings › Privacy › Health',
          ),
          backgroundColor: Theme.of(context).colorScheme.secondary,
        ),
      );
    } else if (enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Apple Health connected'),
          backgroundColor: context.appColors.success,
        ),
      );
    }
  }

  @override
  void dispose() {
    _maxRepsController.dispose();
    super.dispose();
  }

  void _calculateReps() {
    // An empty or zero max yields no reps, which hides the preview.
    final maxReps = int.tryParse(_maxRepsController.text) ?? 0;

    setState(() {
      _plan = RepCalculator.calculateReps(maxReps, _setsCount);
    });
  }

  Future<void> _saveSettings() async {
    if (_formKey.currentState!.validate()) {
      final updatedTraining = widget.training.copyWith(
        maxReps: int.parse(_maxRepsController.text),
        setsCount: _setsCount,
        updatedAt: DateTime.now(),
      );

      await _dbService.saveTraining(updatedTraining);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Training updated successfully'),
            backgroundColor: context.appColors.success,
          ),
        );
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const Text(
                        'Training Settings',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Training Configuration',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 20),
                          MaxRepsField(
                            controller: _maxRepsController,
                            onChanged: (_) => _calculateReps(),
                          ),
                          const SizedBox(height: 16),
                          SetsStepper(
                            value: _setsCount,
                            onChanged: (value) {
                              setState(() => _setsCount = value);
                              _calculateReps();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (Platform.isIOS) ...[
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Apple Health Integration',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            SwitchListTile(
                              title: const Text('Sync with Apple Health'),
                              subtitle: const Text(
                                'New workouts will be saved to Apple Health. '
                                'Past workouts stay on this device.',
                                style: TextStyle(fontSize: 14),
                              ),
                              value: _healthKitEnabled,
                              onChanged: _setHealthKitEnabled,
                              activeTrackColor: appColors.success.withValues(
                                alpha: 0.5,
                              ),
                              thumbColor: WidgetStateProperty.resolveWith((
                                states,
                              ) {
                                if (states.contains(WidgetState.selected)) {
                                  return appColors.success;
                                }
                                return null;
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_plan.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Card(
                      color: colorScheme.primary.withValues(alpha: 0.1),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: WorkoutPreview(
                          plan: _plan,
                          title: 'Updated Workout Preview',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  ElevatedButton(
                    onPressed: _saveSettings,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Save Changes',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel', style: TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
