import 'package:flutter/material.dart';

import '../domain/mileage.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'settings_screen.dart';
import 'vehicle_form.dart';
import 'vehicle_screen.dart';
import 'widgets.dart';

/// The fleet at a glance: every vehicle with its mileage, cost per km and
/// open flags, worst first.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FleetScope.of(context);
    final book = store.book;
    final reports = [...store.reports]
      ..sort((a, b) {
        final byAlert = b
            .countAt(Severity.alert)
            .compareTo(a.countAt(Severity.alert));
        return byAlert != 0
            ? byAlert
            : b.countAt(Severity.watch).compareTo(a.countAt(Severity.watch));
      });
    final km = reports.fold(0, (s, r) => s + r.km);
    final spend = reports.fold(0, (s, r) => s + r.spendMinor);
    final excess = reports.fold(0, (s, r) => s + r.excessCostMinor);
    final notes = [?store.loadWarning, ?store.saveError];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fuel log'),
        actions: [
          IconButton(
            tooltip: 'Settings and export',
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const VehicleForm())),
        icon: const Icon(Icons.add),
        label: const Text('Add vehicle'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          for (final n in notes)
            MaterialBanner(
              content: Text(n),
              leading: const Icon(Icons.warning_amber),
              actions: const [SizedBox.shrink()],
            ),
          if (!store.isPersistent)
            const MaterialBanner(
              content: Text(
                'This device would not give the app a folder, so the log '
                'works but is not kept after the app closes.',
              ),
              leading: Icon(Icons.warning_amber),
              actions: [SizedBox.shrink()],
            ),
          if (reports.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Add a vehicle, then log every fill: litres, amount, '
                'odometer, and whether the tank was filled to the top. After '
                'two full fills you get km per litre; after a few more, '
                'any tank that comes in short is flagged.',
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: StatRow([
                Stat(formatKm(km), 'km measured'),
                Stat(formatMoney(spend, book.currency), 'fuel bought'),
                Stat(
                  formatMoney(excess, book.currency),
                  'fuel unaccounted for',
                ),
              ]),
            ),
          const SizedBox(height: 8),
          for (final r in reports) _VehicleCard(r),
        ],
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard(this.report);
  final VehicleReport report;

  @override
  Widget build(BuildContext context) {
    final currency = FleetScope.of(context).book.currency;
    final r = report;
    final last = r.lastTank;
    final alerts = r.countAt(Severity.alert);
    final watch = r.countAt(Severity.watch);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => VehicleScreen(vehicleId: r.vehicle.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.vehicle.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (r.tanks.isEmpty)
                  Text(
                    r.reviews.isEmpty
                        ? 'No fills yet.'
                        : 'Waiting for a second full-tank fill to measure.',
                  )
                else
                  StatRow([
                    Stat(formatKmpl(last!.kmpl), 'km/L last tank'),
                    Stat(formatKmpl(r.kmpl!), 'km/L overall'),
                    Stat(formatMoney(r.costPerKmMinor!, currency), 'per km'),
                  ]),
                if (alerts + watch > 0) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (alerts > 0) SeverityBadge(Severity.alert, alerts),
                      if (watch > 0) SeverityBadge(Severity.watch, watch),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
