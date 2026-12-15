import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../data/models/confession.dart';
import '../providers/confessions_provider.dart';
import '../providers/confession_schedule_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/predictions_provider.dart';
import '../providers/selected_date_provider.dart';
import '../services/auth_service.dart';
import 'account_cloud_backup_screen.dart';
import 'about_screen.dart';
import 'kit_penitent_screen.dart';
import 'settings_screen.dart';
import '../widgets/details_card.dart';
import '../widgets/renovo_calendar_widget.dart';
import '../widgets/schedule_confession_sheet.dart';
import 'confession_form_sheet.dart';

/// Main Calendar & Details screen of Renovo.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final confessions =
        ref.watch(confessionsProvider).asData?.value ?? const [];
    final schedule =
        ref.watch(confessionScheduleProvider).asData?.value ??
        const ConfessionSchedule();
    final activeDate = ref.watch(activeUpcomingDateProvider);
    final selectedDate = RenovoDateUtils.normalizeDate(
      ref.watch(selectedDateProvider),
    );
    final today = RenovoDateUtils.normalizeDate(DateTime.now());
    final selectedDateIsPast = selectedDate.isBefore(today);
    final selectedDateIsFuture = selectedDate.isAfter(today);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ref.watch(notificationServiceProvider);
    ref.listen(notificationServiceProvider, (previous, next) {
      next.whenOrNull(
        error: (error, stackTrace) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Notifications locales indisponibles : $error'),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        },
      );
    });
    ref.listen(confessionsProvider, (previous, next) {
      final confessions = next.asData?.value;
      if (confessions == null) return;
      _rescheduleReminders(ref, context, confessions);
    });

    final surfaceContainer = isDark
        ? AppTheme.darkSurfaceContainer
        : AppTheme.lightSurfaceContainer;
    final outlineColor = isDark ? AppTheme.darkOutline : AppTheme.lightOutline;
    final onSurface = isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface;
    final scaffoldKey = GlobalKey<ScaffoldState>();

    return Scaffold(
      key: scaffoldKey,
      drawer: _NavigationDrawer(authState: authState),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: InkWell(
          key: const ValueKey('open-navigation-drawer'),
          onTap: () => scaffoldKey.currentState?.openDrawer(),
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.menu_rounded, size: 24, color: onSurface),
                const SizedBox(width: 8),
                Text(
                  'Renovo',
                  style: GoogleFonts.lora(
                    fontSize: 28,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.25,
                    color: onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (authState.asData?.value == null)
            TextButton.icon(
              key: const ValueKey('open-account-from-cloud'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AccountCloudBackupScreen(),
                ),
              ),
              icon: const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text('Connexion'),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Tooltip(
              message: 'Aujourd’hui',
              child: InkWell(
                key: const ValueKey('select-today'),
                onTap: () {
                  final today = RenovoDateUtils.normalizeDate(DateTime.now());
                  ref.read(selectedDateProvider.notifier).selectDate(today);
                  ref.read(focusedDayProvider.notifier).setFocusedDay(today);
                },
                borderRadius: BorderRadius.circular(9999),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: surfaceContainer,
                    shape: BoxShape.circle,
                    border: Border.all(color: outlineColor, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.today_outlined, size: 18, color: onSurface),
                ),
              ),
            ),
          ),
          if (authState.asData?.value != null)
            Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Tooltip(
                message: 'Compte & Sauvegarde',
                child: InkWell(
                  key: const ValueKey('open-account-from-avatar'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AccountCloudBackupScreen(),
                    ),
                  ),
                  borderRadius: BorderRadius.circular(9999),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: surfaceContainer,
                      shape: BoxShape.circle,
                      border: Border.all(color: outlineColor, width: 1),
                    ),
                    alignment: Alignment.center,
                    child: _UserAvatar(authState: authState, size: 30),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (confessions.isEmpty &&
                  activeDate == null &&
                  !schedule.welcomeCardDismissed)
                _WelcomeCard(
                  onDismiss: () => ref
                      .read(confessionScheduleProvider.notifier)
                      .dismissWelcomeCard()
                      .catchError((Object error) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Impossible de fermer la carte : $error',
                              ),
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .error,
                            ),
                          );
                        }
                      }),
                  onPlan: () => _openScheduleSheet(
                    context,
                    ref,
                    initialDate: selectedDate,
                  ),
                  onSignIn: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AccountCloudBackupScreen(),
                    ),
                  ),
                ),
              if (activeDate != null)
                _UpcomingConfessionCard(
                  date: activeDate,
                  isManual: ref.watch(activeScheduleIsManualProvider),
                  onMarkDone: activeDate.isAfter(today)
                      ? null
                      : () => _openRecordSheet(
                          context,
                          ref,
                          initialDate: activeDate,
                        ),
                  onDelete: () =>
                      _confirmDeleteScheduledConfession(context, ref),
                ),
              _QuickActions(
                showPlan: !selectedDateIsPast,
                showMarkDone: !selectedDateIsFuture,
                onPlan: () =>
                    _openScheduleSheet(context, ref, initialDate: selectedDate),
                onMarkDone: () =>
                    _openRecordSheet(context, ref, initialDate: selectedDate),
              ),
              const RenovoCalendarWidget(),
              const SizedBox(height: 4),
              const DetailsCard(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

void _openRecordSheet(
  BuildContext context,
  WidgetRef ref, {
  DateTime? initialDate,
}) {
  final selectedDate =
      initialDate ??
      RenovoDateUtils.normalizeDate(ref.read(selectedDateProvider));
  final today = RenovoDateUtils.normalizeDate(DateTime.now());
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ConfessionFormSheet(
      initialDate: selectedDate.isAfter(today) ? today : selectedDate,
    ),
  );
}

