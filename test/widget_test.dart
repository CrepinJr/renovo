import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:renovo/core/theme/app_theme.dart';
import 'package:renovo/data/models/confession.dart';
import 'package:renovo/data/repositories/app_settings_repository.dart';
import 'package:renovo/main.dart';
import 'package:renovo/core/utils/date_utils.dart';
import 'package:renovo/core/utils/prediction_calculator.dart';
import 'package:renovo/providers/confessions_provider.dart';
import 'package:renovo/providers/confession_schedule_provider.dart';
import 'package:renovo/providers/frequency_provider.dart';
import 'package:renovo/providers/notification_provider.dart';
import 'package:renovo/providers/predictions_provider.dart';
import 'package:renovo/providers/preferred_weekday_provider.dart';
import 'package:renovo/providers/selected_date_provider.dart';
import 'package:renovo/screens/account_cloud_backup_screen.dart';
import 'package:renovo/screens/about_screen.dart';
import 'package:renovo/screens/home_screen.dart';
import 'package:renovo/screens/kit_penitent_screen.dart';
import 'package:renovo/screens/settings_screen.dart';
import 'package:renovo/services/auth_service.dart';
import 'package:renovo/services/notification_service.dart';
import 'package:renovo/widgets/annual_share_card.dart';
import 'package:renovo/widgets/annual_report_section.dart';
import 'package:renovo/widgets/customize_share_card_modal.dart';
import 'package:renovo/widgets/details_card.dart';
import 'package:renovo/widgets/legend_widget.dart';
import 'package:renovo/widgets/renovo_calendar_widget.dart';
import 'package:renovo/widgets/sign_out_confirmation_modal.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Mock notifier for Confessions
class MockConfessionsNotifier extends ConfessionsNotifier {
  final List<Confession> initial;
  MockConfessionsNotifier([this.initial = const []]);

  @override
  Future<List<Confession>> build() async {
    return initial;
  }
}

// Mock notifier for SelectedDate
class MockSelectedDateNotifier extends SelectedDateNotifier {
  final DateTime initialDate;
  MockSelectedDateNotifier(this.initialDate);

  @override
  DateTime build() => initialDate;
}

class MockNotificationService extends NotificationService {
  MockNotificationService()
    : super(onMarkDone: (_) async {}, onOpenDate: (_) {});

  int testNotificationCount = 0;
  int rescheduleCount = 0;

  @override
  Future<ReminderPreferences> loadPreferences() async =>
      const ReminderPreferences();

  @override
  Future<bool> requestPermissions({bool requestExactAlarms = false}) async =>
      true;

  @override
  Future<void> savePreferences(ReminderPreferences value) async {}

  @override
  Future<void> rescheduleReminders({
    required Iterable<Confession> confessions,
    DateTime? scheduledDate,
    int? cycleWeeks,
    int? preferredWeekday,
    DateTime? now,
  }) async {
    rescheduleCount++;
  }

  @override
  Future<void> sendTestNotification() async {
    testNotificationCount++;
  }
}

class MemoryAppSettingsRepository implements AppSettingsRepository {
  final Map<String, String> values = {};

  @override
  Future<String?> get(String key) async => values[key];

  @override
  Future<void> set(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('fr_FR', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RenovoApp opens HomeScreen directly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
        ],
        child: const RenovoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(RenovoCalendarWidget), findsOneWidget);
    expect(find.text('1 JEAN 1, 9'), findsNothing);
    expect(find.text('Renovo'), findsOneWidget);
    expect(find.byType(RenovoCalendarWidget), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('Renovo HomeScreen renders the calendar and context actions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          supportedLocales: const [Locale('fr', 'FR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Title Renovo
    expect(find.text('Renovo'), findsOneWidget);
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
    expect(find.byTooltip('Aujourd’hui'), findsOneWidget);
    expect(find.byIcon(Icons.light_mode_outlined), findsNothing);

    // Verify Legend items from Stitch design
    expect(find.text('Effectuée'), findsOneWidget);
    expect(find.text('Prévue (Samedi)'), findsOneWidget);
    expect(find.text('Non effectuée'), findsOneWidget);

    // Verify Empty state message for default date
    expect(find.text('Aucune confession enregistrée'), findsOneWidget);

    expect(
      find.byKey(const ValueKey('quick-action-mark-done')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('quick-action-plan')), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Enregistrer'), findsNothing);
    expect(find.textContaining('Reprogrammer'), findsNothing);
  });

  testWidgets('calendar legend keeps the missed marker beside its label', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(250, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: CalendarLegendWidget()),
      ),
    );

