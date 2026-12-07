import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/style_profile.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/headers.dart';

class StyleIdentityScreen extends StatelessWidget {
  const StyleIdentityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final state = AppState.instance;
        final profile = analyzeStyle(state.items, state.user.undertone);
        final empty = profile.itemCount == 0;
        final top = profile.archetypes.first;

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                const BackHeader(title: 'Style Identity'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      _Card(
                        title: 'Your style',
                        child: empty
                            ? Text(
                                'Your wardrobe is empty. Add a few clothes and your style will show up here.',
                                style: AppText.body(
                                  13,
                                  color: AppColors.textSecondary,
                                ),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    top.name,
                                    style: AppText.display(
                                      28,
                                      color: AppColors.goldLight,
                                    ),
                                  ),
                                  Text(
                                    'Based on ${profile.itemCount} pieces',
                                    style: AppText.body(
                                      12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  for (final a in profile.archetypes)
                                    _ArchetypeBar(
                                      share: a,
                                      highlight: a.name == top.name,
                                    ),
                                ],
                              ),
                      ),
                      if (!empty) ...[
                        _Card(
                          title: 'Dominant colours',
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final c in profile.dominantColors)
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.borderSubtle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _Card(
                          title: 'Palette fit',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Palette fit: ${(profile.paletteFit * 100).round()}%',
                                style: AppText.body(
                                  14,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'How close your colours are to the ${state.user.undertone.label.toLowerCase()} undertone palette.',
                                style: AppText.body(
                                  12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      _Card(
                        title: "This week's experiment",
                        child: Text(
                          profile.experiment,
                          style: AppText.body(14, color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.bgElevated,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.borderSubtle),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.body(16, weight: FontWeight.w600)),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _ArchetypeBar extends StatelessWidget {
  const _ArchetypeBar({required this.share, required this.highlight});

  final ArchetypeShare share;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 100,
          child: Text(
            share.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(
              13,
              weight: highlight ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: share.percent / 100,
              minHeight: 5,
              backgroundColor: AppColors.borderSubtle,
              color: AppColors.gold,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 40,
          child: Text(
            '${share.percent}%',
            textAlign: TextAlign.end,
            style: AppText.body(12, color: AppColors.textSecondary),
          ),
        ),
      ],
    ),
  );
}