void _openScheduleSheet(
  BuildContext context,
  WidgetRef ref, {
  DateTime? initialDate,
}) {
  showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ScheduleConfessionSheet(
      initialDate: initialDate ?? ref.read(activeUpcomingDateProvider),
    ),
  );
}

Future<void> _confirmDeleteScheduledConfession(
  BuildContext context,
  WidgetRef ref,
) async {
  final shouldDelete = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Supprimer cette confession planifiée ?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          key: const ValueKey('confirm-delete-scheduled-confession'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Supprimer'),
        ),
      ],
    ),
  );
  if (shouldDelete != true || !context.mounted) return;

  try {
    await ref
        .read(confessionScheduleProvider.notifier)
        .deleteScheduledConfession();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Confession planifiée supprimée.')),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        context: ErrorDescription('while deleting a scheduled confession'),
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Impossible de supprimer cette confession : $error'),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.onDismiss,
    required this.onPlan,
    required this.onSignIn,
  });

  final VoidCallback onDismiss;
  final VoidCallback onPlan;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Bienvenue sur Renovo',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  key: const ValueKey('dismiss-welcome-card'),
                  tooltip: 'Fermer la carte de bienvenue',
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Text(
              'Suivez votre cheminement spirituel à votre rythme, même si '
              'vous ne vous souvenez pas de votre dernière confession.',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 42,
              child: ElevatedButton.icon(
                key: const ValueKey('welcome-plan-confession'),
                onPressed: onPlan,
                icon: const Icon(Icons.event, size: 18),
                label: const Text('Planifier'),
              ),
            ),
            const Divider(height: 20),
            TextButton(
              key: const ValueKey('welcome-sign-in'),
              onPressed: onSignIn,
              child: const Text(
                'Déjà un compte ? Se connecter pour restaurer',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.showPlan,
    required this.showMarkDone,
    required this.onPlan,
    required this.onMarkDone,
  });

  final bool showPlan;
  final bool showMarkDone;
  final VoidCallback onPlan;
  final VoidCallback onMarkDone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
    child: Row(
      children: [
        if (showMarkDone)
          Expanded(
            child: ElevatedButton.icon(
              key: const ValueKey('quick-action-mark-done'),
              onPressed: onMarkDone,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('Marquer effectuée'),
            ),
          ),
        if (showPlan && showMarkDone) const SizedBox(width: 8),
        if (showPlan)
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('quick-action-plan'),
              onPressed: onPlan,
              icon: const Icon(Icons.event, size: 18),
              label: const Text('Planifier'),
            ),
          ),
      ],
    ),
  );
}

class _UpcomingConfessionCard extends StatelessWidget {
  const _UpcomingConfessionCard({
    required this.date,
    required this.isManual,
    required this.onMarkDone,
    required this.onDelete,
  });

