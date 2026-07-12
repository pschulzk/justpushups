import 'package:flutter/material.dart';
import 'dart:async';
import '../models/training.dart';
import '../models/session.dart';
import '../models/workout_plan.dart';
import '../services/database_service.dart';
import '../services/rep_calculator.dart';
import '../services/health_service.dart';
import '../theme/app_colors.dart';

class SessionScreen extends StatefulWidget {
  final Training training;

  /// Where the finished workout is recorded. Defaults to the app's database.
  final SessionStore? sessionStore;

  /// Where the finished workout is mirrored. Defaults to the app's Health sync.
  final HealthService? healthService;

  const SessionScreen({
    super.key,
    required this.training,
    this.sessionStore,
    this.healthService,
  });

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  late final SessionStore _dbService = widget.sessionStore ?? DatabaseService();
  late final HealthService _healthService =
      widget.healthService ?? HealthService();
  late WorkoutPlan _plan;
  late List<int> _actualReps;
  int _currentSetIndex = 0;
  int _currentReps = 0;
  bool _isResting = false;
  int _restSeconds = 0;

  /// How long the current rest was when it started, for the countdown ring.
  int _restDurationSeconds = 0;

  /// Latched once the final set is banked, so that a second tap on
  /// "Complete Workout" cannot record the session twice.
  ///
  /// [_completeSession] awaits a database write and a HealthKit write before
  /// the completion dialog covers the button, which is a wide enough window to
  /// tap through.
  bool _isFinishing = false;

  Timer? _restTimer;
  late DateTime _sessionStartTime;

  @override
  void initState() {
    super.initState();
    _plan = RepCalculator.calculateReps(
      widget.training.maxReps,
      widget.training.setsCount,
    );
    _actualReps = List.filled(_plan.setCount, 0);
    _sessionStartTime = DateTime.now();
  }

  @override
  void dispose() {
    _restTimer?.cancel();
    super.dispose();
  }

  void _incrementReps() {
    if (!_isResting) {
      setState(() {
        _currentReps++;
      });
    }
  }

  void _decrementReps() {
    if (!_isResting && _currentReps > 0) {
      setState(() {
        _currentReps--;
      });
    }
  }

  bool get _isFinalSet => _currentSetIndex == _plan.setCount - 1;

  void _completeSet() {
    // The button is disabled once finishing starts, but a second tap can be
    // dispatched against the frame that still shows it enabled.
    if (_isFinishing) return;

    _actualReps[_currentSetIndex] = _currentReps;

    if (_isFinalSet) {
      setState(() => _isFinishing = true);
      unawaited(_completeSession());
      return;
    }

    setState(() {
      _isResting = true;
      _restDurationSeconds = _plan.restSecondsAfterSet(_currentSetIndex);
      _restSeconds = _restDurationSeconds;
    });
    _startRestTimer();
  }

