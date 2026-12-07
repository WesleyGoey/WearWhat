import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/weather_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/clothing_art.dart';
import '../../widgets/item_image.dart';
import '../../widgets/profile_pickers.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 18) return 'Good afternoon,';
    return 'Good evening,';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final state = AppState.instance;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(1.1, -1.1),
              radius: .9,
              colors: [Color(0x66C9A45C), AppColors.bgBase],
            ),
          ),
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: AppText.body(
                              14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(state.user.name, style: AppText.display(28)),
                        ],
                      ),
                    ),
                    CircleIconButton(
                      icon: Icons.notifications_none,
                      tooltip: 'Notifications',
                      onPressed: () => ScaffoldMessenger.of(context)
                          .showSnackBar(
                            const SnackBar(
                              content: Text('No new notifications.'),
                            ),
                          ),
                    ),
                    const SizedBox(width: 10),
                    // Revisi usability: avatar jadi tombol ke Profile.
                    GestureDetector(
                      onTap: () => state.setTab(3),
                      child: SelfieAvatar(tone: state.user.skinTone, size: 44),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const _WeatherCard(),
                const SizedBox(height: 24),
                _SectionTitle(
                  title: "Today's Outfit",
                  action: 'See calendar',
                  onTap: () => state.setTab(2),
                ),
                const SizedBox(height: 12),
                const _TodayOutfitCard(),
                const SizedBox(height: 24),
                _SectionTitle(
                  title: 'Recent Outfits',
                  hint: 'Tap a card for details',
                  onTap: () => state.setTab(1),
                ),
                const SizedBox(height: 12),
                const _RecentOutfits(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.action,
    this.hint,
    required this.onTap,
  });

  final String title;
  final String? action;
  final String? hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body(17, weight: FontWeight.w600),
            ),
          ),
          if (action == null) ...[
            const Icon(Icons.chevron_right, color: AppColors.gold),
            // Revisi usability (Temuan 2): petunjuk bahwa kartu bisa di-tap.
            if (hint != null)
              Expanded(
                child: Text(
                  hint!,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body(11, color: AppColors.textTertiary),
                ),
              ),
          ] else ...[
            const Spacer(),
            Text(
              action!,
              style: AppText.body(
                12,
                weight: FontWeight.w500,
                color: AppColors.gold,
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.gold, size: 18),
          ],
        ],
      ),
    );
  }
}

class _WeatherCard extends StatefulWidget {
  const _WeatherCard();

  @override
  State<_WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<_WeatherCard> {
  @override
  void initState() {
    super.initState();
    final s = AppState.instance;
    if (s.weatherStale && !s.weatherLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => s.refreshWeather());
    }
  }

