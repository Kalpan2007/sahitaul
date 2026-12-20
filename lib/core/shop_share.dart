// Pure Dart helpers for SahiTaul Verified badges, shareable shop cards,
// and Neighbourhood Trust Summary. No Flutter imports (PRD §3.1).

import 'trust_map_rules.dart';

/// True when a shop has earned community PASSING status.
bool isSahiTaulVerified(ShopStats stats) =>
    trustLabel(stats) == TrustLabel.passing;

/// Builds a shareable WhatsApp/community trust card for a shop.
String buildShopShareText({
  required String shopName,
  String? area,
  required ShopStats stats,
  String? latestCheckLabel,
}) {
  final label = trustLabel(stats);
  final cleanArea = area?.trim();
  final header = (cleanArea != null && cleanArea.isNotEmpty)
      ? '$shopName ($cleanArea)'
      : shopName;
  final statusLine = label == TrustLabel.passing
      ? 'SahiTaul Verified · ${label.text}'
      : label.text;
  final lines = <String>[
    header,
    statusLine,
    passedText(stats),
    if (latestCheckLabel != null && latestCheckLabel.trim().isNotEmpty)
      'Latest check: ${latestCheckLabel.trim()}',
    'Based on customer checks with SahiTaul. Not an official inspection.',
  ];
  return lines.join('\n');
}

class NeighbourhoodSummary {
  const NeighbourhoodSummary({
    required this.totalShops,
    required this.passingShops,
    required this.totalChecks,
  });

  final int totalShops;
  final int passingShops;
  final int totalChecks;

  String get headline {
    if (totalShops == 0) return 'No shops on the map in this area yet.';
    final checkWord = totalChecks == 1 ? 'check' : 'checks';
    return '$passingShops of $totalShops shops passing · $totalChecks customer $checkWord';
  }
}

/// Summarizes community trust across all shops shown on the map.
NeighbourhoodSummary summarizeNeighbourhood(List<ShopStats> statsList) {
  var passing = 0;
  var checks = 0;
  for (final s in statsList) {
    if (isSahiTaulVerified(s)) passing++;
    checks += s.total;
  }
  return NeighbourhoodSummary(
    totalShops: statsList.length,
    passingShops: passing,
    totalChecks: checks,
  );
}
