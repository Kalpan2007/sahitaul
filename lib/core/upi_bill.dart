// Pure Dart helpers for UPI payment URIs and Digital Parchi receipts.
// No Flutter imports (PRD §3.1).

import 'bill.dart';

/// Maximum single UPI transaction cap in India (₹1,00,000).
const maxUpiAmountRupees = 100000.0;

final _vpaPattern = RegExp(r'^[a-zA-Z0-9._-]+@[a-zA-Z0-9.-]+$');

/// Returns true when [raw] is a syntactically valid UPI VPA (`name@bank`).
bool isValidUpiId(String raw) {
  final vpa = raw.trim();
  if (vpa.isEmpty || vpa.length > 100) return false;
  return _vpaPattern.hasMatch(vpa);
}

class UpiPayee {
  const UpiPayee({required this.pa, this.pn});
  final String pa;
  final String? pn;
}

/// Extracts a UPI payee from either a bare VPA (`ramesh@okaxis`) or a scanned
/// `upi://pay?pa=...&pn=...` QR string. Returns null if invalid.
UpiPayee? extractUpiPayee(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  if (text.toLowerCase().startsWith('upi://')) {
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.toLowerCase() != 'pay') return null;
    final pa = uri.queryParameters['pa']?.trim() ?? '';
    if (!isValidUpiId(pa)) return null;
    final pn = uri.queryParameters['pn']?.trim();
    return UpiPayee(pa: pa, pn: (pn == null || pn.isEmpty) ? null : pn);
  }
  if (!isValidUpiId(text)) return null;
  return UpiPayee(pa: text);
}

/// Builds a `upi://pay` URI for [amountRupees] in INR, or null if [pa] is
/// invalid or [amountRupees] is out of `(0, 100000]`.
Uri? buildUpiPayUri({
  required String pa,
  required String pn,
  required double amountRupees,
  String? tn,
}) {
  final cleanPa = pa.trim();
  if (!isValidUpiId(cleanPa)) return null;
  if (amountRupees <= 0 || amountRupees > maxUpiAmountRupees) return null;

  final cleanPn = pn.trim().isEmpty ? 'Shop' : pn.trim();
  final cleanTn = tn?.trim();

  return Uri(
    scheme: 'upi',
    host: 'pay',
    queryParameters: {
      'pa': cleanPa,
      'pn': cleanPn,
      'am': amountRupees.toStringAsFixed(2),
      'cu': 'INR',
      if (cleanTn != null && cleanTn.isNotEmpty) 'tn': cleanTn,
    },
  );
}

/// Formats a shareable Digital Parchi (receipt) for WhatsApp/SMS/clipboard.
String buildDigitalParchi({
  String? item,
  required double weightGrams,
  required double ratePerKg,
  required double totalRupees,
  String? shopName,
}) {
  final lines = <String>['SahiTaul Digital Parchi'];
  final cleanShop = shopName?.trim();
  if (cleanShop != null && cleanShop.isNotEmpty) {
    lines.add('Shop: $cleanShop');
  }
  final cleanItem = item?.trim();
  if (cleanItem != null && cleanItem.isNotEmpty) {
    lines.add('Item: $cleanItem');
  }
  lines.add(
    '${formatKg(weightGrams)} × ${formatRatePerKg(ratePerKg)} = ${formatRupees(totalRupees)}',
  );
  lines.add('Checked with SahiTaul');
  return lines.join('\n');
}