  final DateTime date;
  final bool isManual;
  final VoidCallback? onMarkDone;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final daysUntil = date
        .difference(RenovoDateUtils.normalizeDate(DateTime.now()))
        .inDays;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isManual
                              ? 'Planifiée par vous'
                              : 'Prochaine échéance',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: AppTheme.antiqueGold,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          RenovoDateUtils.formatFullFrenchDate(date),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    daysUntil <= 0 ? 'Aujourd’hui' : 'Dans $daysUntil j.',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  if (isManual)
                    IconButton(
                      key: const ValueKey('delete-scheduled-confession'),
                      tooltip: 'Supprimer la confession planifiée',
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

void _rescheduleReminders(
  WidgetRef ref,
  BuildContext context,
  List<Confession> confessions,
) {
  unawaited(() async {
    try {
      final service = await ref.read(notificationServiceProvider.future);
      await service.rescheduleReminders(
        confessions: confessions,
        scheduledDate: ref.read(activeUpcomingDateProvider),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          context: ErrorDescription('while rescheduling confession reminders'),
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Impossible de mettre à jour les rappels : $error'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }());
}

class _NavigationDrawer extends StatelessWidget {
  const _NavigationDrawer({required this.authState});

  final AsyncValue<User?> authState;

  @override
  Widget build(BuildContext context) {
    final user = authState.asData?.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark
        ? AppTheme.darkSurfaceContainer
        : AppTheme.lightSurfaceContainer;
    final cardSurface = isDark ? AppTheme.darkSurface : AppTheme.lightSurface;
    final outline = isDark ? AppTheme.darkOutline : AppTheme.lightOutline;
    final foreground = isDark
        ? AppTheme.darkOnSurface
        : AppTheme.lightOnSurface;
    final foregroundVariant = isDark
        ? AppTheme.darkOnSurfaceVariant
        : AppTheme.lightOnSurfaceVariant;
    final connected = user != null;
    final statusLabel = connected
        ? 'Synchro cloud active'
        : authState.hasError
        ? 'Connexion indisponible'
        : authState.isLoading
        ? 'Vérification en cours'
        : 'Hors ligne • stockage local';
    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : user == null
        ? 'Mode invité'
        : user.email ?? 'Compte Renovo';

    return Drawer(
      width: 304,
      backgroundColor: surface,
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppTheme.liturgicalIndigo,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.church,
                        size: 21,
                        color: AppTheme.antiqueGold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Renovo',
                            style: GoogleFonts.lora(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: foreground,
                            ),
                          ),
                          Text(
                            'Suivi spirituel personnel',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: foregroundVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer le tiroir',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: foregroundVariant),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardSurface,
                  border: Border.all(color: outline),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _UserAvatar(authState: authState, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  color: foreground,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                user?.email ??
                                    'Vos données restent sur cet appareil',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  color: foregroundVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: connected
                            ? AppTheme.sageTint
                            : (isDark
                                  ? AppTheme.darkSurfaceContainerLow
                                  : AppTheme.lightSurfaceContainerLow),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            connected ? Icons.circle : Icons.cloud_off,
                            size: connected ? 8 : 13,
                            color: connected
                                ? AppTheme.sageEmerald
                                : foregroundVariant,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              statusLabel,
                              style: GoogleFonts.plusJakartaSans(
                                color: connected
                                    ? AppTheme.onSageTint
                                    : foregroundVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _DrawerDestination(
                icon: Icons.calendar_month_outlined,
                label: 'Calendrier',
                selected: true,
                onTap: () => Navigator.of(context).pop(),
              ),
              _DrawerDestination(
                icon: Icons.cloud_done_outlined,
                label: 'Compte & Sauvegarde',
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AccountCloudBackupScreen(),
                    ),
                  );
                },
              ),
              _DrawerDestination(
                icon: Icons.settings_outlined,
                label: 'Paramètres',
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  );
                },
              ),
              _DrawerDestination(
                icon: Icons.menu_book_outlined,
                label: 'Kit du pénitent',
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const KitPenitentScreen(),
                    ),
                  );
                },
              ),
              _DrawerDestination(
                icon: Icons.info_outline,
                label: 'À propos',
                onTap: () {
                  Navigator.of(context).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AboutScreen(),
                    ),
                  );
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  children: [
                    Divider(color: outline),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Renovo • v2.2.0',
                        style: GoogleFonts.plusJakartaSans(
                          color: foregroundVariant,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerDestination extends StatelessWidget {
  const _DrawerDestination({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? AppTheme.darkOnSurface
        : AppTheme.lightOnSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: ListTile(
        selected: selected,
        selectedTileColor: isDark
            ? AppTheme.darkPrimaryContainer
            : AppTheme.lightPrimaryContainer,
        selectedColor: isDark
            ? AppTheme.darkOnPrimaryContainer
            : AppTheme.lightOnPrimaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(icon, size: 20, color: selected ? null : foreground),
        title: Text(label),
        titleTextStyle: GoogleFonts.plusJakartaSans(
          color: selected ? null : foreground,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.authState, required this.size});

  final AsyncValue<User?> authState;
  final double size;

  @override
  Widget build(BuildContext context) {
    final user = authState.asData?.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final avatarBackground = isDark
        ? AppTheme.darkPrimaryContainer
        : AppTheme.lightPrimaryContainer;
    final avatarForeground = isDark
        ? AppTheme.darkOnPrimaryContainer
        : AppTheme.lightOnPrimaryContainer;
    final initials = _userInitials(user?.displayName, user?.email);
    final photoUrl = user?.photoURL;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: avatarBackground,
            child: photoUrl == null || photoUrl.isEmpty
                ? Text(
                    initials,
                    style: TextStyle(
                      fontSize: size * 0.32,
                      fontWeight: FontWeight.w600,
                      color: avatarForeground,
                    ),
                  )
                : ClipOval(
                    child: Image.network(
                      photoUrl,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Center(
                        child: Text(
                          initials,
                          style: TextStyle(
                            fontSize: size * 0.32,
                            fontWeight: FontWeight.w600,
                            color: avatarForeground,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          if (user != null)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: size * 0.4,
                height: size * 0.4,
                decoration: BoxDecoration(
                  color: AppTheme.sageEmerald,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppTheme.darkSurfaceContainer
                        : AppTheme.lightSurfaceContainer,
                    width: 1.5,
                  ),
                ),
                child: Icon(
                  Icons.check,
                  size: size * 0.25,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _userInitials(String? displayName, String? email) {
  final value = displayName?.trim().isNotEmpty == true
      ? displayName!.trim()
      : email?.split('@').first ?? '';
  final parts = value.split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
  final initials = parts.take(2).map((part) => part.substring(0, 1)).join();
  return initials.isEmpty ? '?' : initials.toUpperCase();
}
