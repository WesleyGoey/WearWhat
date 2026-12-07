import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/trends.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/chips.dart';


/// Tab Trending: tren fashion bulan ini dan seberapa banyak lemari user cocok.
class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key});


  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}


class _TrendsScreenState extends State<TrendsScreen> {
  late Future<List<Trend>> _future = TrendRepository.fetch();


  Future<void> _refresh() async {
    final next = TrendRepository.fetch();
    setState(() => _future = next);
    await next;
  }


  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Text('Trending', style: AppText.display(32)),
            const SizedBox(height: 4),
            Text(
              'Fashion trends this month',
              style: AppText.body(12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<Trend>>(
                future: _future,
                builder: (context, snap) {
                  // FutureBuilder tetap memegang data lama saat refresh.
                  if (!snap.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.gold),
                    );
                  }
                  final trends = snap.data!;
                  return RefreshIndicator(
                    color: AppColors.gold,
                    backgroundColor: AppColors.bgElevated,
                    onRefresh: _refresh,
                    child: ListenableBuilder(
                      listenable: AppState.instance,
                      builder: (context, _) => ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: trends.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, i) => _TrendCard(
                          trend: trends[i],
                          wardrobe: AppState.instance.items,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.trend, required this.wardrobe});


  final Trend trend;
  final List<ClothingItem> wardrobe;


  @override
  Widget build(BuildContext context) {
    final match = trendMatch(trend, wardrobe);
    final hosts = [
      for (final s in trend.sources)
        if ((Uri.tryParse(s)?.host ?? '').isNotEmpty) Uri.parse(s).host,
    ];


    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trend.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.display(20),
          ),
          const SizedBox(height: 6),
          Text(
            trend.description,
            style: AppText.body(13, color: AppColors.textSecondary),
          ),
          if (trend.keyPieces.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final p in trend.keyPieces) InfoChip(label: p),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            wardrobe.isEmpty
                ? 'Add clothes to see your match'
                : 'You own ${(match * 100).round()}% of this look',
            style: AppText.body(
              12,
              weight: FontWeight.w600,
              color: AppColors.gold,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: match,
              minHeight: 4,
              backgroundColor: AppColors.borderSubtle,
              color: AppColors.gold,
            ),
          ),
          if (hosts.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Sources: ${hosts.join(', ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(11, color: AppColors.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}
