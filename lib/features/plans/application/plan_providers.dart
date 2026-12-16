import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/plans/plan_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'plan_providers.g.dart';

@riverpod
Stream<List<WorkoutPlan>> plans(Ref ref) =>
    ref.watch(planRepositoryProvider).watchPlans();

@riverpod
Stream<WorkoutPlan?> plan(Ref ref, int planId) =>
    ref.watch(planRepositoryProvider).watchPlan(planId);

@riverpod
Stream<PlanDay?> planDay(Ref ref, int dayId) =>
    ref.watch(planRepositoryProvider).watchDay(dayId);
