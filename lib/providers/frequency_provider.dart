import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/confession_frequency.dart';
import '../data/repositories/app_settings_repository.dart';
import 'confession_schedule_provider.dart';
import 'confessions_provider.dart';
import 'notification_provider.dart';
import 'preferred_weekday_provider.dart';
import '../services/auth_service.dart';

class ConfessionFrequencyWeeksNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final preferences = await SharedPreferences.getInstance();
    final savedWeeks = preferences.getInt(ConfessionFrequency.preferenceKey);
    final storedWeeks = await ref
        .read(appSettingsRepositoryProvider)
        .get(ConfessionFrequency.preferenceKey);
    final weeks = ConfessionFrequency.clampWeeks(
      int.tryParse(storedWeeks ?? '') ??
          savedWeeks ??
          ConfessionFrequency.defaultWeeks,
    );
    if (savedWeeks != null && savedWeeks != weeks) {
      final saved = await preferences.setInt(
        ConfessionFrequency.preferenceKey,
        weeks,
      );
      if (!saved) {
        throw StateError('Impossible de corriger la fréquence enregistrée.');
      }
    }
    if (storedWeeks == null) {
      await ref
          .read(appSettingsRepositoryProvider)
          .set(ConfessionFrequency.preferenceKey, weeks.toString());
    }
    return weeks;
  }

  Future<void> setFrequencyWeeks(int weeks) async {
    if (weeks < ConfessionFrequency.minWeeks ||
        weeks > ConfessionFrequency.maxWeeks) {
      throw ArgumentError.value(
        weeks,
        'weeks',
        'La fréquence doit être comprise entre 1 et 12 semaines.',
      );
    }

    final currentWeeks = state.asData?.value;
    if (currentWeeks == null) {
      throw StateError('La fréquence de confession n’est pas chargée.');
    }
    if (currentWeeks == weeks) return;

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setInt(
      ConfessionFrequency.preferenceKey,
      weeks,
    );
    if (!saved) {
      throw StateError('Impossible d’enregistrer la fréquence de confession.');
    }
    await ref
        .read(appSettingsRepositoryProvider)
        .set(ConfessionFrequency.preferenceKey, weeks.toString());

    state = AsyncData(weeks);
    final user = ref.read(authStateProvider).asData?.value;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'frequencyWeeks': weeks,
      }, SetOptions(merge: true));
    }
    await ref.read(confessionScheduleProvider.future);
    await ref.read(confessionScheduleProvider.notifier).recalculateAutomatic();
    final service = await ref.read(notificationServiceProvider.future);
    final confessions = await ref.read(confessionsProvider.future);
    final weekday = await ref.read(preferredWeekdayProvider.future);
    final schedule = await ref.read(confessionScheduleProvider.future);
    await service.rescheduleReminders(
      confessions: confessions,
      scheduledDate: schedule.date,
      cycleWeeks: weeks,
      preferredWeekday: weekday,
    );
  }
}

final confessionFrequencyWeeksProvider =
    AsyncNotifierProvider<ConfessionFrequencyWeeksNotifier, int>(
      ConfessionFrequencyWeeksNotifier.new,
    );