  void _startRestTimer() {
    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _restSeconds--;
        if (_restSeconds <= 0) {
          timer.cancel();
          _isResting = false;
          _currentSetIndex++;
          _currentReps = 0;
        }
      });
    });
  }

  void _skipRest() {
    _restTimer?.cancel();
    setState(() {
      _isResting = false;
      _currentSetIndex++;
      _currentReps = 0;
      _restSeconds = 0;
    });
  }

  void _showCancelConfirmation() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Workout?'),
        content: const Text(
          'Are you sure you want to cancel this workout? Your progress will not be saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Continue Workout'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop(); // Close dialog
              Navigator.of(context).pop(); // Close session screen
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Cancel Workout'),
          ),
        ],
      ),
    );
  }

  Future<void> _completeSession() async {
    final duration = DateTime.now().difference(_sessionStartTime).inSeconds;

    final session = Session(
      trainingId: widget.training.id!,
      date: DateTime.now(),
      plannedReps: _plan.reps,
      actualReps: _actualReps,
      durationSeconds: duration,
    );

    await _dbService.insertSession(session);

    // Writes only if the user enabled Health sync; a no-op otherwise.
    final synced = await _healthService.writeWorkoutSession(
      session,
      sessionStart: _sessionStartTime,
    );
    debugPrint(synced ? 'Workout synced with Apple Health' : 'Health sync off');

    if (mounted) {
      _showCompletionDialog();
    }
  }

  void _showCompletionDialog() {
    final totalPlanned = _plan.totalReps;
    final totalActual = _actualReps.fold(0, (sum, reps) => sum + reps);
    final completionRate = (totalActual / totalPlanned * 100).toStringAsFixed(
      0,
    );

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Workout Complete!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: context.appColors.success, size: 64),
            const SizedBox(height: 16),
            Text(
              'You completed $totalActual/$totalPlanned push-ups',
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              'Completion Rate: $completionRate%',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    if (_isResting) {
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: _showCancelConfirmation,
                    ),
                    const Text(
                      'Rest Time',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Rest',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 200,
                            height: 200,
                            child: CircularProgressIndicator(
                              value: _restSeconds / _restDurationSeconds,
                              strokeWidth: 8,
                              backgroundColor: colors.primary.withValues(
                                alpha: 0.2,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colors.primary,
                              ),
                            ),
                          ),
                          Text(
                            '${_restSeconds}s',
                            style: TextStyle(
                              fontSize: 48,
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 48),
                      // These two read against the scaffold, which the theme
                      // paints black. They were Colors.black87.
                      Text(
                        'Next: Set ${_currentSetIndex + 2} of ${_plan.setCount}',
                        style: TextStyle(fontSize: 20, color: colors.onSurface),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Target: ${_plan.reps[_currentSetIndex + 1]} push-ups',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 48),
                      ElevatedButton(
                        onPressed: _skipRest,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 48,
                            vertical: 16,
                          ),
                          backgroundColor: Colors.white,
                          foregroundColor: colors.primary,
                        ),
                        child: const Text(
                          'Skip Rest',
                          style: TextStyle(fontSize: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isMaxSet = _plan.isMaxSet(_currentSetIndex);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Set ${_currentSetIndex + 1} of ${_plan.setCount}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _showCancelConfirmation,
                  ),
                ],
              ),
            ),
            if (isMaxSet)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: colors.secondary.withValues(alpha: 0.2),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.star, color: colors.secondary),
                    const SizedBox(width: 8),
                    Text(
                      'MAX EFFORT SET',
                      style: TextStyle(
                        color: colors.secondary,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.star, color: colors.secondary),
                  ],
                ),
              ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Target: ${_plan.reps[_currentSetIndex]} push-ups',
                    style: TextStyle(
                      fontSize: 20,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 48),
                  GestureDetector(
                    onTap: _incrementReps,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isMaxSet ? colors.secondary : colors.primary,
                        boxShadow: [
                          BoxShadow(
                            color: (isMaxSet ? colors.secondary : colors.primary)
                                .withValues(alpha: 0.3),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          '$_currentReps',
                          style: TextStyle(
                            fontSize: 72,
                            fontWeight: FontWeight.bold,
                            color: colors.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Tap circle to count',
                    style: TextStyle(
                      fontSize: 16,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 48),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _decrementReps,
                        icon: const Icon(Icons.remove_circle_outline),
                        iconSize: 48,
                        color: colors.error,
                      ),
                      const SizedBox(width: 32),
                      IconButton(
                        onPressed: _incrementReps,
                        icon: const Icon(Icons.add_circle_outline),
                        iconSize: 48,
                        color: appColors.success,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_plan.setCount, (index) {
                      return Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: index < _currentSetIndex
                              ? appColors.success
                              : index == _currentSetIndex
                              ? (isMaxSet ? colors.secondary : colors.primary)
                              : colors.onSurfaceVariant.withValues(alpha: 0.3),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _currentReps > 0 && !_isFinishing
                        ? _completeSet
                        : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 16,
                      ),
                      backgroundColor: isMaxSet ? colors.secondary : colors.primary,
                      foregroundColor: colors.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _isFinalSet ? 'Complete Workout' : 'Complete Set',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
