import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_utils.dart';
import '../core/utils/prediction_calculator.dart';
import '../data/repositories/confession_repository.dart';
import '../data/repositories/app_settings_repository.dart';
import 'confessions_provider.dart';
import 'frequency_provider.dart';
import 'notification_provider.dart';
import 'preferred_weekday_provider.dart';
import '../services/auth_service.dart';

class ConfessionSchedule {
  const ConfessionSchedule({
    this.date,
    this.isManualOverride = false,
    this.welcomeCardDismissed = false,
  });

  final DateTime? date;
  final bool isManualOverride;
  final bool welcomeCardDismissed;

  ConfessionSchedule copyWith({
    DateTime? date,
    bool? isManualOverride,
    bool? welcomeCardDismissed,
    bool clearDate = false,
  }) => ConfessionSchedule(
    date: clearDate ? null : date ?? this.date,
    isManualOverride: isManualOverride ?? this.isManualOverride,
    welcomeCardDismissed: welcomeCardDismissed ?? this.welcomeCardDismissed,
  );
}

class ConfessionScheduleNotifier extends AsyncNotifier<ConfessionSchedule> {
  static const _dateKey = 'active_confession_date';
  static const _manualKey = 'active_confession_is_manual';
  static const _welcomeDismissedKey = 'welcome_card_dismissed';

  @override
  Future<ConfessionSchedule> build() async {
    final settings = ref.read(appSettingsRepositoryProvider);
    final rawDate = await settings.get(_dateKey);
    final manual = await settings.get(_manualKey);
    final dismissed = await settings.get(_welcomeDismissedKey);
    return ConfessionSchedule(
      date: rawDate == null || rawDate.isEmpty ? null : DateTime.parse(rawDate),
      isManualOverride: manual == 'true',
      welcomeCardDismissed: dismissed == 'true',
    );
  }

  Future<void> scheduleConfession(
    DateTime targetDate, {
    bool isManualOverride = true,
  }) async {
    final normalizedTarget = RenovoDateUtils.normalizeDate(targetDate);
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    if (normalizedTarget.isBefore(today)) {
      throw ArgumentError('Une confession planifiée ne peut pas être passée.');
    }

    final nextState = ConfessionSchedule(
      date: normalizedTarget,
      isManualOverride: isManualOverride,
      welcomeCardDismissed: state.asData?.value.welcomeCardDismissed ?? false,
    );
    await _save(nextState);
    await _rescheduleNotifications(nextState.date);
  }

  Future<ConfessionWriteStatus> recordConfession(
    DateTime date, {
    String parish = 'Paroisse non renseignée',
    String? notes,
  }) async {
    final normalizedDate = RenovoDateUtils.normalizeDate(date);
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    if (normalizedDate.isAfter(today)) {
      throw ArgumentError(
        'Une confession effectuée ne peut pas être enregistrée dans le futur.',
      );
    }

    final writeStatus = await ref
        .read(confessionsProvider.notifier)
        .addConfession(date: normalizedDate, parish: parish, notes: notes);
    final weeks = await ref.read(confessionFrequencyWeeksProvider.future);
    final weekday = await ref.read(preferredWeekdayProvider.future);
    final nextDate = PredictionCalculator.alignToWeekday(
      normalizedDate.add(Duration(days: weeks * 7)),
      preferredWeekday: weekday,
    );
    final current = state.asData?.value ?? const ConfessionSchedule();
    final nextState = ConfessionSchedule(
      date: nextDate,
      welcomeCardDismissed: current.welcomeCardDismissed,
    );
    await _save(nextState);
    await _rescheduleNotifications(nextDate);
    return writeStatus;
  }

  Future<void> deleteScheduledConfession() async {
    final current = state.asData?.value ?? const ConfessionSchedule();
    if (current.date == null || !current.isManualOverride) {
      throw StateError('Aucune confession manuelle à supprimer.');
    }

    final nextState = current.copyWith(
      clearDate: true,
      isManualOverride: false,
    );
    await _save(nextState);
    await _rescheduleNotifications(null);
  }

  Future<void> dismissWelcomeCard() async {
    final current = state.asData?.value ?? const ConfessionSchedule();
    final nextState = current.copyWith(welcomeCardDismissed: true);
    await _save(nextState);
  }

  Future<void> recalculateAutomatic() async {
    final current = state.asData?.value;
    if (current == null || current.isManualOverride) return;
    final confessions = await ref.read(confessionsProvider.future);
    if (confessions.isEmpty) return;
    final latest = confessions.first.normalizedDate;
    final weeks = await ref.read(confessionFrequencyWeeksProvider.future);
    final weekday = await ref.read(preferredWeekdayProvider.future);
    final nextDate = PredictionCalculator.alignToWeekday(
      latest.add(Duration(days: weeks * 7)),
      preferredWeekday: weekday,
    );
    final nextState = current.copyWith(date: nextDate);
    await _save(nextState);
    await _rescheduleNotifications(nextDate);
  }

  Future<void> restoreSettingsFromCloud(String uid) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    final data = snapshot.data();
    if (data == null) return;

    final rawDate = data['activeConfessionDate'];
    final date = rawDate is String ? DateTime.parse(rawDate) : null;
    final nextState = ConfessionSchedule(
      date: date,
      isManualOverride: data['activeConfessionIsManual'] == true,
      welcomeCardDismissed: data['welcomeCardDismissed'] == true,
    );
    await _save(nextState, syncCloud: false);
    ref.invalidate(confessionFrequencyWeeksProvider);
    ref.invalidate(preferredWeekdayProvider);
  }

  Future<void> _save(ConfessionSchedule value, {bool syncCloud = true}) async {
    final settings = ref.read(appSettingsRepositoryProvider);
    if (value.date == null) {
      await settings.set(_dateKey, '');
    } else {
      await settings.set(
        _dateKey,
        RenovoDateUtils.normalizeDate(value.date!).toIso8601String(),
      );
    }
    await settings.set(_manualKey, value.isManualOverride.toString());
    await settings.set(
      _welcomeDismissedKey,
      value.welcomeCardDismissed.toString(),
    );

    state = AsyncData(value);
    if (syncCloud) await _syncCloudSettings(value);
  }

  Future<void> _syncCloudSettings(ConfessionSchedule value) async {
    final user = ref.read(authStateProvider).asData?.value;
    if (user == null) return;
    final weeks = await ref.read(confessionFrequencyWeeksProvider.future);
    final weekday = await ref.read(preferredWeekdayProvider.future);
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'activeConfessionDate': value.date?.toIso8601String(),
      'activeConfessionIsManual': value.isManualOverride,
      'welcomeCardDismissed': value.welcomeCardDismissed,
      'frequencyWeeks': weeks,
      'preferredWeekday': weekday,
    }, SetOptions(merge: true));
  }

  Future<void> _rescheduleNotifications(DateTime? date) async {
    final service = await ref.read(notificationServiceProvider.future);
    final confessions = await ref.read(confessionsProvider.future);
    final weeks = await ref.read(confessionFrequencyWeeksProvider.future);
    final weekday = await ref.read(preferredWeekdayProvider.future);
    await service.rescheduleReminders(
      confessions: confessions,
      scheduledDate: date,
      cycleWeeks: weeks,
      preferredWeekday: weekday,
    );
  }
}

final confessionScheduleProvider =
    AsyncNotifierProvider<ConfessionScheduleNotifier, ConfessionSchedule>(
      ConfessionScheduleNotifier.new,
    );
