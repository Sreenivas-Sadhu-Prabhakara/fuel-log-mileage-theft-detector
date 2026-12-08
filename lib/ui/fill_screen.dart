import 'dart:io';

import 'package:flutter/material.dart';

import '../data/photos.dart';
import '../domain/export.dart';
import '../domain/fleet.dart';
import '../domain/units.dart';
import 'app_scope.dart';

/// Log a new fill, or open an existing one to check its photo, correct it or
/// delete it.
class FillScreen extends StatefulWidget {
  const FillScreen({required this.vehicleId, this.existing, super.key});
  final String vehicleId;
  final Fill? existing;

  @override
  State<FillScreen> createState() => _FillScreenState();
}

class _FillScreenState extends State<FillScreen> {
  final _odo = TextEditingController();
  final _litres = TextEditingController();
  final _amount = TextEditingController();
  final _driver = TextEditingController();
  final _station = TextEditingController();
  final _note = TextEditingController();
  late DateTime _at;
  bool _full = true;
  String? _photo;

  /// A photo taken on this screen and not yet saved into the log; deleted if
  /// the person leaves without saving.
  String? _unsavedPhoto;
  late final PhotoSource _photos;
  bool _tried = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = FleetScope.read(context);
    _photos = FleetScope.photosOf(context);
    final f = widget.existing;
    if (f == null) {
      final now = store.now();
      _at = DateTime(now.year, now.month, now.day, now.hour, now.minute);
      _driver.text = store.lastDriver(widget.vehicleId);
    } else {
      _at = f.at;
      _odo.text = '${f.odometerKm}';
      _litres.text = formatLitres(f.litresMl);
      _amount.text = minorToInput(f.amountMinor);
      _full = f.full;
      _driver.text = f.driver;
      _station.text = f.station;
      _note.text = f.note;
      _photo = f.photoPath;
    }
    for (final c in [_odo, _litres, _amount]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    final orphan = _unsavedPhoto;
    if (orphan != null) _photos.discard(orphan);
    for (final c in [_odo, _litres, _amount, _driver, _station, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  FillInput get _input => FillInput(
    at: _at,
    odometer: _odo.text,
    litres: _litres.text,
    amount: _amount.text,
    full: _full,
  );

  Future<void> _pickDate() async {
    final store = FleetScope.read(context);
    final now = store.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (!mounted) return;
    setState(() {
      _at = DateTime(
        d.year,
        d.month,
        d.day,
        t?.hour ?? _at.hour,
        t?.minute ?? _at.minute,
      );
    });
  }

  Future<void> _takePhoto({required bool fromGallery}) async {
    final photos = _photos;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final path = await photos.capture(fromGallery: fromGallery);
      if (path == null || !mounted) return;
      final previousUnsaved = _unsavedPhoto;
      if (previousUnsaved != null) await photos.discard(previousUnsaved);
      setState(() {
        _photo = path;
        _unsavedPhoto = path;
      });
    } on PhotoUnavailable catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    final store = FleetScope.read(context);
    final photos = _photos;
    final vehicle = store.book.vehicleById(widget.vehicleId);
    if (vehicle == null) return;
    final check = checkFillInput(
      _input,
      vehicle: vehicle,
      neighbours: _neighbours(),
      now: store.now(),
    );
    if (!check.ok) return;
    setState(() => _busy = true);
    final saved = await store.saveFill(
      vehicleId: widget.vehicleId,
      input: _input,
      driver: _driver.text,
      station: _station.text,
      photoPath: _photo,
      note: _note.text,
      replacingId: widget.existing?.id,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved == null) return;
    final old = widget.existing?.photoPath;
    if (old != null && old != _photo) await photos.discard(old);
    _unsavedPhoto = null;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final f = widget.existing!;
    final store = FleetScope.read(context);
    final photos = _photos;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this fill?'),
        content: const Text(
          'Its litres, amount and photo are removed from the log. Tank '
          'mileage around it is worked out again without it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await store.deleteFill(f.id);
    if (f.photoPath != null) await photos.discard(f.photoPath!);
    if (mounted) Navigator.of(context).pop();
  }

  List<Fill> _neighbours() => FleetScope.read(context).book
      .fillsOf(widget.vehicleId)
      .where((f) => f.id != widget.existing?.id)
      .toList();

  @override
  Widget build(BuildContext context) {
    final store = FleetScope.of(context);
    final vehicle = store.book.vehicleById(widget.vehicleId);
    if (vehicle == null) {
      return const Scaffold(body: Center(child: Text('Vehicle deleted.')));
    }
    final currency = store.book.currency;
    final check = checkFillInput(
      _input,
      vehicle: vehicle,
      neighbours: _neighbours(),
      now: store.now(),
    );
    String? err(String k) => _tried ? check.errors[k] : null;
    final prev = _neighbours().where((f) => !f.at.isAfter(_at)).lastOrNull;
    final price = (check.litresMl ?? 0) > 0 && check.amountMinor != null
        ? pricePerLitreMinor(check.amountMinor!, check.litresMl!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Log a fill' : 'Fill'),
        actions: [
          if (widget.existing != null)
            IconButton(
              tooltip: 'Delete fill',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(vehicle.label, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event),
            label: Text(formatDateTime(_at)),
          ),
          if (err('at') != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                err('at')!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _odo,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Odometer (km) *',
              helperText: prev == null
                  ? null
                  : 'Previous fill: ${formatKm(prev.odometerKm)} km',
              errorText: err('odometer'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _litres,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Litres on the pump *',
              errorText: err('litres'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount on the receipt (${currency.symbol}) *',
              helperText: price == null
                  ? null
                  : '${formatMoney(price, currency)} per litre',
              errorText: err('amount'),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _full,
            onChanged: (v) => setState(() => _full = v),
            title: const Text('Filled to the top'),
            subtitle: const Text(
              'Until the nozzle clicked off. Mileage is measured between '
              'full fills; a part fill is added to the next full one.',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _driver,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Driver'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _station,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Pump / station'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'Note'),
          ),
          const SizedBox(height: 16),
          Text(
            'Photo of the pump display or receipt',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_photo != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(
                File(_photo!),
                height: 240,
                fit: BoxFit.cover,
                semanticLabel: 'Photo of the pump or receipt',
                errorBuilder: (_, _, _) =>
                    const Text('The photo file is missing from this phone.'),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _takePhoto(fromGallery: false),
                icon: const Icon(Icons.photo_camera),
                label: Text(_photo == null ? 'Take photo' : 'Retake'),
              ),
              OutlinedButton.icon(
                onPressed: () => _takePhoto(fromGallery: true),
                icon: const Icon(Icons.photo_library),
                label: const Text('From gallery'),
              ),
            ],
          ),
          for (final w in check.warnings)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber),
                  const SizedBox(width: 8),
                  Expanded(child: Text(w)),
                ],
              ),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(widget.existing == null ? 'Save fill' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}
