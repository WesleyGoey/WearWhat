import 'package:flutter/material.dart';


import '../../app/routes.dart';
import '../../data/app_state.dart';
import '../../data/auth_service.dart';
import '../../data/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/headers.dart';
import '../../widgets/profile_pickers.dart';


class BasicInfoScreen extends StatefulWidget {
  const BasicInfoScreen({super.key});


  @override
  State<BasicInfoScreen> createState() => _BasicInfoScreenState();
}


class _BasicInfoScreenState extends State<BasicInfoScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  Gender _gender = Gender.male;


  @override
  void initState() {
    super.initState();
    final suggestedName = AuthService.displayName;
    if (suggestedName != null) {
      _name.text = suggestedName;
    }
  }


  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }


  void _next() {
    final age = int.tryParse(_age.text);
    if (_name.text.trim().isEmpty || age == null || age < 1 || age > 120) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fill in your name and a valid age.')),
      );
      return;
    }
    final height = int.tryParse(_height.text);
    final weight = int.tryParse(_weight.text);
    if (height == null || height < 50 || height > 250 ||
        weight == null || weight < 20 || weight > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fill in a valid height (cm) and weight (kg).'),
        ),
      );
      return;
    }
    final state = AppState.instance;
    state.updateUser(
      UserProfile(
        name: _name.text.trim(),
        age: age,
        gender: _gender,
        skinTone: state.user.skinTone,
        undertone: state.user.undertone,
        heightCm: height,
        weightKg: weight,
      ),
    );
    Navigator.pushNamed(context, Routes.selfieIntro);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const StepHeader(step: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ScreenTitle(
                      eyebrow: 'Step 1 of 3',
                      title: 'Tell us about you',
                      subtitle: 'We use this to personalise every outfit the AI suggests.',
                    ),
                    const SizedBox(height: 24),
                    AppTextField(
                      label: 'Name',
                      controller: _name,
                      hint: 'Alex',
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      label: 'Age',
                      controller: _age,
                      hint: '21',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'Height (cm)',
                            controller: _height,
                            hint: '170',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppTextField(
                            label: 'Weight (kg)',
                            controller: _weight,
                            hint: '60',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Gender',
                      style: AppText.body(13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    GenderSelector(
                      value: _gender,
                      onChanged: (g) => setState(() => _gender = g),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: PrimaryButton(label: 'Next', onPressed: _next),
            ),
          ],
        ),
      ),
    );
  }
}
