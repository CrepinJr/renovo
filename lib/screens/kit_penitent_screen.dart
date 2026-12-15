import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme/app_theme.dart';
import '../data/models/kit_penitent_step.dart';
import '../providers/kit_penitent_provider.dart';

class KitPenitentScreen extends ConsumerWidget {
  const KitPenitentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = ref.watch(kitPenitentStepsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? AppTheme.darkOnSurface
        : AppTheme.lightOnSurface;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        titleSpacing: 0,
        title: Text(
          'Kit du pénitent',
          style: GoogleFonts.lora(
            color: foreground,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: steps.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Impossible de charger le Kit du pénitent : $error'),
            ),
          ),
          data: (items) => _KitContent(steps: items),
        ),
      ),
    );
  }
}

class _KitContent extends StatefulWidget {
  const _KitContent({required this.steps});

  final List<KitPenitentStep> steps;

  @override
  State<_KitContent> createState() => _KitContentState();
}

class _KitContentState extends State<_KitContent> {
  late final List<GlobalKey> _stepKeys;

  @override
  void initState() {
    super.initState();
    _stepKeys = List.generate(widget.steps.length, (_) => GlobalKey());
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (var index = 0; index < widget.steps.length; index++) ...[
                if (index > 0) const SizedBox(width: 6),
                ActionChip(
                  key: ValueKey('kit-step-link-${index + 1}'),
                  label: Text(widget.steps[index].shortTitle),
                  onPressed: () {
                    final target = _stepKeys[index].currentContext;
                    if (target != null) {
                      Scrollable.ensureVisible(
                        target,
                        duration: const Duration(milliseconds: 260),
                        alignment: 0.05,
                      );
                    }
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (var index = 0; index < widget.steps.length; index++) ...[
          _StepCard(
            key: _stepKeys[index],
            step: widget.steps[index],
            index: index,
          ),
          if (index != widget.steps.length - 1) const SizedBox(height: 16),
        ],
      ],
    ),
  );
}

class _StepCard extends StatelessWidget {
  const _StepCard({super.key, required this.step, required this.index});

  final KitPenitentStep step;
  final int index;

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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: SvgPicture.asset(
                  step.illustration,
                  fit: BoxFit.cover,
                  semanticsLabel: step.title,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              step.title,
              style: GoogleFonts.lora(
                color: foreground,
                fontSize: 21,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (step.groups.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (
                var groupIndex = 0;
                groupIndex < step.groups.length;
                groupIndex++
              ) ...[
                if (groupIndex > 0) ...[
                  const SizedBox(height: 12),
                  Divider(color: outline),
                ],
                _TextGroup(group: step.groups[groupIndex]),
              ],
            ],
            if (step.intro case final intro?) ...[
              const SizedBox(height: 12),
              Text(
                intro,
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.liturgicalIndigo,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  height: 1.45,
                ),
              ),
            ],
            if (step.numberedItems.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (
                var itemIndex = 0;
                itemIndex < step.numberedItems.length;
                itemIndex++
              )
                _NumberedItem(
                  number: itemIndex + 1,
                  text: step.numberedItems[itemIndex],
                  foreground: foreground,
                ),
            ],
            if (step.bulletItems.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final item in step.bulletItems)
                _BulletItem(text: item, foreground: foreground),
            ],
            if (step.callout case final callout?) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.goldTint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  callout,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppTheme.onAntiqueGold,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            if (step.intro == null &&
                step.groups.isEmpty &&
                step.numberedItems.isEmpty &&
                step.bulletItems.isEmpty)
              Text('Contenu indisponible.', style: TextStyle(color: secondary)),
          ],
        ),
      ),
    );
  }
}

class _TextGroup extends StatelessWidget {
  const _TextGroup({required this.group});

  final KitPenitentGroup group;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        group.title,
        style: GoogleFonts.plusJakartaSans(
          color: AppTheme.liturgicalIndigo,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          height: 1.45,
        ),
      ),
      const SizedBox(height: 8),
      for (final item in group.items)
        _BulletItem(
          text: item,
          foreground: Theme.of(context).colorScheme.onSurface,
        ),
    ],
  );
}

class _BulletItem extends StatelessWidget {
  const _BulletItem({required this.text, required this.foreground});

  final String text;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 7, right: 8),
          child: Icon(Icons.circle, size: 6, color: AppTheme.antiqueGold),
        ),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              color: foreground,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}

class _NumberedItem extends StatelessWidget {
  const _NumberedItem({
    required this.number,
    required this.text,
    required this.foreground,
  });

  final int number;
  final String text;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.lightPrimaryContainer,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: const TextStyle(
              color: AppTheme.lightOnPrimaryContainer,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.plusJakartaSans(
              color: foreground,
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ],
    ),
  );
}