    final missedItem = find
        .ancestor(of: find.text('Non effectuée'), matching: find.byType(Row))
        .first;
    expect(
      find.descendant(of: missedItem, matching: find.text('Non effectuée')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: missedItem, matching: find.byType(Container)),
      findsOneWidget,
    );
    expect(find.byType(FittedBox), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Drawer opens the local account screen and settings', (
    WidgetTester tester,
  ) async {
    final notifications = MockNotificationService();
    final settings = MemoryAppSettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => notifications,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-navigation-drawer')));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    expect(find.text('Hors ligne • stockage local'), findsOneWidget);
    await tester.tap(find.text('Compte & Sauvegarde'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountCloudBackupScreen), findsOneWidget);
    expect(find.text('Stockage local'), findsOneWidget);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(find.text('Rappels & Notifications'), findsNothing);
    await tester.tap(find.byTooltip('Paramètres'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Rythme de confession'), findsOneWidget);
    expect(find.text('Toutes les 3 semaines (21 jours)'), findsOneWidget);
    expect(find.text('Rappels & Notifications'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('Tester une notification'), findsOneWidget);
    expect(find.text('Apparence'), findsOneWidget);
    final appearanceSelector = tester.widget<SegmentedButton<ThemeMode>>(
      find.byType(SegmentedButton<ThemeMode>),
    );
    expect(
      appearanceSelector.style?.backgroundColor?.resolve({
        WidgetState.selected,
      }),
      AppTheme.liturgicalIndigo,
    );
    expect(
      appearanceSelector.style?.foregroundColor?.resolve({
        WidgetState.selected,
      }),
      AppTheme.alabaster,
    );
    expect(
      appearanceSelector.style?.backgroundColor?.resolve({}),
      AppTheme.lightSurfaceContainerLow,
    );

    final previousRescheduleCount = notifications.rescheduleCount;
    await tester.tap(find.widgetWithText(ChoiceChip, '4 sem.'));
    await tester.pumpAndSettle();

    expect(find.text('Toutes les 4 semaines (28 jours)'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getInt(
        'confession_frequency_weeks',
      ),
      4,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('preferred-weekday-3')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('preferred-weekday-3')));
    await tester.pumpAndSettle();
    expect(settings.values['preferred_weekday'], '3');
    expect(
      find.textContaining('Prochaine échéance automatique'),
      findsOneWidget,
    );
    expect(notifications.rescheduleCount, previousRescheduleCount + 2);

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '1 sem.'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '1 sem.'));
    await tester.pumpAndSettle();
    expect(find.text('Chaque semaine (7 jours)'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('frequency-decrement')))
          .onPressed,
      isNull,
    );

    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '8 sem.'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '8 sem.'));
    await tester.pumpAndSettle();
    for (var index = 0; index < 4; index++) {
      await tester.ensureVisible(
        find.byKey(const ValueKey('frequency-increment')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('frequency-increment')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Toutes les 12 semaines (84 jours)'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('frequency-increment')))
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '4 sem.'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, '4 sem.'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Retour au calendrier'));
    await tester.pumpAndSettle();
    expect(find.text('Cycle de 4 semaines'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('open-navigation-drawer')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paramètres'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Apparence'), findsOneWidget);
  });

  testWidgets(
    'Empty home keeps sign-in and both actions after dismissing welcome',
    (WidgetTester tester) async {
      final settings = MemoryAppSettingsRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsRepositoryProvider.overrideWithValue(settings),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
            notificationServiceProvider.overrideWith(
              (ref) async => MockNotificationService(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bienvenue sur Renovo'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dismiss-welcome-card')));
      await tester.pumpAndSettle();

      expect(find.text('Bienvenue sur Renovo'), findsNothing);
      expect(
        find.byKey(const ValueKey('open-account-from-cloud')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('quick-action-plan')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('quick-action-mark-done')),
        findsOneWidget,
      );
      expect(find.text('Enregistrer'), findsNothing);
      expect(find.textContaining('Reprogrammer'), findsNothing);
    },
  );

  testWidgets('Schedule sheet disables past dates and starts today', (
    WidgetTester tester,
  ) async {
    final settings = MemoryAppSettingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-action-plan')));
    await tester.pumpAndSettle();

    final calendar = tester.widget<TableCalendar<void>>(
      find.byType(TableCalendar<void>),
    );
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    expect(RenovoDateUtils.isSameDay(calendar.firstDay, today), isTrue);
    expect(
      calendar.enabledDayPredicate!(today.subtract(const Duration(days: 1))),
      isFalse,
    );
    expect(calendar.enabledDayPredicate!(today), isTrue);
    expect(find.text('Confirmer cette date'), findsOneWidget);
  });

  testWidgets('Drawer opens Kit and About in light and dark themes', (
    WidgetTester tester,
  ) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appSettingsRepositoryProvider.overrideWithValue(
              MemoryAppSettingsRepository(),
            ),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
            notificationServiceProvider.overrideWith(
              (ref) async => MockNotificationService(),
            ),
          ],
          child: MaterialApp(
            key: ValueKey(theme.brightness),
            theme: theme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('open-navigation-drawer')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kit du pénitent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kit du pénitent'));
      await tester.pumpAndSettle();
      expect(find.byType(KitPenitentScreen), findsOneWidget);
      expect(find.text('1. Les conditions pour se confesser'), findsOneWidget);
      expect(find.text('2. Préparer sa confession'), findsOneWidget);
      expect(find.text('3. Examen de conscience'), findsOneWidget);
      expect(find.text('4. Le déroulement de la confession'), findsOneWidget);
      expect(find.byType(SvgPicture), findsNWidgets(4));

      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-navigation-drawer')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('À propos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('À propos'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutScreen), findsOneWidget);
      expect(find.text('Comment prendre en main Renovo'), findsOneWidget);
      expect(find.text('Comprendre les repères du calendrier'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Deleting a manual schedule clears it and refreshes reminders', (
    WidgetTester tester,
  ) async {
    final settings = MemoryAppSettingsRepository();
    final notifications = MockNotificationService();
    final scheduledDate = RenovoDateUtils.normalizeDate(
      DateTime.now().add(const Duration(days: 10)),
    );
    settings.values['active_confession_date'] = scheduledDate.toIso8601String();
    settings.values['active_confession_is_manual'] = 'true';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          authStateProvider.overrideWith((ref) => Stream.value(null)),
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => notifications,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initialRescheduleCount = notifications.rescheduleCount;

    await tester.tap(find.byKey(const ValueKey('delete-scheduled-confession')));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer cette confession planifiée ?'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('confirm-delete-scheduled-confession')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('delete-scheduled-confession')),
      findsNothing,
    );
    expect(settings.values['active_confession_date'], '');
    expect(settings.values['active_confession_is_manual'], 'false');
    expect(notifications.rescheduleCount, initialRescheduleCount + 1);
    expect(find.text('Confession planifiée supprimée.'), findsOneWidget);
  });

  testWidgets('Quick actions follow the selected calendar date', (
    WidgetTester tester,
  ) async {
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    final dates = [
      (today.subtract(const Duration(days: 1)), true, false),
      (today, true, true),
      (today.add(const Duration(days: 1)), false, true),
    ];

    for (final (date, showMarkDone, showPlan) in dates) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(date.toIso8601String()),
          overrides: [
            appSettingsRepositoryProvider.overrideWithValue(
              MemoryAppSettingsRepository(),
            ),
            authStateProvider.overrideWith((ref) => Stream.value(null)),
            confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
            notificationServiceProvider.overrideWith(
              (ref) async => MockNotificationService(),
            ),
            selectedDateProvider.overrideWith(
              () => MockSelectedDateNotifier(date),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('quick-action-mark-done')),
        showMarkDone ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const ValueKey('quick-action-plan')),
        showPlan ? findsOneWidget : findsNothing,
      );
    }
  });

  test('Manual custom-day scheduling works with an empty history', () async {
    final settings = MemoryAppSettingsRepository();
    final container = ProviderContainer(
      overrides: [
        appSettingsRepositoryProvider.overrideWithValue(settings),
        authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
        confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
        notificationServiceProvider.overrideWith(
          (ref) async => MockNotificationService(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(confessionScheduleProvider.future);

    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    await expectLater(
      container
          .read(confessionScheduleProvider.notifier)
          .scheduleConfession(today.subtract(const Duration(days: 1))),
      throwsA(isA<ArgumentError>()),
    );
    await expectLater(
      container
          .read(confessionScheduleProvider.notifier)
          .recordConfession(today.add(const Duration(days: 1))),
      throwsA(isA<ArgumentError>()),
    );
    final chosenWednesday = today.add(
      Duration(days: (DateTime.wednesday - today.weekday + 7) % 7 + 7),
    );
    await container
        .read(confessionScheduleProvider.notifier)
        .scheduleConfession(chosenWednesday);

    expect(container.read(activeUpcomingDateProvider), chosenWednesday);
    final projections = container.read(predictionsProvider);
    expect(projections.first, chosenWednesday);
    expect(projections[1], isNot(chosenWednesday));
    expect(projections[1].weekday, DateTime.saturday);
    expect(settings.values['active_confession_is_manual'], 'true');
  });

  test(
    'Preferred weekday change recalculates the automatic schedule',
    () async {
      final settings = MemoryAppSettingsRepository();
      final recentConfession = Confession(
        date: DateTime.now().subtract(const Duration(days: 4)),
        parish: 'Saint Joseph',
      );
      final container = ProviderContainer(
        overrides: [
          appSettingsRepositoryProvider.overrideWithValue(settings),
          authStateProvider.overrideWith((ref) => Stream<User?>.value(null)),
          confessionsProvider.overrideWith(
            () => MockConfessionsNotifier([recentConfession]),
          ),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(confessionScheduleProvider.future);
      await container.read(confessionFrequencyWeeksProvider.future);
      await container.read(preferredWeekdayProvider.future);

      await container
          .read(preferredWeekdayProvider.notifier)
          .setPreferredWeekday(DateTime.wednesday);

      expect(
        container.read(activeUpcomingDateProvider)?.weekday,
        DateTime.wednesday,
      );
      expect(settings.values['preferred_weekday'], '3');
    },
  );

  testWidgets('Annual report filters by year and bounds year navigation', (
    WidgetTester tester,
  ) async {
    final currentYear = DateTime.now().year;
    final confessions = [
      Confession(date: DateTime(currentYear, 3, 14), parish: 'Saint Joseph'),
      Confession(date: DateTime(currentYear - 1, 12, 31), parish: 'Notre-Dame'),
      Confession(date: DateTime(currentYear + 1, 1, 1), parish: 'Saint Paul'),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(
            () => MockConfessionsNotifier(confessions),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: AnnualReportSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 confession effectuée en $currentYear'), findsOneWidget);
    final nextYearButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('annual-year-next')),
    );
    expect(nextYearButton.onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('annual-year-previous')));
    await tester.pumpAndSettle();
    expect(
      find.text('1 confession effectuée en ${currentYear - 1}'),
      findsOneWidget,
    );
    final previousYearButton = tester.widget<IconButton>(
      find.byKey(const ValueKey('annual-year-previous')),
    );
    expect(previousYearButton.onPressed, isNull);
  });

  testWidgets(
    'Annual export buttons have matching size and single-line labels',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(child: AnnualReportSection()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final imageButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Exporter en image'),
      );
      final csvButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Exporter en CSV'),
      );
      expect(
        imageButton.style?.minimumSize?.resolve({})?.height,
        csvButton.style?.minimumSize?.resolve({})?.height,
      );
      expect(imageButton.style?.minimumSize?.resolve({})?.height, 44);
      for (final button in [imageButton, csvButton]) {
        final label = tester.widget<Text>(
          find.descendant(
            of: find.byWidget(button),
            matching: find.text(
              button == imageButton ? 'Exporter en image' : 'Exporter en CSV',
            ),
          ),
        );
        expect(label.maxLines, 1);
        expect(label.softWrap, isFalse);
      }
    },
  );

  testWidgets(
    'Share-card customization loads saved pseudo and hides guest email option',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'renovo_share_pseudo': 'Pèlerin de paix',
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authStateProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) =>
                        const CustomizeShareCardModal(selectedYear: 2026),
                  ),
                  child: const Text('Personnaliser'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Personnaliser'));
      await tester.pumpAndSettle();

      expect(find.text('Bilan annuel 2026'), findsOneWidget);
      expect(find.text('Afficher mon adresse e-mail'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'Pèlerin de paix',
      );

      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Annual share card keeps its 4:5 portrait proportions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const Scaffold(
          body: Center(
            child: AnnualShareCard(
              pseudo: 'Pèlerin',
              showEmail: false,
              selectedYear: 2026,
              confessions: [],
              user: null,
            ),
          ),
        ),
      ),
    );

    final size = tester.getSize(find.byType(AnnualShareCard));
    expect(size.width, 400);
    expect(size.height, 500);
    expect(find.text('BILAN ANNUEL 2026'), findsOneWidget);
    expect(find.text('Renouveau & Paix intérieure'), findsOneWidget);
  });

  testWidgets(
    'Annual CSV includes a BOM and correctly escaped French columns',
    (WidgetTester tester) async {
      final csv = buildAnnualConfessionsCsv([
        Confession(
          date: DateTime(2026, 1, 1),
          parish: 'Paroisse; "Saint"',
          notes: 'Notes; privées',
        ),
      ]);

      expect(csv, startsWith('\uFEFFDate;Jour;Paroisse;Statut;Notes\r\n'));
      expect(
        csv,
        contains(
          '"01/01/2026";"jeudi";"Paroisse; ""Saint""";"Effectuée";"Notes; privées"',
        ),
      );
    },
  );

  testWidgets('Sign-out modal offers both data choices and can be cancelled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) =>
                      const SignOutConfirmationModal(uid: 'test-user'),
                ),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Conserver une copie sur l’appareil'), findsOneWidget);
    expect(find.text('Vider le calendrier local'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Se déconnecter du compte ?'), findsNothing);
  });

  testWidgets(
    'Displays effective confession details when selected date has a confession',
    (WidgetTester tester) async {
      final testDate = DateTime(2026, 11, 21);
      final mockConfession = Confession(
        id: 1,
        date: testDate,
        parish: 'Saint-Germain-des-Prés',
        notes: 'Pénitence: Chapelet',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            confessionsProvider.overrideWith(
              () => MockConfessionsNotifier([mockConfession]),
            ),
            notificationServiceProvider.overrideWith(
              (ref) async => MockNotificationService(),
            ),
            selectedDateProvider.overrideWith(
              () => MockSelectedDateNotifier(testDate),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('fr', 'FR'),
            supportedLocales: const [Locale('fr', 'FR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.lightTheme,
            home: const HomeScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Parish name and notes should be displayed
      expect(find.text('Saint-Germain-des-Prés'), findsOneWidget);
      expect(find.text('Pénitence: Chapelet'), findsOneWidget);
      expect(find.text('Modifier'), findsOneWidget);
      expect(find.text('Supprimer'), findsOneWidget);
    },
  );

  testWidgets(
    'Displays prediction notice when selected date is a calculated Saturday',
    (WidgetTester tester) async {
      final effectiveDate = RenovoDateUtils.normalizeDate(DateTime.now());
      final predictedSaturday = PredictionCalculator.calculatePredictions(
        latestConfessionDate: effectiveDate,
        now: effectiveDate,
      ).first;

      final mockConfession = Confession(
        id: 1,
        date: effectiveDate,
        parish: 'Notre-Dame des Victoires',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            confessionsProvider.overrideWith(
              () => MockConfessionsNotifier([mockConfession]),
            ),
            notificationServiceProvider.overrideWith(
              (ref) async => MockNotificationService(),
            ),
            selectedDateProvider.overrideWith(
              () => MockSelectedDateNotifier(predictedSaturday),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('fr', 'FR'),
            supportedLocales: const [Locale('fr', 'FR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.lightTheme,
            home: const HomeScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // The future prediction remains visible without an action to record it.
      expect(find.text('Prochaine confession prévue'), findsOneWidget);
      expect(find.text('Marquer comme effectuée'), findsNothing);
    },
  );

  testWidgets('A missed date can be marked completed later', (
    WidgetTester tester,
  ) async {
    final missedDate = RenovoDateUtils.normalizeDate(
      DateTime.now().subtract(const Duration(days: 4)),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
          selectedDateProvider.overrideWith(
            () => MockSelectedDateNotifier(missedDate),
          ),
          missedPredictionsSetProvider.overrideWithValue({missedDate}),
        ],
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          supportedLocales: const [Locale('fr', 'FR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Échéance non effectuée (délai de 72h dépassé)'),
      findsOneWidget,
    );
    expect(
      find.text('Vous pouvez enregistrer cette confession à tout moment'),
      findsOneWidget,
    );
    expect(find.text('Marquer comme effectuée'), findsOneWidget);
  });

  testWidgets('Missed deadline badge truncates on narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(250, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final missedDate = RenovoDateUtils.normalizeDate(
      DateTime.now().subtract(const Duration(days: 4)),
    );
    const missedLabel = 'Échéance non effectuée (délai de 72h dépassé)';

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          selectedDateProvider.overrideWith(
            () => MockSelectedDateNotifier(missedDate),
          ),
          missedPredictionsSetProvider.overrideWithValue({missedDate}),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(child: DetailsCard()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final badgeText = tester.widget<Text>(find.text(missedLabel));
    expect(badgeText.maxLines, 1);
    expect(badgeText.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Future selected dates remain visible but cannot be recorded', (
    WidgetTester tester,
  ) async {
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    final futureDate = today.add(const Duration(days: 1));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          confessionsProvider.overrideWith(() => MockConfessionsNotifier()),
          notificationServiceProvider.overrideWith(
            (ref) async => MockNotificationService(),
          ),
          selectedDateProvider.overrideWith(
            () => MockSelectedDateNotifier(futureDate),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr', 'FR'),
          supportedLocales: const [Locale('fr', 'FR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(RenovoDateUtils.formatFullFrenchDate(futureDate)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('quick-action-mark-done')), findsNothing);
    expect(find.byKey(const ValueKey('quick-action-plan')), findsOneWidget);
    expect(find.text('Ajouter une confession pour ce jour'), findsNothing);
  });
}
