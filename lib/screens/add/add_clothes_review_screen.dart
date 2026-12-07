import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../data/ai_config.dart';
import '../../data/ai_service.dart';
import '../../data/app_state.dart';
import '../../data/clothes_cutout.dart';
import '../../data/image_processor.dart';
import '../../data/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/buttons.dart';
import '../../widgets/chips.dart';
import '../../widgets/clothing_art.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/headers.dart';

class AddClothesReviewScreen extends StatefulWidget {
  const AddClothesReviewScreen({super.key});

  @override
  State<AddClothesReviewScreen> createState() => _AddClothesReviewScreenState();
}

class _AddClothesReviewScreenState extends State<AddClothesReviewScreen> {
  static const _palette = [
    Color(0xFFF7F5F0),
    Color(0xFF243656),
    Color(0xFF6B7445),
    Color(0xFF1E1E1E),
    Color(0xFFB8925A),
    Color(0xFF4A6A96),
  ];

  final _ai = AiService();
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Uint8List? _rawPhoto;
  Uint8List? _croppedPhoto;

  ClothingCategory _category = ClothingCategory.top;
  ClothingSubtype? _subtype;
  ClothingPattern _pattern = ClothingPattern.solid;
  Set<String> _styleTags = {};
  Color _color = _palette.first;
  Color? _aiDetectedColor;
  Set<Season> _seasons = {Season.summer};

  String? _garmentDescription;
  double? _confidence;
  ClothingCategory? _aiCategory; // hasil AI; tidak ikut berubah saat user mengedit
  String? _aiLabel;
  bool _analyzing = false;
  bool _showRaw = false;
  bool _useVectorOnly = false;
  String? _aiError;
  String? _imageNote;
  bool _saving = false;
  bool _initialized = false;
  int _pipelineRunId = 0;

