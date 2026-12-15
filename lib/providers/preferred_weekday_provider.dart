import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/app_settings_repository.dart';
import 'confession_schedule_provider.dart';
import 'confessions_provider.dart';
import 'frequency_provider.dart';
import 'notification_provider.dart';
import '../services/auth_service.dart';

class PreferredWeekdayNotifier extends AsyncNotifier<int> {
  static const preferenceKey = 'preferred_weekday';
  static const _defaultWeekday = DateTime.saturday;

  @override
  Future<int> build() async {
    final settings = ref.read(appSettingsRepositoryProvider);
    final stored = await settings.get(preferenceKey);
    final parsed = int.tryParse(stored ?? '');
    if (parsed == null ||
        parsed < DateTime.monday ||
        parsed > DateTime.sunday) {
      await settings.set(preferenceKey, _defaultWeekday.toString());
      return _defaultWeekday;
    }
    return parsed;
  }

  Future<void> setPreferredWeekday(int weekday) async {
    if (weekday < DateTime.monday || weekday > DateTime.sunday) {
      throw ArgumentError.value(
        weekday,
        'weekday',
        'Le jour préféré doit être compris entre 1 et 7.',
      );
    }
    if (state.asData?.value == weekday) return;

    await ref
        .read(appSettingsRepositoryProvider)
        .set(preferenceKey, weekday.toString());
    state = AsyncData(weekday);
    final user = ref.read(authStateProvider).asData?.value;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'preferredWeekday': weekday,
      }, SetOptions(merge: true));
    }
    await ref.read(confessionScheduleProvider.future);
    await ref.read(confessionScheduleProvider.notifier).recalculateAutomatic();
    final service = await ref.read(notificationServiceProvider.future);
    final confessions = await ref.read(confessionsProvider.future);
    final weeks = await ref.read(confessionFrequencyWeeksProvider.future);
    final schedule = await ref.read(confessionScheduleProvider.future);
    await service.rescheduleReminders(
      confessions: confessions,
      scheduledDate: schedule.date,
      cycleWeeks: weeks,
      preferredWeekday: weekday,
    );
  }
}

final preferredWeekdayProvider =
    AsyncNotifierProvider<PreferredWeekdayNotifier, int>(
      PreferredWeekdayNotifier.new,
    );
