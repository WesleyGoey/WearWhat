import 'dart:math';


import 'package:flutter/material.dart';


import '../../data/ai_config.dart';
import '../../data/ai_service.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/outfit_score.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/clothing_art.dart';
import '../../widgets/frames.dart';
import '../../widgets/headers.dart';
import '../../widgets/item_image.dart';
import 'save_outfit_sheet.dart';


/// Buat outfit baru, atau edit outfit lama.
/// arguments (opsional): {'outfitId': String, 'date': DateTime}.
class AddOutfitScreen extends StatefulWidget {
  const AddOutfitScreen({super.key});


  @override
  State<AddOutfitScreen> createState() => _AddOutfitScreenState();
}


class _AddOutfitScreenState extends State<AddOutfitScreen> {
  final _state = AppState.instance;
  final _ai = AiService();
  final _prompt = TextEditingController();
  final _rng = Random();
  final Map<ClothingCategory, String> _selected = {};
  final List<Set<String>> _history = [];
  ClothingCategory _tab = ClothingCategory.top;
  String? _aiMessage;
  String _lastRequest = '';
  Outfit? _editing;
  DateTime? _date;
  DayActivity? _activity;
  bool _loaded = false;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    if (_state.weather == null && !_state.weatherLoading) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _state.refreshWeather(),
      );
    }
  }


  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _date = args['date'] as DateTime?;
      if (_date != null) _activity = _state.activityOn(dateOnly(_date!));
      final id = args['outfitId'] as String?;
      _editing = id == null ? null : _state.outfitOrNull(id);
      if (_editing != null) _selected.addAll(_editing!.items);
    }
  }


  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }


  /// Cuaca hanya berlaku untuk hari ini (aplikasi belum punya prakiraan).
  bool get _isToday =>
      _date == null || dateOnly(_date!) == dateOnly(DateTime.now());

  void _setActivity(DayActivity a) {
    setState(() => _activity = _activity == a ? null : a);
    // Tapping the selected chip again only cancels it for this request.
    if (_date != null && _activity == a) {
      _state.setActivity(dateOnly(_date!), a);
    }
  }

  List<ClothingItem> get _selectedItems => [
    for (final c in ClothingCategory.values)
      if (_selected[c] != null) _state.item(_selected[c]!),
  ];


  Future<void> _generate() async {
    if (_generating) return;
    FocusScope.of(context).unfocus();
    final request = _prompt.text.trim();
    if (request != _lastRequest) {
      _history.clear();
      _lastRequest = request;
    }

    setState(() {
      _generating = true;
      _aiMessage = 'Styling your look…';
    });

    try {
      if (AiConfig.isGeminiConfigured) {
        final suggestion = await _ai.suggestOutfit(
          wardrobe: _state.items,
          user: _state.user,
          weather: _isToday ? _state.weather : null,
          request: request,
          avoid: _history,
          activity: _activity,
        );
        if (!mounted) return;
        setState(() {
          _selected
            ..clear()
            ..addAll(suggestion.items);
          _history.add(suggestion.items.values.toSet());
          _aiMessage = suggestion.message;
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _randomPick();
        _aiMessage = 'AI stylist unavailable — here is a quick random pick.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _randomPick();
        _aiMessage = 'AI stylist unavailable — here is a quick random pick.';
      });
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  void _randomPick() {
    final w = _state.weather;
    final cond = w?.condition.toLowerCase();
    final needOuter =
        w != null &&
        (w.feelsLike < 24 ||
            cond == 'rain' ||
            cond == 'drizzle' ||
            cond == 'thunderstorm');
    _selected.clear();
    for (final c in [
      ClothingCategory.top,
      ClothingCategory.bottom,
      if (needOuter) ClothingCategory.outer,
      ClothingCategory.shoes,
      if (_rng.nextBool()) ClothingCategory.hat,
      if (_rng.nextBool()) ClothingCategory.accessory,
    ]) {
      final options = _state.items
          .where((i) => i.category == c && !i.cooldown)
          .toList();
      if (options.isNotEmpty) {
        _selected[c] = options[_rng.nextInt(options.length)].id;
      }
    }
  }


  void _toggle(ClothingItem item) {
    setState(() {
      if (_selected[item.category] == item.id) {
        _selected.remove(item.category);
      } else {
        _selected[item.category] = item.id;
      }
    });
  }


  Future<void> _save() async {
    if (_selected.length < 2) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Pick at least 2 items.')));
      return;
    }
    final result = await showSaveOutfitSheet(
      context,
      items: _selectedItems,
      initialDate: _date,
    );
    if (result == null || !mounted) return;


    final outfit =
        _editing ??
        Outfit(
          id: _state.newId(),
          name: 'Outfit ${_state.outfits.length + 1}',
          items: {},
        );
    outfit.items = Map.of(_selected);
    _state.saveOutfit(outfit);
    if (result.date != null &&
        !_state.outfitsOn(result.date!).contains(outfit)) {
      _state.plan(result.date!, outfit.id);
    }
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('${outfit.name} saved.')));
  }


  @override
  Widget build(BuildContext context) {
    final items = _state.items.where((i) => i.category == _tab).toList();
    // Live score; recomputed on every rebuild (selection changes call setState).
    final score = _selected.length >= 2
        ? scoreOutfit(_selectedItems, _state.user.undertone)
        : null;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            BackHeader(title: _editing == null ? 'Add Outfit' : 'Edit Outfit'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  _PromptField(
                    controller: _prompt,
                    loading: _generating,
                    onSend: _generate,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in DayActivity.values)
                        PillChip(
                          label: a.label,
                          selected: _activity == a,
                          onTap: () => _setActivity(a),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: _state,
                    builder: (context, _) {
                      final w = _state.weather;
                      final weatherText = w != null
                          ? '${w.temperature.round()}° ${w.description}'
                          : 'Weather unavailable';
                      final toneIdx = _state.user.skinTone.clamp(
                        0,
                        skinTones.length - 1,
                      );
                      final toneName = skinTones[toneIdx].name;
                      return Text(
                        '$weatherText · $toneName skin tone',
                        style: AppText.body(12, color: AppColors.textTertiary),
                      );
                    },
                  ),
                  if (!_isToday)
                    Text(
                      "Weather isn't used for other days yet.",
                      style: AppText.body(11, color: AppColors.textTertiary),
                    ),
                  if (_aiMessage != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 13,
                          backgroundColor: AppColors.goldTint,
                          child: Icon(
                            Icons.auto_awesome,
                            size: 13,
                            color: AppColors.gold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.bgElevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(_aiMessage!, style: AppText.body(12)),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 190,
                    child: PaperCard(
                      radius: 22,
                      child: Stack(
                        children: [
                          Center(
                            child: _selected.isEmpty
                                ? Text(
                                    'Pick items below or ask the AI',
                                    style: AppText.body(
                                      13,
                                      color: AppColors.textTertiary,
                                    ),
                                  )
                                : OutfitArt(items: _selectedItems, height: 175),
                          ),
                          if (_selected[ClothingCategory.outer] == null)
                            Positioned(
                              right: 16,
                              top: 40,
                              child: GestureDetector(
                                onTap: () => setState(
                                  () => _tab = ClothingCategory.outer,
                                ),
                                child: DashedBox(
                                  radius: 12,
                                  color: AppColors.textTertiary,
                                  child: SizedBox(
                                    width: 70,
                                    height: 100,
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.add,
                                          color: AppColors.textTertiary,
                                        ),
                                        Text(
                                          'Outer',
                                          style: AppText.body(
                                            11,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (score != null) ...[
                    _MatchScoreCard(score: score),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    children: [
                      OutlineGoldButton(
                        label: 'Regenerate',
                        icon: Icons.refresh,
                        height: 42,
                        expand: false,
                        onPressed: _generating ? null : _generate,
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'or edit manually below',
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body(12, color: AppColors.textTertiary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final c in ClothingCategory.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: PillChip(
                              label: c.label,
                              selected: c == _tab,
                              onTap: () => setState(() => _tab = c),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (final it in items)
                        PaperCard(
                          selected: _selected[it.category] == it.id,
                          dimmed: it.cooldown,
                          backgroundColor: adaptiveCardColor(
                            it.color,
                            dimmed: it.cooldown,
                          ),
                          badge: it.cooldown ? const CooldownBadge() : null,
                          onTap: () => _toggle(it),
                          child: ItemImage(item: it, size: 72),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: PrimaryButton(label: 'Save Outfit', onPressed: _save),
            ),
          ],
        ),
      ),
    );
  }
}


/// Kartu skor kecocokan outfit: persentase dan alasan singkat.
class _MatchScoreCard extends StatelessWidget {
  const _MatchScoreCard({required this.score});

  final OutfitScore score;

  @override
  Widget build(BuildContext context) {
    final p = score.percent;
    final color = p >= 75
        ? AppColors.gold
        : (p >= 50 ? AppColors.textPrimary : AppColors.danger);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$p%', style: AppText.display(26, color: color)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Match score',
                  style: AppText.body(12, weight: FontWeight.w600),
                ),
                for (final n in score.notes)
                  Text(
                    n,
                    style: AppText.body(12, color: AppColors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _PromptField extends StatelessWidget {
  const _PromptField({
    required this.controller,
    required this.onSend,
    this.loading = false,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.goldDark),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: AppColors.gold, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: loading ? null : (_) => onSend(),
              cursorColor: AppColors.gold,
              style: AppText.body(14),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Describe a mood, colour or season...',
                hintStyle: AppText.body(14, color: AppColors.textTertiary),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Generate',
            onPressed: loading ? null : onSend,
            style: IconButton.styleFrom(backgroundColor: AppColors.gold),
            icon: loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.bgBase,
                    ),
                  )
                : const Icon(Icons.send, color: AppColors.bgBase, size: 18),
          ),
        ],
      ),
    );
  }
}
