import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app_state.dart';
import '../../core/trust_map_rules.dart';
import '../../map/location_source.dart';
import '../../map/map_models.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'map_screen.dart' show appTileLayer, osmAttribution;
import 'map_widgets.dart';

/// Add a shop while standing at it (PRD §9.8). Pops with the shop id.
class AddShopScreen extends StatefulWidget {
  const AddShopScreen({super.key});

  @override
  State<AddShopScreen> createState() => _AddShopScreenState();
}

class _AddShopScreenState extends State<AddShopScreen> {
  final _name = TextEditingController();
  final _area = TextEditingController();
  bool _isTest = true;
  GpsFix? _fix;
  LatLng? _pin;
  String? _message;
  bool _busy = false;
  bool _locating = true;

  @override
  void initState() {
    super.initState();
    _locate();
  }

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final fix = await AppScope.read(
        context,
      ).services.trustMap!.location.current();
      if (!mounted) return;
      setState(() {
        _fix = fix;
        _pin = LatLng(fix.lat, fix.lng);
        _message = fix.accuracyM > maxAccuracyM
            ? MapCheckReason.gpsNotAccurate.message
            : null;
      });
    } on LocationUnavailable catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  double get _pinDistance => _fix == null || _pin == null
      ? 0
      : distanceM(_fix!.lat, _fix!.lng, _pin!.latitude, _pin!.longitude);

  Future<void> _save({bool force = false}) async {
    final fix = _fix;
    if (fix == null || _pin == null) return;
    final nameError = validateShopName(_name.text);
    if (nameError != null) return setState(() => _message = nameError);
    if (fix.accuracyM > maxAccuracyM) {
      return setState(() => _message = MapCheckReason.gpsNotAccurate.message);
    }
    if (_pinDistance > maxPinDragM) {
      return setState(() => _message = MapS.pinTooFar);
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final repo = AppScope.read(context).services.trustMap!.repo;
    try {
      final r = await repo.addShop(
        name: _name.text.trim(),
        area: _area.text.trim().isEmpty ? null : _area.text.trim(),
        lat: _pin!.latitude,
        lng: _pin!.longitude,
        user: fix,
        isTest: _isTest,
        force: force,
      );
      if (!mounted) return;
      if (r.created) return Navigator.of(context).pop(r.shopId);
      if (r.isPossibleDuplicate) return _askDuplicate(r.duplicates);
      setState(() => _message = _reasonText(r.reason));
    } on MapOffline {
      if (mounted) setState(() => _message = MapS.needsInternet.en);
    } on MapServerError catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _reasonText(String? reason) => switch (reason) {
    'NAME_LENGTH' => validateShopName('') ?? '',
    'GPS_NOT_ACCURATE' => MapCheckReason.gpsNotAccurate.message,
    'PIN_TOO_FAR' => MapS.pinTooFar,
    _ => 'The shop could not be added. Try again.',
  };

  Future<void> _askDuplicate(List<NearbyShop> shops) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const Key('duplicate_dialog'),
        title: BiText(MapS.isItOneOfThese),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in shops)
              ListTile(
                key: Key('duplicate_${s.id}'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.storefront_rounded),
                title: Text(s.name),
                subtitle: Text(
                  [
                    if (s.area != null) s.area!,
                    '${s.distanceM.round()} m away',
                  ].join(' · '),
                ),
                onTap: () => Navigator.of(dialog).pop(s.id),
              ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('duplicate_add_new'),
            onPressed: () => Navigator.of(dialog).pop(''),
            child: Text(MapS.addNewShop.of(context)),
          ),
        ],
      ),
    );
    if (!mounted || picked == null) return;
    if (picked.isEmpty) return _save(force: true);
    Navigator.of(context).pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: BiText(MapS.addShop)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BiText(MapS.pinHelp, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpace.radiusSmall),
                child: _pinMap(),
              ),
            ),
            if (_fix != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'GPS accuracy ${_fix!.accuracyM.round()} m · '
                  'pin ${_pinDistance.round()} m from you',
                  key: const Key('pin_info'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('shop_name'),
              controller: _name,
              maxLength: maxShopName,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: MapS.shopName.of(context)),
            ),
            TextField(
              key: const Key('shop_area'),
              controller: _area,
              decoration: InputDecoration(labelText: MapS.area.of(context)),
            ),
            SwitchListTile(
              key: const Key('shop_is_test'),
              contentPadding: EdgeInsets.zero,
              value: _isTest,
              onChanged: (v) => setState(() => _isTest = v),
              title: BiText(MapS.testShop),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAction(
        // Next to the button, so it is always on screen.
        above: _message == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: NoticeLine(
                  key: const Key('add_shop_message'),
                  text: _message!,
                ),
              ),
        child: MainButton(
          key: const Key('add_shop_save'),
          label: MapS.addShop,
          icon: Icons.add_business_rounded,
          onPressed: _busy || _fix == null ? null : _save,
        ),
      ),
    );
  }

  Widget _pinMap() {
    if (_locating) return const Center(child: CircularProgressIndicator());
    if (_fix == null) {
      return Center(
        child: OutlinedButton.icon(
          onPressed: _locate,
          icon: const Icon(Icons.my_location_rounded),
          label: Text(MapS.tryAgain.of(context)),
        ),
      );
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(_fix!.lat, _fix!.lng),
            initialZoom: 18,
            onPositionChanged: (camera, _) =>
                setState(() => _pin = camera.center),
          ),
          children: [appTileLayer(context), osmAttribution()],
        ),
        // The pin is the map's centre: move the map to move it.
        const IgnorePointer(
          child: Padding(
            padding: EdgeInsets.only(bottom: 36),
            child: Icon(
              Icons.location_on_rounded,
              size: 40,
              color: AppColors.tomato,
            ),
          ),
        ),
      ],
    );
  }
}
