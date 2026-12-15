import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:table_calendar/table_calendar.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/prediction_calculator.dart';
import '../providers/confession_schedule_provider.dart';
import '../providers/frequency_provider.dart';
import '../providers/preferred_weekday_provider.dart';

class ScheduleConfessionSheet extends ConsumerStatefulWidget {
  const ScheduleConfessionSheet({super.key, this.initialDate});

  final DateTime? initialDate;

  @override
  ConsumerState<ScheduleConfessionSheet> createState() =>
      _ScheduleConfessionSheetState();
}

class _ScheduleConfessionSheetState
    extends ConsumerState<ScheduleConfessionSheet> {
  late DateTime _selectedDate;
  late DateTime _focusedDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    final proposed = RenovoDateUtils.normalizeDate(widget.initialDate ?? today);
    _selectedDate = proposed.isBefore(today) ? today : proposed;
    _focusedDate = _selectedDate;
  }

  Future<void> _confirm() async {
    if (_selectedDate.isBefore(RenovoDateUtils.normalizeDate(DateTime.now()))) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref
          .read(confessionScheduleProvider.notifier)
          .scheduleConfession(_selectedDate);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Prochaine confession reprogrammée.')),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de planifier cette date : $error'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final weeks =
        ref.watch(confessionFrequencyWeeksProvider).asData?.value ??
        PredictionCalculator.defaultCycleWeeks;
    final weekday =
        ref.watch(preferredWeekdayProvider).asData?.value ?? DateTime.saturday;
    final weekdayLabel = _weekdayNames[weekday - 1];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? AppTheme.darkOnSurface
        : AppTheme.lightOnSurface;
    final muted = isDark
        ? AppTheme.darkOnSurfaceVariant
        : AppTheme.lightOnSurfaceVariant;
    final today = RenovoDateUtils.normalizeDate(DateTime.now());

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: isDark
              ? AppTheme.darkSurfaceContainer
              : AppTheme.lightSurfaceContainer,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppTheme.darkOutline
                        : AppTheme.lightOutline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Planifier une confession',
                      style: GoogleFonts.lora(
                        color: foreground,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: TableCalendar<void>(
                    locale: 'fr_FR',
                    firstDay: today,
                    lastDay: DateTime(2035, 12, 31),
                    focusedDay: _focusedDate,
                    currentDay: today,
                    selectedDayPredicate: (day) =>
                        RenovoDateUtils.isSameDay(day, _selectedDate),
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    availableCalendarFormats: const {
                      CalendarFormat.month: 'Mois',
                    },
                    calendarFormat: CalendarFormat.month,
                    onDaySelected: (selected, focused) {
                      if (RenovoDateUtils.normalizeDate(selected)
                          .isBefore(today)) {
                        return;
                      }
                      setState(() {
                        _selectedDate = RenovoDateUtils.normalizeDate(selected);
                        _focusedDate = focused;
                      });
                    },
                    onPageChanged: (focused) =>
                        setState(() => _focusedDate = focused),
                    calendarStyle: CalendarStyle(
                      outsideDaysVisible: false,
                      selectedDecoration: const BoxDecoration(
                        color: AppTheme.liturgicalIndigo,
                        shape: BoxShape.circle,
                      ),
                      todayDecoration: BoxDecoration(
                        color: AppTheme.liturgicalIndigo.withValues(
                          alpha: 0.14,
                        ),
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: const TextStyle(
                        color: AppTheme.liturgicalIndigo,
                      ),
                      defaultTextStyle: TextStyle(color: foreground),
                      weekendTextStyle: TextStyle(color: foreground),
                      disabledTextStyle: TextStyle(
                        color: muted.withValues(alpha: 0.35),
                      ),
                    ),
                    enabledDayPredicate: (day) =>
                        !RenovoDateUtils.normalizeDate(day).isBefore(today),
                    headerStyle: HeaderStyle(
                      titleTextStyle: GoogleFonts.plusJakartaSans(
                        color: foreground,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      formatButtonVisible: false,
                      leftChevronIcon: Icon(Icons.chevron_left, color: muted),
                      rightChevronIcon: Icon(
                        Icons.chevron_right,
                        color: foreground,
                      ),
                    ),
                    daysOfWeekStyle: DaysOfWeekStyle(
                      weekdayStyle: TextStyle(color: muted, fontSize: 11),
                      weekendStyle: TextStyle(color: muted, fontSize: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.goldTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.autorenew,
                      color: AppTheme.antiqueGold,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Échéance fixée au ${RenovoDateUtils.formatFullFrenchDate(_selectedDate)} — '
                        'Les prochaines confessions seront automatiquement recalculées tous les '
                        '$weeks semaines le $weekdayLabel.',
                        style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.onAntiqueGold,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _confirm,
                  icon: const Icon(Icons.check),
                  label: const Text('Confirmer cette date'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _weekdayNames = [
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];
