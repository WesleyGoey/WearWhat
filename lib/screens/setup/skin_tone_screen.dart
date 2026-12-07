import 'dart:typed_data';

import 'package:flutter/material.dart';


import '../../app/routes.dart';
import '../../data/ai_config.dart';
import '../../data/ai_service.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../data/palette.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/buttons.dart';
import '../../widgets/headers.dart';
import '../../widgets/profile_pickers.dart';


class SkinToneScreen extends StatefulWidget {
  const SkinToneScreen({super.key});


  @override
  State<SkinToneScreen> createState() => _SkinToneScreenState();
}


class _SkinToneScreenState extends State<SkinToneScreen> {
  int _tone = AppState.instance.user.skinTone;
  Undertone _undertone = AppState.instance.user.undertone;
  bool _initialized = false;
  bool _retake = false;
  bool _detecting = false;
  SkinToneAnalysis? _analysis;
  String? _aiError;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map) {
      _retake = args['retake'] == true;
      final photo = args['photo'];
      if (photo is Uint8List && AiConfig.isGeminiConfigured) {
        _detect(photo);
      }
    }
  }

  Future<void> _detect(Uint8List photo) async {
    setState(() {
      _detecting = true;
      _aiError = null;
    });
    try {
      final analysis = await AiService().detectSkinTone(photo);
      if (!mounted) return;
      if (!analysis.faceFound) {
        setState(() {
          _aiError = "Couldn't see a face clearly — pick your tone manually.";
          _detecting = false;
        });
      } else {
        setState(() {
          _tone = analysis.toneIndex;
          _undertone = analysis.undertone;
          _analysis = analysis;
          _detecting = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiError = 'AI detection failed — pick your tone manually.';
        _detecting = false;
      });
    }
  }

  void _finish() {
    if (_retake) {
      Navigator.pop(context, (_tone, _undertone));
      return;
    }
    final state = AppState.instance;
    final u = state.user;
    state.updateUser(
      UserProfile(
        name: u.name,
        age: u.age,
        gender: u.gender,
        skinTone: _tone,
        undertone: _undertone,
        heightCm: u.heightCm,
        weightKg: u.weightKg,
      ),
    );
    state.finishOnboarding();
    Navigator.pushNamedAndRemoveUntil(context, Routes.main, (_) => false);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _retake
                ? const BackHeader(title: 'Skin tone')
                : const StepHeader(step: 3),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                children: [
                  const ScreenTitle(
                    eyebrow: 'Step 3 of 3',
                    title: 'Your skin tone',
                    subtitle: 'Pick the tone closest to yours so colours flatter you.',
                  ),
                  const SizedBox(height: 20),
                  Center(child: SelfieAvatar(tone: _tone)),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      'Your selfie',
                      style: AppText.body(12, color: AppColors.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SkinTonePicker(
                    selected: _tone,
                    onChanged: (i) => setState(() => _tone = i),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.goldTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.goldDark),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_detecting)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          )
                        else
                          const Icon(
                            Icons.auto_awesome,
                            color: AppColors.gold,
                            size: 20,
                          ),
                        const SizedBox(width: 12),
                        Expanded(child: _buildInfoContent()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Your palette · ${_undertone.label}',
                    style: AppText.body(13, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in paletteFor(_undertone))
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.borderSubtle),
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
                label: _retake ? 'Save skin tone' : 'Finish Setup',
                onPressed: _finish,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoContent() {
    if (_detecting) {
      return Text('Analyzing your selfie…', style: AppText.body(13));
    }
    final analysis = _analysis;
    if (analysis != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AI detected: ${skinTones[_tone].name} · ${analysis.undertone.name} undertone',
            style: AppText.body(13, weight: FontWeight.w600),
          ),
          if (analysis.note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(analysis.note, style: AppText.body(12)),
          ],
          if (analysis.flatteringColors.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Colours that suit you: ${analysis.flatteringColors.join(', ')}',
              style: AppText.body(12, color: AppColors.goldLight),
            ),
          ],
        ],
      );
    }
    if (_aiError != null) {
      return Text(_aiError!, style: AppText.body(13));
    }
    return Text(
      'AI uses your tone to suggest colours that flatter you.',
      style: AppText.body(13),
    );
  }
}
