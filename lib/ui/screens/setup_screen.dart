// lib/ui/screens/setup_screen.dart
// First launch & settings screen

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/phone_profile_provider.dart';
import '../../utils/app_theme.dart';
import '../../ui/widgets/numeric_keypad.dart';
import 'home_screen.dart';

class SetupScreen extends StatefulWidget {
  static const routeName = '/setup';

  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _labelController = TextEditingController();
  String _selectedLanguage = 'en-IN';
  bool _isSaving = false;

  final Map<String, String> _languages = {
    'en-IN': 'English',
    'hi-IN': 'हिंदी (Hindi)',
    'bn-IN': 'Bilingual (EN/HI)',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<PhoneProfileProvider>();
      if (provider.profile != null) {
        _weightController.text = provider.profile!.weightGrams.toStringAsFixed(1);
        _labelController.text = provider.profile!.deviceLabel ?? '';
        _selectedLanguage = provider.profile!.languageCode;
      }
    });
  }

  @override
  void dispose() {
    _weightController.dispose();
    _labelController.dispose();
    super.dispose();
  }

  Future<void> _openWeightKeypad() async {
    final currentWeight = double.tryParse(_weightController.text) ?? 200.0;
    final result = await NumericKeypadBottomSheet.show(
      context,
      title: 'Phone Weight',
      initialValue: currentWeight.toStringAsFixed(1),
      allowDecimal: true,
      maxDecimalPlaces: 1,
      maxIntegerDigits: 3,
      label: 'Phone Weight',
      hint: 'Weight in grams',
      onNumberChanged: (value) {},
      onConfirm: (value) {},
    );

    if (result != null && mounted) {
      setState(() {
        _weightController.text = result.toStringAsFixed(1);
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final weight = double.tryParse(_weightController.text) ?? 0;
    final provider = context.read<PhoneProfileProvider>();

    final success = await provider.saveProfile(
      weightGrams: weight,
      deviceLabel: _labelController.text.trim().isEmpty ? null : _labelController.text.trim(),
      languageCode: _selectedLanguage,
    );

    setState(() => _isSaving = false);

    if (success && mounted) {
      Navigator.pushReplacementNamed(context, HomeScreen.routeName);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.error ?? 'Failed to save profile'),
          backgroundColor: AppTheme.dangerRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceWhite,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.spacingL),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                const SizedBox(height: AppTheme.spacingXL),
                Icon(
                  Icons.scale_rounded,
                  size: 64,
                  color: AppTheme.primaryGreen,
                ),
                const SizedBox(height: AppTheme.spacingM),
                Text(
                  'Welcome to SahiTaul',
                  style: AppTheme.headlineLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTheme.spacingS),
                Text(
                  'Set up your phone to verify scale accuracy',
                  style: AppTheme.bodyLarge.copyWith(color: AppTheme.textSecondary),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppTheme.spacingXXL),

                // Phone Weight Input
                _buildSectionCard(
                  title: 'Phone Weight (with case)',
                  subtitle: 'Weigh your phone with its case on a known-accurate scale',
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: _openWeightKeypad,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppTheme.spacingL),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceGrey,
                            borderRadius: BorderRadius.circular(AppTheme.radiusL),
                            border: Border.all(color: AppTheme.borderColor, width: 2),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _weightController.text.isEmpty
                                    ? '—'
                                    : '${_weightController.text} g',
                                style: AppTheme.monospaceLarge.copyWith(
                                  color: _weightController.text.isEmpty
                                      ? AppTheme.textSecondary
                                      : AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(width: AppTheme.spacingM),
                              Icon(
                                Icons.edit_rounded,
                                color: AppTheme.primaryGreen,
                                size: 28,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spacingS),
                      Text(
                        'Tap to enter weight (100–400 g)',
                        style: AppTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingL),

                // Device Label
                _buildSectionCard(
                  title: 'Device Label (Optional)',
                  subtitle: 'e.g., "iQOO 16 + TPU case" — helps identify this profile',
                  child: TextFormField(
                    controller: _labelController,
                    decoration: InputDecoration(
                      hintText: 'My Phone + Case',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide: BorderSide(color: AppTheme.borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide: BorderSide(color: AppTheme.borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide: BorderSide(color: AppTheme.primaryGreen, width: 2),
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceGrey,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.spacingM,
                        vertical: AppTheme.spacingM,
                      ),
                    ),
                    maxLength: 50,
                  ),
                ),

                const SizedBox(height: AppTheme.spacingL),

                // Language Selector
                _buildSectionCard(
                  title: 'Language',
                  subtitle: 'Choose your preferred language',
                  child: Column(
                    children: _languages.entries.map((entry) {
                      return RadioListTile<String>(
                        title: Text(entry.value, style: AppTheme.bodyLarge),
                        value: entry.key,
                        groupValue: _selectedLanguage,
                        onChanged: (value) {
                          setState(() => _selectedLanguage = value!);
                        },
                        activeColor: AppTheme.primaryGreen,
                        contentPadding: EdgeInsets.zero,
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXL),

                // Reminder Card
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingL),
                  decoration: BoxDecoration(
                    color: AppTheme.warningAmber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    border: Border.all(color: AppTheme.warningAmber.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppTheme.warningAmber,
                        size: 28,
                      ),
                      const SizedBox(width: AppTheme.spacingM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Important Reminder',
                              style: AppTheme.titleMedium.copyWith(
                                color: AppTheme.warningAmberDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppTheme.spacingXS),
                            Text(
                              'Re-calibrate if you change your phone cover, add/remove a case, or attach any accessory. The phone weight must match what\'s currently on the scale.',
                              style: AppTheme.bodyMedium.copyWith(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXXL),

                // Save Button
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusL),
                      ),
                      elevation: 2,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            'Save & Continue',
                            style: AppTheme.titleMedium.copyWith(color: Colors.white),
                          ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXL),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Card(
      elevation: 0,
      color: AppTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        side: BorderSide(color: AppTheme.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTheme.titleMedium),
            const SizedBox(height: AppTheme.spacingXS),
            Text(subtitle, style: AppTheme.bodySmall),
            const SizedBox(height: AppTheme.spacingM),
            child,
          ],
        ),
      ),
    );
  }
}