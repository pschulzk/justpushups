import 'dart:async';

import 'package:flutter/material.dart';
import '../models/training.dart';
import '../models/workout_plan.dart';
import '../theme/app_spacing.dart';
import '../widgets/workout_preview.dart';
import '../services/database_service.dart';
import '../services/rep_calculator.dart';
import '../widgets/max_reps_field.dart';
import '../widgets/sets_stepper.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _defaultMaxReps = 3;
  static const _defaultSetsCount = 3;

  final _formKey = GlobalKey<FormState>();
  final _maxRepsController = TextEditingController(text: '$_defaultMaxReps');
  final _dbService = DatabaseService();

  int _setsCount = _defaultSetsCount;
  WorkoutPlan _plan = WorkoutPlan.empty;

  @override
  void initState() {
    super.initState();
    // Seed the preview so it matches the defaults already in the fields.
    _calculateReps();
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

  Future<void> _saveAndContinue() async {
    if (_formKey.currentState!.validate()) {
      final training = Training(
        maxReps: int.parse(_maxRepsController.text),
        setsCount: _setsCount,
        updatedAt: DateTime.now(),
      );

      await _dbService.saveTraining(training);

      if (mounted) {
        // Not awaited: pushReplacement only completes once HomeScreen is popped.
        unawaited(
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (context) => const HomeScreen()),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 40),
                  const Text(
                    'Welcome to Just Push-Ups',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Let\'s set up your training',
                    style: TextStyle(
                      fontSize: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 48),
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
                  if (_plan.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xl),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: WorkoutPreview(
                        plan: _plan,
                        title: 'Your calculated workout',
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  ElevatedButton(
                    onPressed: _saveAndContinue,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      'Get Started',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 60),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
