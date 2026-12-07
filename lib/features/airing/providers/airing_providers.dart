import 'package:animal/features/airing/domain/usecases/get_next_up.dart';
import 'package:animal/shared/providers/airing_entry.dart';
import 'package:animal/shared/providers/clock_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:animal/shared/providers/airing_entry.dart'
    show
        AiringEntry,
        AiringRepository,
        airingByMalIdProvider,
        airingRepositoryProvider,
        weeklyAiringProvider;

/// The entry of the loaded week that airs next, or null when the week is not
/// loaded or has nothing ahead. It reads the shared minute clock, so the
/// choice moves on by itself as episodes air, without a request or a timer of
/// its own. Providers only notify when the entry changes.
final Provider<AiringEntry?> nextUpAiringProvider =
    Provider.autoDispose<AiringEntry?>((ref) {
      final week = ref.watch(weeklyAiringProvider).value;
      if (week == null) return null;
      final now = ref
          .watch(clockProvider)
          .maybeWhen(
            data: (t) => t.toUtc(),
            orElse: () => DateTime.now().toUtc(),
          );
      return const GetNextUp()(week.values.expand((entries) => entries), now);
    });
