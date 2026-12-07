import 'package:flutter/material.dart';


import '../../app/routes.dart';
import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/headers.dart';
import '../../widgets/profile_pickers.dart';


class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});


  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}


class _EditProfileScreenState extends State<EditProfileScreen> {
  final _user = AppState.instance.user;
  late final _name = TextEditingController(text: _user.name);
  late final _age = TextEditingController(text: '${_user.age}');
  late final _height = TextEditingController(
    text: _user.heightCm > 0 ? '${_user.heightCm}' : '',
  );
  late final _weight = TextEditingController(
    text: _user.weightKg > 0 ? '${_user.weightKg}' : '',
  );
  late Gender _gender = _user.gender;
  late int _tone = _user.skinTone;
  late Undertone _undertone = _user.undertone;


  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }


  void _save() {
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
    AppState.instance.updateUser(
      UserProfile(
        name: _name.text.trim(),
        age: age,
        gender: _gender,
        skinTone: _tone,
        undertone: _undertone,
        heightCm: height,
        weightKg: weight,
      ),
    );
    Navigator.pop(context);
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const BackHeader(title: 'Edit Profile'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Center(
                    child: Stack(
                      children: [
                        SelfieAvatar(tone: _tone, size: 84),
                        const Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 13,
                            backgroundColor: AppColors.gold,
                            child: Icon(
                              Icons.photo_camera,
                              size: 14,
                              color: AppColors.bgBase,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: () async {
                        final tone = await Navigator.pushNamed<Object?>(
                          context,
                          Routes.selfie,
                          arguments: {'retake': true},
                        );
                        if (!context.mounted) return;
                        if (tone is (int, Undertone)) {
                          setState(() {
                            _tone = tone.$1;
                            _undertone = tone.$2;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Skin tone updated — tap Save to keep it.',
                              ),
                            ),
                          );
                        }
                      },
                      child: Text(
                        'Retake selfie',
                        style: AppText.body(
                          12,
                          weight: FontWeight.w600,
                          color: AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppTextField(label: 'Name', controller: _name),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Age',
                    controller: _age,
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 14),
                  Text(
                    'Gender',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  GenderSelector(
                    value: _gender,
                    onChanged: (g) => setState(() => _gender = g),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Skin tone',
                    style: AppText.body(13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  SkinTonePicker(
                    selected: _tone,
                    compact: true,
                    onChanged: (i) => setState(() => _tone = i),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlineGoldButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Save Changes',
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
