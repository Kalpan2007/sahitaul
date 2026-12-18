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

  static const List<({String code, String label})> _languageOptions = [
    (code: 'en-IN', label: 'English'),
    (code: 'hi-IN', label: 'हिन्दी'),
    (code: 'bn-IN', label: 'En / हिं'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = context.read<PhoneProfileProvider>();
      if (!provider.hasProfile) {
        await provider.loadProfile();
      }
      if (!mounted) return;
      if (provider.profile != null) {
        if (!Navigator.canPop(context)) {
          Navigator.pushReplacementNamed(context, HomeScreen.routeName);
          return;
        }
        setState(() {
          _weightController.text =
              provider.profile!.weightGrams.toStringAsFixed(1);
          _labelController.text = provider.profile!.deviceLabel ?? '';
          _selectedLanguage = provider.profile!.languageCode;
        });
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
    final result = await NumericKeypadBottomSheet.show(
      context,
      title: 'Phone Weight',
      initialValue: _weightController.text,
      allowDecimal: true,
      maxDecimalPlaces: 1,
      maxIntegerDigits: 3,
      label: 'Phone Weight (g)',
      hint: 'e.g., 210',
      onNumberChanged: (value) {},
      onConfirm: (value) {},
    );

    if (result != null && mounted) {
      setState(() {
        _weightController.text = result.toStringAsFixed(1);
      });
      if (result >= 100 && result <= 400) {
        final provider = context.read<PhoneProfileProvider>();
        await provider.saveProfile(
          weightGrams: result,
          deviceLabel: _labelController.text.trim().isEmpty
              ? null
              : _labelController.text.trim(),
          languageCode: _selectedLanguage,
        );
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final weight = double.tryParse(_weightController.text) ?? 0;
    if (weight <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your phone weight first'),
          backgroundColor: AppTheme.dangerRed,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final provider = context.read<PhoneProfileProvider>();
    final success = await provider.saveProfile(
      weightGrams: weight,
      deviceLabel: _labelController.text.trim().isEmpty
          ? null
          : _labelController.text.trim(),
      languageCode: _selectedLanguage,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      Navigator.pushReplacementNamed(context, HomeScreen.routeName);
    } else {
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
    final hasWeight = _weightController.text.isNotEmpty;

    return Scaffold(
      backgroundColor: AppTheme.surfaceGrey,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spacingL,
            vertical: AppTheme.spacingL,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppTheme.spacingM),

                // Onboarding Header
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(AppTheme.spacingM),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppTheme.radiusXL),
                    ),
                    child: const Icon(
                      Icons.scale_rounded,
                      size: 44,
                      color: AppTheme.primaryGreen,
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.spacingM),
                Text(
                  'SahiTaul · सही तौल',
                  style: AppTheme.headlineLarge.copyWith(fontSize: 28),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTheme.spacingXS),
                Text(
                  'Set up your phone weight to verify any scale',
                  style: AppTheme.bodyMedium.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: AppTheme.spacingXL),

                // Phone Weight Card
                _buildSectionCard(
                  title: 'Phone Weight (with case)',
                  subtitle:
                      'Weigh your phone with its cover on a known-accurate scale',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        color: AppTheme.surfaceGrey,
                        borderRadius: BorderRadius.circular(AppTheme.radiusL),
                        child: InkWell(
                          onTap: _openWeightKeypad,
                          borderRadius: BorderRadius.circular(AppTheme.radiusL),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTheme.spacingL,
                              vertical: AppTheme.spacingL,
                            ),
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusL),
                              border: Border.all(
                                color: hasWeight
                                    ? AppTheme.primaryGreen.withValues(alpha: 0.5)
                                    : AppTheme.borderColor,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      hasWeight
                                          ? '${_weightController.text} g'
                                          : 'Tap to enter',
                                      style: AppTheme.monospaceLarge.copyWith(
                                        fontSize: hasWeight ? 38 : 24,
                                        color: hasWeight
                                            ? AppTheme.textPrimary
                                            : AppTheme.textSecondary,
                                      ),
                                      maxLines: 1,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppTheme.spacingM),
                                Container(
                                  padding:
                                      const EdgeInsets.all(AppTheme.spacingS),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryGreen
                                        .withValues(alpha: 0.12),
                                    borderRadius:
                                        BorderRadius.circular(AppTheme.radiusM),
                                  ),
                                  child: const Icon(
                                    Icons.dialpad_rounded,
                                    color: AppTheme.primaryGreen,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spacingS),
                      Text(
                        'Typical phone + cover: 170 – 250 g',
                        style: AppTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // Device Label Card
                _buildSectionCard(
                  title: 'Device Label (Optional)',
                  subtitle: 'e.g., "Pixel + Silicone Case"',
                  child: TextFormField(
                    controller: _labelController,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: 'My Phone + Case',
                      prefixIcon: const Icon(
                        Icons.smartphone_rounded,
                        color: AppTheme.textSecondary,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide:
                            const BorderSide(color: AppTheme.borderColor),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide:
                            const BorderSide(color: AppTheme.borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusM),
                        borderSide: const BorderSide(
                          color: AppTheme.primaryGreen,
                          width: 2,
                        ),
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

                const SizedBox(height: AppTheme.spacingM),

                // Segmented Language Selector
                _buildSectionCard(
                  title: 'Language',
                  subtitle: 'Choose display & voice language',
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceGrey,
                      borderRadius: BorderRadius.circular(AppTheme.radiusM),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Row(
                      children: _languageOptions.map((option) {
                        final isSelected = _selectedLanguage == option.code;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _selectedLanguage = option.code),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppTheme.primaryGreen
                                    : Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(AppTheme.radiusS),
                              ),
                              child: Text(
                                option.label,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.labelLarge.copyWith(
                                  color: isSelected
                                      ? Colors.white
                                      : AppTheme.textPrimary,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingM),

                // Subtle Reminder Card
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppTheme.warningAmber.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppTheme.radiusL),
                    border: Border.all(
                      color: AppTheme.warningAmber.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: AppTheme.warningAmberDark,
                        size: 22,
                      ),
                      const SizedBox(width: AppTheme.spacingM),
                      Expanded(
                        child: Text(
                          'Re-calibrate if you change your phone cover or attach any accessory.',
                          style: AppTheme.bodyMedium.copyWith(
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppTheme.spacingXL),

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
                      elevation: 0,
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
                            style: AppTheme.titleMedium.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),

                const SizedBox(height: AppTheme.spacingL),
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
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingL),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(AppTheme.radiusL),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.titleMedium),
          const SizedBox(height: 2),
          Text(subtitle, style: AppTheme.bodySmall),
          const SizedBox(height: AppTheme.spacingM),
          child,
        ],
      ),
    );
  }
}
