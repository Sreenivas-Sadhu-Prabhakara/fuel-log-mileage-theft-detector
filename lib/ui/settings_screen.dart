import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/export.dart';
import '../domain/fleet.dart';
import '../domain/mileage.dart';
import '../domain/units.dart';
import 'app_scope.dart';

/// Currency, the detection thresholds, export, and deleting everything.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FleetScope.of(context);
    final book = store.book;
    final s = book.settings;

    Future<void> copy(String label, String csv) async {
      final messenger = ScaffoldMessenger.of(context);
      await Clipboard.setData(ClipboardData(text: csv));
      messenger.showSnackBar(
        SnackBar(content: Text('$label CSV copied. Paste it into a sheet.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings and export')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Currency', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<Currency>(
            segments: const [
              ButtonSegment(value: Currency.inr, label: Text('₹ INR')),
              ButtonSegment(value: Currency.php, label: Text('₱ PHP')),
            ],
            selected: {book.currency},
            onSelectionChanged: (v) => store.setCurrency(v.first),
          ),
          const SizedBox(height: 24),
          Text(
            'Detection thresholds',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text(
            'Starting points, not standards. Tune them to your vehicles and '
            'routes: a loaded truck in the ghats will never match an empty '
            'one on the highway.',
          ),
          _Stepper(
            label: 'Mileage drop to flag',
            value: s.dropPercent,
            suffix: '%',
            min: 5,
            max: 50,
            step: 1,
            help: 'Twice this is an alert.',
            onChanged: (v) => store.setSettings(s.copyWith(dropPercent: v)),
          ),
          _Stepper(
            label: 'Price per litre off by',
            value: s.pricePercent,
            suffix: '%',
            min: 2,
            max: 50,
            step: 1,
            help: 'Compared with this vehicle\'s recent receipts.',
            onChanged: (v) => store.setSettings(s.copyWith(pricePercent: v)),
          ),
          _Stepper(
            label: 'Tanks in the yardstick',
            value: s.baselineTanks,
            suffix: '',
            min: minYardstickTanks,
            max: 20,
            step: 1,
            help: 'Median of this many recent clean tanks.',
            onChanged: (v) => store.setSettings(s.copyWith(baselineTanks: v)),
          ),
          _Stepper(
            label: 'Shortest tank to judge',
            value: s.minTankKm,
            suffix: ' km',
            min: 0,
            max: 1000,
            step: 10,
            help: 'Shorter tanks are listed, not flagged.',
            onChanged: (v) => store.setSettings(s.copyWith(minTankKm: v)),
          ),
          TextButton(
            onPressed: () => store.setSettings(const DetectionSettings()),
            child: const Text('Reset thresholds'),
          ),
          const SizedBox(height: 16),
          Text('Export', style: Theme.of(context).textTheme.titleMedium),
          const Text(
            'Copies a CSV to the clipboard to paste into a spreadsheet, a '
            'note or a message to yourself. It is also your only backup.',
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => copy('Fills', fillsCsv(book)),
            icon: const Icon(Icons.copy),
            label: const Text('Copy fills CSV'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => copy('Tanks', tanksCsv(book)),
            icon: const Icon(Icons.copy),
            label: const Text('Copy tanks CSV'),
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => _deleteAll(context),
            icon: const Icon(Icons.delete_forever),
            label: const Text('Delete everything on this phone'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAll(BuildContext context) async {
    final store = FleetScope.read(context);
    final photos = FleetScope.photosOf(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'Every vehicle, fill and photo is removed. There is no copy '
          'anywhere else.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final p in await store.deleteEverything()) {
      await photos.discard(p);
    }
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.suffix,
    required this.min,
    required this.max,
    required this.step,
    required this.help,
    required this.onChanged,
  });
  final String label;
  final int value;
  final String suffix;
  final int min;
  final int max;
  final int step;
  final String help;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(help),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Less $label',
          onPressed: value - step >= min ? () => onChanged(value - step) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Text('$value$suffix', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: 'More $label',
          onPressed: value + step <= max ? () => onChanged(value + step) : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    ),
  );
}