  Future<void> _loadWeather() => AppState.instance.refreshWeather();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) {
        final s = AppState.instance;
        final weather = s.weather;
        final isLoading =
            s.weatherLoading || (weather == null && s.weatherError == null);
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.bgSurface.withValues(alpha: .85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.goldDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      "TODAY'S WEATHER",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.eyebrow,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Change location',
                    padding: const EdgeInsets.all(6),
                    constraints: const BoxConstraints(),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => const _LocationSheet(),
                    ),
                    icon: const Icon(
                      Icons.edit_location_alt_outlined,
                      size: 18,
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.gold),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          weather == null
                              ? Icons.wb_sunny_outlined
                              : _weatherIcon(weather.condition),
                          size: 12,
                          color: AppColors.goldLight,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isLoading
                              ? 'Loading'
                              : weather == null
                              ? 'No data'
                              : 'Feels ${weather.feelsLike.round()}°',
                          style: AppText.body(
                            11,
                            weight: FontWeight.w600,
                            color: AppColors.goldLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    weather == null
                        ? isLoading
                              ? Icons.location_searching
                              : Icons.location_off_outlined
                        : _weatherIcon(weather.condition),
                    color: AppColors.gold,
                    size: 34,
                  ),
                  const SizedBox(width: 12),
                  if (weather != null) ...[
                    Text(
                      '${weather.temperature.round()}°',
                      style: AppText.display(32),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            weather.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(14, weight: FontWeight.w600),
                          ),
                          Text(
                            s.manualPlace == null
                                ? s.weatherPlace ?? ''
                                : '${s.weatherPlace} · manual',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(
                              12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    Expanded(
                      child: Text(
                        isLoading
                            ? 'Finding your local weather...'
                            : (s.weatherError ?? 'No weather data'),
                        maxLines: isLoading ? 1 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(
                          12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (weather != null) ...[
                const Divider(color: AppColors.borderSubtle, height: 20),
                Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome,
                      size: 14,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _weatherAdvice(weather),
                        style: AppText.body(12),
                      ),
                    ),
                  ],
                ),
              ] else if (!isLoading) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _loadWeather,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Try again'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.gold),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  IconData _weatherIcon(String condition) {
    return switch (condition.toLowerCase()) {
      'clear' => Icons.wb_sunny_outlined,
      'clouds' => Icons.cloud_outlined,
      'rain' || 'drizzle' => Icons.umbrella_outlined,
      'thunderstorm' => Icons.thunderstorm_outlined,
      'snow' => Icons.ac_unit,
      _ => Icons.wb_cloudy_outlined,
    };
  }

  String _weatherAdvice(CurrentWeather weather) {
    final condition = weather.condition.toLowerCase();
    if (condition == 'rain' ||
        condition == 'drizzle' ||
        condition == 'thunderstorm') {
      return 'Rain or storms are present; bring an umbrella and a light layer.';
    }
    if (weather.temperature >= 30) {
      return 'Light, breathable fabrics like linen or cotton work well today.';
    }
    if (weather.temperature <= 18) {
      return 'Consider adding a warm layer before heading out.';
    }
    return 'Comfortable weather for a light, breathable outfit.';
  }
}

/// Sheet ganti lokasi: cari kota, pilih hasil, atau kembali ke GPS.
class _LocationSheet extends StatefulWidget {
  const _LocationSheet();

  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  final _query = TextEditingController();
  List<WeatherPlace>? _results;
  String? _error;
  bool _searching = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    final service = WeatherService();
    try {
      final results = await service.searchPlaces(_query.text);
      if (mounted) setState(() => _results = results);
    } on WeatherException catch (e) {
      if (mounted) {
        setState(() {
          _results = null;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _results = null;
          _error = 'Could not search for that city.';
        });
      }
    } finally {
      service.dispose();
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textTertiary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Change Location', style: AppText.display(24)),
            const SizedBox(height: 16),
            AppTextField(
              label: 'City',
              controller: _query,
              hint: 'e.g. Bandung',
              icon: Icons.search,
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: _searching ? 'Searching...' : 'Search',
              onPressed: _searching ? null : _search,
            ),
            const SizedBox(height: 8),
            if (_error != null)
              Text(
                _error!,
                style: AppText.body(12, color: AppColors.danger),
              ),
            if (results != null && results.isEmpty)
              Text(
                'No cities found.',
                style: AppText.body(12, color: AppColors.textSecondary),
              ),
            for (final p in results ?? const <WeatherPlace>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name, style: AppText.body(15)),
                subtitle: Text(
                  p.country,
                  style: AppText.body(12, color: AppColors.textSecondary),
                ),
                onTap: () {
                  AppState.instance.setManualPlace(p);
                  Navigator.pop(context);
                },
              ),
            const Divider(color: AppColors.borderSubtle, height: 24),
            TextButton.icon(
              onPressed: () {
                AppState.instance.setManualPlace(null);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.my_location, size: 16),
              label: const Text('Use GPS location'),
              style: TextButton.styleFrom(foregroundColor: AppColors.gold),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayOutfitCard extends StatefulWidget {
  const _TodayOutfitCard();

  @override
  State<_TodayOutfitCard> createState() => _TodayOutfitCardState();
}

class _TodayOutfitCardState extends State<_TodayOutfitCard> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final today = dateOnly(DateTime.now());
    final outfits = state.outfitsOn(today);

    if (outfits.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.bgSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          children: [
            Text(
              'No outfit planned for today',
              style: AppText.body(14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            OutlineGoldButton(
              label: 'Choose outfit',
              icon: Icons.add,
              height: 44,
              onPressed: () => state.setTab(2),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 168,
      child: PageView.builder(
        itemCount: outfits.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (context, i) {
          final o = outfits[i];
          final items = state.itemsOf(o);
          return GestureDetector(
            onTap: () => Navigator.pushNamed(
              context,
              Routes.outfitDetail,
              arguments: {'outfitId': o.id, 'date': today},
            ),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 110,
                    child: PaperCard(
                      child: OutfitArt(items: items, height: 130),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${fmtDay(today).toUpperCase()} · ${i + 1} OF ${outfits.length}',
                                style: AppText.eyebrow,
                              ),
                            ),
                            for (var d = 0; d < outfits.length; d++)
                              Container(
                                width: d == _page ? 12 : 5,
                                height: 5,
                                margin: const EdgeInsets.only(left: 3),
                                decoration: BoxDecoration(
                                  color: d == _page
                                      ? AppColors.gold
                                      : AppColors.textTertiary,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(o.name, style: AppText.display(22)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (final it in items.take(3))
                              Container(
                                width: 40,
                                height: 40,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: adaptiveCardColor(it.color),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                child: ItemImage(item: it, size: 32),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'See more ›',
                          style: AppText.body(
                            12,
                            weight: FontWeight.w500,
                            color: AppColors.gold,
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
      ),
    );
  }
}

class _RecentOutfits extends StatelessWidget {
  const _RecentOutfits();

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final today = dateOnly(DateTime.now());
    final recent = <(DateTime, Outfit)>[
      for (var d = 0; d < 14; d++)
        for (final o in state.outfitsOn(today.subtract(Duration(days: d))))
          (today.subtract(Duration(days: d)), o),
    ].take(8).toList();

    String label(DateTime d) {
      final diff = today.difference(d).inDays;
      if (diff == 0) return 'Today';
      if (diff == 1) return 'Yesterday';
      return '${d.day} ${monthShort[d.month - 1]}';
    }

    if (recent.isEmpty) {
      return Text(
        'Outfits you wear will show up here.',
        style: AppText.body(13, color: AppColors.textSecondary),
      );
    }

    return SizedBox(
      height: 150,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: recent.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final (date, outfit) = recent[i];
          return Column(
            children: [
              SizedBox(
                width: 92,
                height: 120,
                child: PaperCard(
                  onTap: () => Navigator.pushNamed(
                    context,
                    Routes.outfitDetail,
                    arguments: {'outfitId': outfit.id, 'date': date},
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: OutfitArt(
                          items: state.itemsOf(outfit),
                          height: 110,
                        ),
                      ),
                      // Revisi usability (Temuan 2): panah bulat emas = bisa di-tap.
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: AppColors.bgElevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.gold),
                          ),
                          child: const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                label(date),
                style: AppText.body(11, color: AppColors.textSecondary),
              ),
            ],
          );
        },
      ),
    );
  }
}
