import 'package:flutter/material.dart';

import '../domain/fleet.dart';
import '../domain/units.dart';
import 'app_scope.dart';

/// Add a vehicle, or edit / delete one.
class VehicleForm extends StatefulWidget {
  const VehicleForm({this.vehicle, super.key});
  final Vehicle? vehicle;

  @override
  State<VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends State<VehicleForm> {
  late final TextEditingController _name;
  late final TextEditingController _reg;
  late final TextEditingController _tank;
  late final TextEditingController _kmpl;
  bool _tried = false;

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    _name = TextEditingController(text: v?.name ?? '');
    _reg = TextEditingController(text: v?.registration ?? '');
    _tank = TextEditingController(
      text: v?.tankMl == null ? '' : formatLitres(v!.tankMl!),
    );
    _kmpl = TextEditingController(
      text: v?.expectedKmplCenti == null
          ? ''
          : minorToInput(v!.expectedKmplCenti!),
    );
  }

  @override
  void dispose() {
    for (final c in [_name, _reg, _tank, _kmpl]) {
      c.dispose();
    }
    super.dispose();
  }

  // Optional fields: blank is "not set", anything else must parse.
  String? get _nameError =>
      _name.text.trim().isEmpty ? 'Give the vehicle a name.' : null;
  String? get _tankError =>
      _tank.text.trim().isEmpty || (parseLitres(_tank.text) ?? 0) > 0
      ? null
      : 'Litres, e.g. 160.';
  String? get _kmplError =>
      _kmpl.text.trim().isEmpty || parseKmplCenti(_kmpl.text) != null
      ? null
      : 'km per litre, e.g. 4.5.';

  Future<void> _save() async {
    setState(() => _tried = true);
    if (_nameError != null || _tankError != null || _kmplError != null) {
      return;
    }
    final store = FleetScope.read(context);
    final tank = _tank.text.trim().isEmpty ? null : parseLitres(_tank.text);
    final kmpl = _kmpl.text.trim().isEmpty ? null : parseKmplCenti(_kmpl.text);
    final v = widget.vehicle;
    if (v == null) {
      await store.addVehicle(
        name: _name.text,
        registration: _reg.text,
        tankMl: tank,
        expectedKmplCenti: kmpl,
      );
    } else {
      await store.updateVehicle(
        v.copyWith(
          name: _name.text.trim(),
          registration: _reg.text.trim().toUpperCase(),
          tankMl: () => tank,
          expectedKmplCenti: () => kmpl,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final v = widget.vehicle!;
    final store = FleetScope.read(context);
    final photos = FleetScope.photosOf(context);
    final nav = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${v.name}?'),
        content: const Text(
          'The vehicle and every fill and photo logged against it are '
          'removed from this phone. Export a CSV first if you need a copy.',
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
    final paths = await store.deleteVehicle(v.id);
    for (final p in paths) {
      await photos.discard(p);
    }
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    String? shown(String? e) => _tried ? e : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.vehicle == null ? 'Add vehicle' : 'Edit vehicle'),
        actions: [
          if (widget.vehicle != null)
            IconButton(
              tooltip: 'Delete vehicle',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Name *',
              hintText: 'Tata 1109, Bolero pickup, Jeep 2',
              errorText: shown(_nameError),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reg,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Registration'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _tank,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Tank capacity (litres)',
              helperText: 'Optional. A fill bigger than this is flagged.',
              errorText: shown(_tankError),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _kmpl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: 'Expected km per litre',
              helperText:
                  'Optional. If blank, each tank is judged against this '
                  'vehicle\'s own recent clean tanks.',
              helperMaxLines: 3,
              errorText: shown(_kmplError),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Save vehicle')),
        ],
      ),
    );
  }
}