  // Satu id per layar: kalau Save diulang setelah gagal, foto yang sama
  // ditimpa di Storage, bukan menambah file baru.
  final _itemId = AppState.instance.newId();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Uint8List) {
      _rawPhoto = args;
      if (AiConfig.isGeminiConfigured) {
        _runAiPipeline();
      }
    }
  }

  Future<void> _runAiPipeline({ClothingCategory? focusCategory}) async {
    final photo = _rawPhoto;
    if (photo == null || !AiConfig.isGeminiConfigured) return;

    final runId = ++_pipelineRunId;
    setState(() {
      _analyzing = true;
      _aiError = null;
      _imageNote = null;
    });

    try {
      final analysis = await _ai.analyzeClothing(
        photo,
        focusCategory: focusCategory,
      );
      if (!mounted || runId != _pipelineRunId) return;

      // Baju saja (PNG transparan) kalau bisa; kalau tidak, potongan kotak.
      Uint8List? cutout;
      if (analysis.isClothing) {
        cutout = await cutoutGarment(
          photo,
          analysis.category,
          worn: analysis.isWorn,
        );
        if (!mounted || runId != _pipelineRunId) return;
      }
      var cropped = cutout;
      if (cropped == null && analysis.box2d != null) {
        cropped = await compute(
          cropByBox2dTask,
          (bytes: photo, box2d: analysis.box2d!),
        );
        if (!mounted || runId != _pipelineRunId) return;
      }

      setState(() {
        _category = analysis.category;
        _subtype = analysis.subtype;
        _pattern = analysis.pattern;
        _styleTags = {...analysis.styleTags};
        _color = analysis.color;
        _aiDetectedColor = analysis.color;
        _seasons = {...analysis.seasons};
        _garmentDescription = analysis.garmentDescription;
        _confidence = analysis.confidence;
        _aiCategory = analysis.category;
        _aiLabel = analysis.subtype?.label ?? analysis.category.label;
        _croppedPhoto = cropped;
        _imageNote = null;
        _showRaw = false;
        _useVectorOnly = false;
        _analyzing = false;
      });

      if (!analysis.isClothing) {
        setState(() {
          _aiError =
              'No clothing detected in this photo. You can tag manually or retake.';
        });
        return;
      }

      if (cutout == null) {
        setState(
          () => _imageNote = cropped == null
              ? 'Could not locate the garment — using the full photo.'
              : 'Could not cut out the garment — using a rectangle crop.',
        );
      }
    } catch (e) {
      if (!mounted || runId != _pipelineRunId) return;
      setState(() {
        _analyzing = false;
        _aiError = e.toString();
      });
    }
  }

  Future<void> _save() async {
    final state = AppState.instance;
    final category = _category;
    final name = _nameCtrl.text.trim();
    final uploadPhoto = _useVectorOnly
        ? null
        : (_croppedPhoto ?? _rawPhoto);
    setState(() => _saving = true);
    try {
      await state.addItem(
        ClothingItem(
          id: _itemId,
          name: name.isEmpty ? null : name,
          category: category,
          subtype: _subtype,
          pattern: _pattern,
          styleTags: {..._styleTags},
          color: _color,
          seasons: {..._seasons},
        ),
        photo: uploadPhoto,
      );
    } catch (e) {
      debugPrint('Save item failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          // Mode debug menampilkan error asli supaya mudah dicari penyebabnya.
          content: Text(
            kDebugMode
                ? 'Could not save: $e'
                : 'Could not save. Check your connection.',
          ),
          duration: const Duration(seconds: 8),
        ),
      );
      return;
    }
    if (!mounted) return;
    state.setTab(1);
    Navigator.popUntil(context, ModalRoute.withName(Routes.main));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${name.isEmpty ? category.label : name} saved to wardrobe.',
        ),
      ),
    );
  }

  Widget _buildHeroContent() {
    final cropped = _croppedPhoto;
    final raw = _rawPhoto;
    final Widget base;
    if (_useVectorOnly) {
      base = ClothingArt(
        category: _category,
        subtype: _subtype,
        pattern: _pattern,
        color: _color,
        size: 150,
      );
    } else if (cropped != null && !_showRaw) {
      base = ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(cropped, fit: BoxFit.contain),
          ),
        ),
      );
    } else if (raw != null) {
      base = ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Image.memory(raw, width: 200, height: 200, fit: BoxFit.cover),
      );
    } else {
      base = ClothingArt(
        category: _category,
        subtype: _subtype,
        pattern: _pattern,
        color: _color,
        size: 150,
      );
    }

    if (!_analyzing) return base;

    return Stack(
      fit: StackFit.expand,
      children: [
        Center(child: base),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: ColoredBox(
            color: Colors.black.withValues(alpha: 0.6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.gold,
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'Analyzing and cutting out...',
                    textAlign: TextAlign.center,
                    style: AppText.body(12, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner() {
    IconData icon = Icons.edit_outlined;
    String eyebrow;
    String title;
    String subtitle;

    if (_analyzing) {
      icon = Icons.auto_awesome;
      eyebrow = 'AI WORKING';
      title = 'Detecting clothing';
      subtitle = 'Reading garment type, fabric colour, pattern, and season...';
    } else if (_aiError != null) {
      icon = Icons.warning_amber_rounded;
      eyebrow = 'AI FALLBACK';
      title = 'Tag it yourself';
      subtitle = _aiError!;
    } else if (_rawPhoto == null) {
      eyebrow = 'MANUAL TAG';
      title = 'Tag it yourself';
      subtitle = 'Pick the category, type, colour, and season below.';
    } else if (!AiConfig.isGeminiConfigured) {
      eyebrow = 'AI NOT CONFIGURED';
      title = 'Tag it yourself';
      subtitle =
          'GEMINI_API_KEY not set — pick category, colour, and season below.';
    } else if (_aiCategory != null &&
        (_category != _aiCategory ||
            (_subtype?.label ?? _category.label) != _aiLabel)) {
      // User mengganti hasil AI: jangan tampilkan lagi "AI DETECTED".
      icon = Icons.edit_outlined;
      eyebrow = 'CHANGED BY YOU';
      title = _subtype?.label ?? _category.label;
      final pct = _confidence == null
          ? ''
          : ' (${(_confidence! * 100).round()}%)';
      subtitle = 'AI suggested $_aiLabel$pct. Your choice will be saved.';
      if (_category != _aiCategory) {
        subtitle = '$subtitle\nTap Re-detect to cut out this '
            '${_category.label.toLowerCase()} from the photo.';
      }
    } else if (_confidence != null && _confidence! < 0.6) {
      icon = Icons.help_outline;
      eyebrow = 'LOW CONFIDENCE · ${(_confidence! * 100).round()}%';
      title = 'Please double-check tags';
      final desc = (_garmentDescription != null && _garmentDescription!.isNotEmpty)
          ? _garmentDescription!
          : 'Adjust category, colour, or tap Re-detect if needed.';
      subtitle = _imageNote == null ? desc : '$desc\n$_imageNote';
    } else if (_confidence != null) {
      icon = Icons.auto_awesome;
      eyebrow = 'AI DETECTED · ${(_confidence! * 100).round()}%';
      title = _aiLabel ?? _category.label;
      final desc = (_garmentDescription != null && _garmentDescription!.isNotEmpty)
          ? _garmentDescription!
          : 'Review and adjust any tag below before saving.';
      subtitle = _imageNote == null ? desc : '$desc\n$_imageNote';
    } else {
      eyebrow = 'MANUAL TAG';
      title = 'Tag it yourself';
      subtitle = 'Pick the category, colour, and season below.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.goldTint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.goldDark),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.gold,
            child: Icon(icon, color: AppColors.bgBase, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(eyebrow, style: AppText.eyebrow),
                Text(title, style: AppText.body(16, weight: FontWeight.w600)),
                Text(
                  subtitle,
                  style: AppText.body(11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Color> get _swatches {
    final ai = _aiDetectedColor;
    if (ai == null) return _palette;
    final exists = _palette.any((c) => c.toARGB32() == ai.toARGB32());
    return exists ? _palette : [ai, ..._palette];
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _analyzing;
    final subtypes = ClothingSubtype.forCategory(_category);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const BackHeader(title: 'Review Item'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                children: [
                  Center(
                    child: SizedBox.square(
                      dimension: 200,
                      child: PaperCard(
                        radius: 24,
                        backgroundColor: adaptiveCardColor(_color),
                        child: _buildHeroContent(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        TextButton.icon(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            backgroundColor: AppColors.bgElevated,
                            foregroundColor: AppColors.textPrimary,
                          ),
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                          ),
                          label: const Text('Retake'),
                        ),
                        if (_rawPhoto != null && AiConfig.isGeminiConfigured)
                          TextButton.icon(
                            onPressed: _analyzing
                                ? null
                                : () =>
                                      _runAiPipeline(focusCategory: _category),
                            style: TextButton.styleFrom(
                              backgroundColor: AppColors.bgElevated,
                              foregroundColor: AppColors.gold,
                            ),
                            icon: const Icon(Icons.auto_awesome, size: 16),
                            label: const Text('Re-detect'),
                          ),
                        if (_croppedPhoto != null)
                          TextButton.icon(
                            onPressed: () => setState(() {
                              _useVectorOnly = false;
                              _showRaw = !_showRaw;
                            }),
                            style: TextButton.styleFrom(
                              backgroundColor: AppColors.bgElevated,
                              foregroundColor: AppColors.textPrimary,
                            ),
                            icon: Icon(
                              _showRaw
                                  ? Icons.layers_outlined
                                  : Icons.photo_outlined,
                              size: 16,
                            ),
                            label: Text(
                              _showRaw ? 'Cropped' : 'Original',
                            ),
                          ),
                        if (_rawPhoto != null)
                          TextButton.icon(
                            onPressed: () => setState(() {
                              _useVectorOnly = !_useVectorOnly;
                              if (_useVectorOnly) _showRaw = false;
                            }),
                            style: TextButton.styleFrom(
                              backgroundColor: AppColors.bgElevated,
                              foregroundColor: _useVectorOnly
                                  ? AppColors.gold
                                  : AppColors.textPrimary,
                            ),
                            icon: const Icon(Icons.checkroom_outlined, size: 16),
                            label: Text(
                              _useVectorOnly ? 'Photo Crop' : '2D Vector',
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildStatusBanner(),
                  const SizedBox(height: 20),
                  AppTextField(
                    label: 'Name',
                    controller: _nameCtrl,
                    hint: 'e.g. White ${_subtype?.label ?? _category.label}',
                    icon: Icons.label_outline,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Category',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in ClothingCategory.values)
                        PillChip(
                          label: c.label,
                          selected: c == _category,
                          onTap: () => setState(() {
                            _category = c;
                            if (_subtype != null && _subtype!.category != c) {
                              _subtype = null;
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Type',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final st in subtypes)
                        PillChip(
                          label: st.label,
                          outlined: true,
                          selected: st == _subtype,
                          onTap: () => setState(
                            () => _subtype = (_subtype == st) ? null : st,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Pattern',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final p in ClothingPattern.values)
                        PillChip(
                          label: p.label,
                          outlined: true,
                          selected: p == _pattern,
                          onTap: () => setState(() => _pattern = p),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Colour',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final c in _swatches)
                        GestureDetector(
                          onTap: () => setState(() => _color = c),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: c.toARGB32() == _color.toARGB32()
                                    ? AppColors.gold
                                    : AppColors.borderSubtle,
                                width: c.toARGB32() == _color.toARGB32()
                                    ? 3
                                    : 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Season',
                          style: AppText.body(
                            13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        TextSpan(
                          text: '  · select all that fit',
                          style: AppText.body(
                            11,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in Season.values)
                        PillChip(
                          label: s.label,
                          icon: s.icon,
                          outlined: true,
                          selected: _seasons.contains(s),
                          onTap: () => setState(
                            () => _seasons.contains(s)
                                ? _seasons.remove(s)
                                : _seasons.add(s),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: PrimaryButton(
                label: _saving ? 'Saving...' : 'Save to Wardrobe',
                onPressed: busy ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
