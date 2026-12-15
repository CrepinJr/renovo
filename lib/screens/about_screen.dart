import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _guide = [
    (
      icon: Icons.event_outlined,
      title: '1. Planifier votre prochaine confession',
      description: 'Sélectionnez aujourd’hui ou une date future sur le calendrier, puis appuyez sur « Planifier » pour fixer votre prochain rendez-vous et activer les rappels progressifs (J-7, J-3, J-24h).',
      color: AppTheme.lightPrimaryContainer,
      iconColor: AppTheme.lightOnPrimaryContainer,
    ),
    (
      icon: Icons.check_circle_outline,
      title: '2. Marquer comme effectuée',
      description: 'Le jour venu (ou en sélectionnant une date passée sur le calendrier), appuyez sur « Marquer effectuée » pour enregistrer votre confession et calculer automatiquement la suivante.',
      color: AppTheme.sageTint,
      iconColor: AppTheme.sageEmerald,
    ),
    (
      icon: Icons.tune,
      title: '3. Personnaliser votre rythme',
      description: 'Ouvrez « Paramètres » dans le menu pour choisir l’intervalle qui vous convient (1 à 12 semaines) ainsi que votre jour préféré de la semaine (Lundi à Dimanche).',
      color: AppTheme.goldTint,
      iconColor: AppTheme.antiqueGold,
    ),
    (
      icon: Icons.cloud_sync_outlined,
      title: '4. Sauvegarder et restaurer',
      description: 'Connectez votre compte depuis l’en-tête ou les Paramètres pour synchroniser vos confessions planifiées et votre historique sur un nouveau téléphone.',
      color: AppTheme.lightSurfaceContainerLow,
      iconColor: AppTheme.liturgicalIndigo,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? AppTheme.darkOnSurface
        : AppTheme.lightOnSurface;
    final secondary = isDark
        ? AppTheme.darkOnSurfaceVariant
        : AppTheme.lightOnSurfaceVariant;
    final outline = isDark ? AppTheme.darkOutline : AppTheme.lightOutline;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        titleSpacing: 0,
        title: Text(
          'À propos',
          style: GoogleFonts.lora(
            color: foreground,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const CircleAvatar(
                            radius: 32,
                            backgroundColor: AppTheme.liturgicalIndigo,
                            child: Icon(
                              Icons.church_outlined,
                              color: AppTheme.antiqueGold,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Renovo',
                            style: GoogleFonts.lora(
                              color: foreground,
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Chip(
                            label: Text('Version 2.2.0'),
                            backgroundColor: AppTheme.goldTint,
                            labelStyle: TextStyle(
                              color: AppTheme.onAntiqueGold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Votre compagnon discret pour vivre le sacrement de la réconciliation avec régularité et paix.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              color: secondary,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Comment prendre en main Renovo',
                    style: GoogleFonts.lora(
                      color: foreground,
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final item in _guide) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: item.color,
                              child: Icon(
                                item.icon,
                                size: 18,
                                color: item.iconColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: foreground,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    item.description,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: secondary,
                                      fontSize: 13,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Comprendre les repères du calendrier',
                    style: GoogleFonts.lora(
                      color: foreground,
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        _LegendDescription(
                          color: AppTheme.sageEmerald,
                          title: 'Effectuée',
                          description: 'Confession vécue et enregistrée.',
                        ),
                        Divider(height: 1, color: outline),
                        _LegendDescription(
                          color: AppTheme.antiqueGold,
                          title: 'Prévue',
                          description: 'Prochaine confession planifiée par vous ou calculée selon votre rythme.',
                        ),
                        Divider(height: 1, color: outline),
                        _LegendDescription(
                          color: secondary.withValues(alpha: 0.6),
                          title: 'Non effectuée',
                          description: 'Échéance dépassée de plus de 72 heures sans confirmation.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Données locales chiffrées • Synchronisation cloud optionnelle',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: secondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendDescription extends StatelessWidget {
  const _LegendDescription({
    required this.color,
    required this.title,
    required this.description,
  });

  final Color color;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Icon(Icons.circle, size: 10, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                description,
                style: GoogleFonts.plusJakartaSans(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.darkOnSurfaceVariant
                      : AppTheme.lightOnSurfaceVariant,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
