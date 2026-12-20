import 'package:flutter/material.dart';

import '../../core/shop_share.dart';
import '../../core/trust_map_rules.dart';
import '../../map/map_models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Trust Map labels. Facts only: never "fraud", "cheat" or "dishonest"
/// (PRD §9.1).
class MapS {
  MapS._();
  static const trustMap = Tr('Trust Map', 'भरोसे का नक्शा');
  static const trustMapHelp = Tr(
    'Shops checked by customers',
    'ग्राहकों ने जाँची दुकानें',
  );
  static const addShop = Tr('Add shop', 'दुकान जोड़ें');
  static const list = Tr('List', 'सूची');
  static const map = Tr('Map', 'नक्शा');
  static const checkThisShop = Tr(
    "Check this shop's scale",
    'इस दुकान का तराज़ू जाँचें',
  );
  static const notOfficial = Tr(
    'Based on customer checks with SahiTaul. Not an official inspection.',
    'SahiTaul से ग्राहकों की जाँच पर आधारित। यह सरकारी जाँच नहीं है।',
  );
  static const needsInternet = Tr(
    'Map needs internet. Your checks still work.',
    'नक्शे के लिए इंटरनेट चाहिए। आपकी जाँच फिर भी काम करती है।',
  );
  static const willBeAdded = Tr(
    "Will be added when you're online.",
    'इंटरनेट आने पर जुड़ जाएगा।',
  );
  static const consent = Tr(
    "Your check's readings and the shop will be shared on the map. "
        'Your name and location are never shared.',
    'आपकी जाँच की रीडिंग और दुकान नक्शे पर दिखेगी। '
        'आपका नाम और जगह कभी नहीं दिखेगी।',
  );
  static const share = Tr('Share', 'शेयर करें');
  static const notNow = Tr('Not now', 'अभी नहीं');
  static const addToMap = Tr('Add to Trust Map', 'नक्शे में जोड़ें');
  static const added = Tr('Added to the Trust Map.', 'नक्शे में जुड़ गया।');
  static const addCheck = Tr('Add check', 'जाँच जोड़ें');
  static const myMapChecks = Tr('My map checks', 'मेरी नक्शा जाँच');
  static const waiting = Tr('Waiting for internet', 'इंटरनेट का इंतज़ार');
  static const tryAgain = Tr('Try again', 'फिर कोशिश करें');
  static const isItOneOfThese = Tr(
    'Is it one of these?',
    'क्या यह इनमें से एक है?',
  );
  static const addNewShop = Tr('No, add a new shop', 'नहीं, नई दुकान जोड़ें');
  static const shopName = Tr('Shop name', 'दुकान का नाम');
  static const area = Tr('Area or market (optional)', 'इलाका या बाज़ार');
  static const testShop = Tr(
    'Test shop (shows a "Test" tag)',
    'टेस्ट दुकान ("Test" टैग)',
  );
  static const pinHelp = Tr(
    'Stand at the shop. Move the map to put the pin on it.',
    'दुकान पर खड़े होकर नक्शा खिसकाकर पिन लगाएँ।',
  );
  static const pinTooFar = 'Keep the pin within 30 m of where you stand.';
  static const noShopNear =
      'No shop on the map near you. Open the Trust Map to add it.';
  static const notSent = 'The map could not add this check.';
}

IconData trustIcon(TrustLabel l) => switch (l) {
  TrustLabel.passing => Icons.check_circle_rounded,
  TrustLabel.mixed => Icons.remove_circle_rounded,
  TrustLabel.differences => Icons.error_rounded,
  TrustLabel.notEnough => Icons.circle,
};

Color trustColor(TrustLabel l) => switch (l) {
  TrustLabel.passing => AppColors.verdictGreen,
  TrustLabel.mixed => const Color(0xFF6B7280),
  TrustLabel.differences => AppColors.verdictYellow,
  TrustLabel.notEnough => const Color(0xFFB8BEC6),
};

/// Icon + words + colour, never colour alone (PRD §9.2).
class TrustLabelBadge extends StatelessWidget {
  const TrustLabelBadge({super.key, required this.label, this.big = false});
  final TrustLabel label;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final color = trustColor(label);
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(trustIcon(label), color: color, size: big ? 30 : 20),
        const SizedBox(width: 8),
        Flexible(
          child: BiText(
            Tr(label.text, label.hindi),
            style:
                (big ? theme.textTheme.titleMedium : theme.textTheme.bodyMedium)
                    ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class TestTag extends StatelessWidget {
  const TestTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('test_tag'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xFFE0E7FF),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Text(
        'Test',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF3730A3),
        ),
      ),
    );
  }
}

/// Shop card (PRD §9.9).
class ShopCard extends StatelessWidget {
  const ShopCard({
    super.key,
    required this.shop,
    required this.onCheckScale,
    this.onShare,
    this.onClaim,
  });
  final ShopOnMap shop;
  final VoidCallback onCheckScale;
  final VoidCallback? onShare;
  final VoidCallback? onClaim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = shop.shop;
    final verified = isSahiTaulVerified(shop.stats);
    return Padding(
      key: const Key('shop_card'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(s.name, style: theme.textTheme.headlineSmall),
              ),
              if (verified) ...[
                const SizedBox(width: 8),
                Container(
                  key: const Key('verified_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.deepGreen,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'SahiTaul Verified',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (s.isTest) ...[const SizedBox(width: 8), const TestTag()],
            ],
          ),
          if (s.area != null && s.area!.isNotEmpty)
            Text(
              s.area!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.inkMuted,
              ),
            ),
          if (s.isClaimed) ...[
            const SizedBox(height: 4),
            Text(
              s.upiId != null && s.upiId!.isNotEmpty
                  ? 'Claimed by shop · UPI: ${s.upiId}'
                  : 'Claimed by shop',
              key: const Key('shop_claimed_tag'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.deepGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TrustLabelBadge(label: shop.label, big: true),
          const SizedBox(height: 6),
          Text(
            passedText(shop.stats),
            key: const Key('shop_passed'),
            style: theme.textTheme.titleMedium,
          ),
          Text(
            shop.latestCheckAt == null
                ? 'No checks yet'
                : 'Latest check: ${formatMapDate(shop.latestCheckAt!)}',
            key: const Key('shop_latest'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          MainButton(
            key: const Key('shop_check_scale'),
            label: MapS.checkThisShop,
            icon: Icons.balance_rounded,
            onPressed: onCheckScale,
          ),
          if (onShare != null || (verified && !s.isClaimed && onClaim != null))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  if (onShare != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('share_shop_button'),
                        onPressed: onShare,
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text('Share shop'),
                      ),
                    ),
                  if (onShare != null &&
                      verified &&
                      !s.isClaimed &&
                      onClaim != null)
                    const SizedBox(width: 8),
                  if (verified && !s.isClaimed && onClaim != null)
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('claim_shop_button'),
                        onPressed: onClaim,
                        icon: const Icon(Icons.storefront_rounded, size: 18),
                        label: const Text('Claim shop'),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          BiText(
            MapS.notOfficial,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
