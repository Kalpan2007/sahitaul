import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app_state.dart';
import '../../core/price_board.dart';
import '../../core/trust_map_rules.dart';
import '../../map/location_source.dart';
import '../../map/map_models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../screens/check_scale_screen.dart';
import 'add_shop_screen.dart';
import 'map_widgets.dart';

/// OpenStreetMap tile policy (PRD §9.10): normal HTTPS address, a
/// User-Agent naming the app, the built-in cache kept on, no bulk download.
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const appUserAgent = 'SahiTaul/1.0.0';

TileProvider osmTileProvider() =>
    NetworkTileProvider(headers: {'User-Agent': appUserAgent});

TileLayer appTileLayer(BuildContext context) {
  final factory = AppScope.read(context).services.trustMap?.tileProviderFactory;
  return TileLayer(
    urlTemplate: osmTileUrl,
    userAgentPackageName: 'in.sahitaul.app',
    tileProvider: factory != null ? factory() : osmTileProvider(),
  );
}

/// Always visible, never collapsed (PRD §9.10).
Widget osmAttribution() => SimpleAttributionLayer.singleLink(
  key: const Key('osm_attribution'),
  text: '© OpenStreetMap contributors',
);

/// Map of shops with their labels (PRD §9.9).
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  bool _loading = true;
  bool _offline = false;
  String? _error;
  String? _locationMessage;
  List<ShopOnMap> _shops = const [];
  List<PriceBoardEntry> _prices = const [];
  GpsFix? _fix;
  bool _showList = false;
  bool _showBhaav = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = AppScope.read(context);
    final sync = state.mapSync!;
    setState(() {
      _loading = true;
      _offline = false;
      _error = null;
    });
    try {
      // First open: anonymous sign-in (PRD §9.7).
      await sync.repo.ensureSignedIn();
      final shops = await sync.loadShops();
      if (!mounted) return;
      _shops = shops;
    } on MapOffline {
      _offline = true;
    } on MapServerError catch (e) {
      _error = e.message;
    }
    if (!_offline && _error == null) {
      try {
        _fix = await state.services.trustMap!.location.current();
        _locationMessage = null;
      } on LocationUnavailable catch (e) {
        _locationMessage = e.message;
      }
      final refLat =
          _fix?.lat ?? (_shops.isNotEmpty ? _shops.first.shop.lat : null);
      final refLng =
          _fix?.lng ?? (_shops.isNotEmpty ? _shops.first.shop.lng : null);
      if (refLat != null && refLng != null) {
        try {
          _prices = await sync.repo.loadAreaPrices(lat: refLat, lng: refLng);
        } on MapOffline {
          // Non-fatal: map still works.
        } on MapServerError {
          // Non-fatal: map still works.
        }
      }
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  List<(ShopOnMap, double?)> get _sorted {
    final fix = _fix;
    final list = [
      for (final s in _shops)
        (
          s,
          fix == null
              ? null
              : distanceM(fix.lat, fix.lng, s.shop.lat, s.shop.lng),
        ),
    ];
    if (fix != null) list.sort((a, b) => a.$2!.compareTo(b.$2!));
    return list;
  }

  void _openShop(ShopOnMap shop) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cream,
      builder: (sheet) => SafeArea(
        child: ShopCard(
          shop: shop,
          onCheckScale: () {
            Navigator.of(sheet).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CheckScaleScreen(mapShop: shop.shop),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _addShop() async {
    final shopId = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const AddShopScreen()));
    if (shopId == null || !mounted) return;
    await _load();
    final match = _shops.where((s) => s.shop.id == shopId);
    if (match.isNotEmpty && mounted) _openShop(match.first);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: BiText(MapS.trustMap),
        actions: [
          if (!_offline && !_loading) ...[
            TextButton.icon(
              key: const Key('map_bhaav_toggle'),
              onPressed: () => setState(() {
                _showBhaav = !_showBhaav;
                if (_showBhaav) _showList = false;
              }),
              icon: Icon(
                _showBhaav ? Icons.map_rounded : Icons.local_offer_rounded,
              ),
              label: Text(_showBhaav ? MapS.map.of(context) : 'Bhaav'),
            ),
            TextButton.icon(
              key: const Key('map_list_toggle'),
              onPressed: () => setState(() {
                _showList = !_showList;
                if (_showList) _showBhaav = false;
              }),
              icon: Icon(_showList ? Icons.map_rounded : Icons.list_rounded),
              label: Text((_showList ? MapS.map : MapS.list).of(context)),
            ),
          ],
        ],
      ),
      floatingActionButton: _offline || _loading
          ? null
          : FloatingActionButton.extended(
              key: const Key('map_add_shop'),
              onPressed: _addShop,
              icon: const Icon(Icons.add_business_rounded),
              label: Text(MapS.addShop.of(context)),
            ),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_offline || _error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 56,
                color: AppColors.inkMuted,
              ),
              const SizedBox(height: 12),
              if (_offline)
                BiText(
                  MapS.needsInternet,
                  key: const Key('map_offline'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                )
              else
                Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('map_retry'),
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(MapS.tryAgain.of(context)),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (_locationMessage != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: NoticeLine(text: _locationMessage!),
          ),
        Expanded(
          child: _showBhaav
              ? _bhaav(context)
              : (_showList ? _list(context) : _map(context)),
        ),
      ],
    );
  }

  Widget _map(BuildContext context) {
    final center = _fix != null
        ? LatLng(_fix!.lat, _fix!.lng)
        : _shops.isNotEmpty
        ? LatLng(_shops.first.shop.lat, _shops.first.shop.lng)
        : const LatLng(22.0, 78.0); // India
    return FlutterMap(
      options: MapOptions(
        initialCenter: center,
        initialZoom: _fix != null || _shops.isNotEmpty ? 16 : 4,
      ),
      children: [
        appTileLayer(context),
        MarkerLayer(
          markers: [
            // Under the shops, so a shop at the same spot can still be tapped.
            if (_fix != null)
              Marker(
                point: LatLng(_fix!.lat, _fix!.lng),
                width: 22,
                height: 22,
                child: Container(
                  key: const Key('my_position'),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            for (final s in _shops)
              Marker(
                point: LatLng(s.shop.lat, s.shop.lng),
                width: 210,
                height: 70,
                child: _ShopMarker(shop: s, onTap: () => _openShop(s)),
              ),
          ],
        ),
        osmAttribution(),
      ],
    );
  }

  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    final rows = _sorted;
    if (rows.isEmpty) {
      return Center(child: BiText(S.nothingYet, color: AppColors.inkMuted));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        for (final (s, dist) in rows)
          Card(
            child: ListTile(
              key: Key('shop_row_${s.shop.id}'),
              onTap: () => _openShop(s),
              leading: Icon(
                trustIcon(s.label),
                color: trustColor(s.label),
                size: 32,
              ),
              title: Row(
                children: [
                  Flexible(
                    child: Text(
                      s.shop.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (s.shop.isTest) ...[
                    const SizedBox(width: 6),
                    const TestTag(),
                  ],
                ],
              ),
              subtitle: Text(
                '${s.label.text} · ${passedText(s.stats)}',
                style: theme.textTheme.bodyMedium,
              ),
              trailing: dist == null ? null : Text(_formatDistance(dist)),
            ),
          ),
      ],
    );
  }

  Future<void> _addPriceReport() async {
    final fix = _fix;
    if (fix == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location needed to share a local rate.')),
      );
      return;
    }
    final result = await showDialog<(String, double)>(
      context: context,
      builder: (_) => const _AddPriceDialog(),
    );
    if (result == null || !mounted) return;
    final (item, rate) = result;
    final state = AppScope.read(context);
    try {
      await state.mapSync!.repo.submitPriceReport(
        item: item,
        ratePerKg: rate,
        lat: fix.lat,
        lng: fix.lng,
        isTest: true,
      );
      final updated = await state.mapSync!.repo.loadAreaPrices(
        lat: fix.lat,
        lng: fix.lng,
      );
      if (!mounted) return;
      setState(() => _prices = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rate shared to Aaj Ka Bhaav.')),
      );
    } on MapOffline {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(MapS.needsInternet.en)));
    } on MapServerError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _bhaav(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      key: const Key('bhaav_list'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      children: [
        Card(
          color: AppColors.cream,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aaj Ka Bhaav', style: theme.textTheme.titleMedium),
                      Text(
                        'Community rates within 5 km (last 3 days)',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  key: const Key('add_bhaav_rate'),
                  onPressed: _addPriceReport,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add rate'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_prices.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'No local rates shared yet. Save a bill with an item name or tap Add rate.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final p in _prices)
            Card(
              child: ListTile(
                key: Key('bhaav_${p.itemKey}'),
                leading: const Icon(
                  Icons.local_offer_rounded,
                  color: AppColors.deepGreen,
                ),
                title: Text(p.displayName, style: theme.textTheme.titleMedium),
                subtitle: Text(
                  formatPriceRange(p.minRate, p.maxRate, p.medianRate),
                ),
                trailing: Text(
                  '${p.reportCount} ${p.reportCount == 1 ? 'report' : 'reports'}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ),
      ],
    );
  }
}

class _AddPriceDialog extends StatefulWidget {
  const _AddPriceDialog();

  @override
  State<_AddPriceDialog> createState() => _AddPriceDialogState();
}

class _AddPriceDialogState extends State<_AddPriceDialog> {
  final _item = TextEditingController();
  final _rate = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _item.dispose();
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('add_bhaav_dialog'),
      title: const Text('Share Aaj Ka Bhaav'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('bhaav_item_field'),
            controller: _item,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Item',
              hintText: 'Tomato',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('bhaav_rate_field'),
            controller: _rate,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Rate (₹ per kg)',
              hintText: '40',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('bhaav_submit'),
          onPressed: () {
            final rate = double.tryParse(_rate.text.trim()) ?? 0;
            final err = validatePriceReport(_item.text, rate);
            if (err != null) {
              setState(() => _error = err);
              return;
            }
            Navigator.of(context).pop((_item.text.trim(), rate));
          },
          child: const Text('Share'),
        ),
      ],
    );
  }
}

String _formatDistance(double m) =>
    m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

class _ShopMarker extends StatelessWidget {
  const _ShopMarker({required this.shop, required this.onTap});
  final ShopOnMap shop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = shop.label;
    return GestureDetector(
      key: Key('marker_${shop.shop.id}'),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(trustIcon(label), color: trustColor(label), size: 30),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: trustColor(label), width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (shop.shop.isTest) ...[
                  const SizedBox(width: 4),
                  const TestTag(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
