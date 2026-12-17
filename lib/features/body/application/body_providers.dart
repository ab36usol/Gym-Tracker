import 'package:gym_tracker/data/providers.dart';
import 'package:gym_tracker/domain/body/body_metrics.dart';
import 'package:gym_tracker/domain/calculations/progress.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'body_providers.g.dart';

/// All body measurements, oldest first.
@riverpod
Stream<List<BodyEntry>> bodyEntries(Ref ref) =>
    ref.watch(bodyRepositoryProvider).watchEntries();

typedef BodySelectionState = ({BodyMetric metric, ProgressRange range});

/// Metric and range shown in the "Körper" view (kept while switching tabs).
@Riverpod(keepAlive: true)
class BodySelection extends _$BodySelection {
  @override
  BodySelectionState build() =>
      (metric: BodyMetric.weight, range: ProgressRange.threeMonths);

  void setMetric(BodyMetric metric) =>
      state = (metric: metric, range: state.range);

  void setRange(ProgressRange range) =>
      state = (metric: state.metric, range: range);
}
