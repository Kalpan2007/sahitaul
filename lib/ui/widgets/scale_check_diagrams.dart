// lib/ui/widgets/scale_check_diagrams.dart
// Visual diagrams for the 3-step scale check wizard

import 'package:flutter/material.dart';
import '../../utils/app_theme.dart';

class ScaleCheckDiagrams {
  // Step 1: Phone alone (A)
  static Widget phoneAloneDiagram() {
    return _DiagramCard(
      title: 'Step 1: Phone Only',
      subtitle: 'Place your phone on the scale\n(screen facing up)',
      child: _PhoneOnScale(
        showPhone: true,
        showGoods: false,
        label: 'A = Reading',
      ),
    );
  }

  // Step 2: Goods alone (G)
  static Widget goodsAloneDiagram() {
    return _DiagramCard(
      title: 'Step 2: Goods Only',
      subtitle: 'Place the goods on the scale\n(remove phone)',
      child: _PhoneOnScale(
        showPhone: false,
        showGoods: true,
        label: 'G = Reading',
      ),
    );
  }

  // Step 3: Both together (T)
  static Widget bothTogetherDiagram() {
    return _DiagramCard(
      title: 'Step 3: Phone + Goods',
      subtitle: 'Place both on the scale together\n(phone on top of goods)',
      child: _PhoneOnScale(
        showPhone: true,
        showGoods: true,
        label: 'T = Reading',
      ),
    );
  }

  // Pre-check step
  static Widget preCheckDiagram() {
    return _DiagramCard(
      title: 'Get Ready',
      subtitle: 'Clean the scale pan or use a bag\nMake sure scale shows 0',
      child: Column(
        children: [
          Container(
            height: 120,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.surfaceGrey,
              borderRadius: BorderRadius.circular(AppTheme.radiusL),
              border: Border.all(color: AppTheme.borderColor, width: 2),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Scale platform
                Container(
                  width: 180,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.grey[400],
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                // Zero display
                Positioned(
                  bottom: 50,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spacingL,
                      vertical: AppTheme.spacingS,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(AppTheme.radiusM),
                    ),
                    child: Text(
                      '0.0 g',
                      style: AppTheme.monospaceMedium.copyWith(
                        color: Colors.limeAccent,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.spacingL),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PreCheckItem(
                icon: Icons.cleaning_services_rounded,
                label: 'Clean pan\nor use bag',
              ),
              const SizedBox(width: AppTheme.spacingXL),
              _PreCheckItem(
                icon: Icons.remove_red_eye_rounded,
                label: 'Verify\nzero reading',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiagramCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _DiagramCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          style: AppTheme.headlineMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppTheme.spacingS),
        Text(
          subtitle,
          style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppTheme.spacingL),
        child,
      ],
    );
  }
}

class _PhoneOnScale extends StatelessWidget {
  final bool showPhone;
  final bool showGoods;
  final String label;

  const _PhoneOnScale({
    required this.showPhone,
    required this.showGoods,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Scale base
          Positioned(
            bottom: 0,
            child: Container(
              width: 200,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
            ),
          ),
          // Scale platform
          Positioned(
            bottom: 24,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 180,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.grey[500],
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
            ),
          ),
          // Goods
          if (showGoods)
            Positioned(
              bottom: 48,
              child: Container(
                width: 120,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.amber[300],
                  borderRadius: BorderRadius.circular(AppTheme.radiusM),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                  border: Border.all(color: Colors.amber[700]!, width: 1),
                ),
                child: Center(
                  child: Text(
                    'Goods',
                    style: AppTheme.labelLarge.copyWith(
                      color: Colors.amber[900],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          // Phone
          if (showPhone)
            Positioned(
              bottom: showGoods ? 106 : 48,
              child: Container(
                width: 80,
                height: 140,
                decoration: BoxDecoration(
                  color: Colors.blueGrey[800],
                  borderRadius: BorderRadius.circular(AppTheme.radiusL),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Camera cutout
                    Container(
                      width: 24,
                      height: 24,
                      margin: const EdgeInsets.only(top: 12),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.blueGrey[600]!, width: 2),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Screen indicator
                    Container(
                      width: 56,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.blueGrey[700],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          'P = ${showGoods ? 'Phone' : 'Phone'}',
                          style: AppTheme.labelSmall.copyWith(
                            color: Colors.white70,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Reading label
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spacingM,
                vertical: AppTheme.spacingS,
              ),
              decoration: BoxDecoration(
                color: AppTheme.primaryGreen,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
              ),
              child: Text(
                label,
                style: AppTheme.labelMedium.copyWith(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreCheckItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PreCheckItem({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(AppTheme.spacingM),
          decoration: BoxDecoration(
            color: AppTheme.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppTheme.radiusL),
          ),
          child: Icon(
            icon,
            size: 32,
            color: AppTheme.primaryGreen,
          ),
        ),
        const SizedBox(height: AppTheme.spacingS),
        Text(
          label,
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textSecondary,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}