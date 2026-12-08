import 'package:flutter/material.dart';

import '../domain/export.dart';
import '../domain/mileage.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'fill_screen.dart';
import 'theme.dart';
import 'vehicle_form.dart';
import 'widgets.dart';

/// One vehicle: its mileage, every measured tank with its verdict, mileage
/// by driver, and every fill.
class VehicleScreen extends StatelessWidget {
  const VehicleScreen({required this.vehicleId, super.key});
  final String vehicleId;

  @override
  Widget build(BuildContext context) {
    final store = FleetScope.of(context);
    final report = store.reportFor(vehicleId);
    if (report == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This vehicle was deleted.')),
      );
    }
    final currency = store.book.currency;
    final r = report;

    return Scaffold(
      appBar: AppBar(
        title: Text(r.vehicle.name),
        actions: [
          IconButton(
            tooltip: 'Edit vehicle',
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => VehicleForm(vehicle: r.vehicle),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (r.vehicle.registration.isNotEmpty)
                  Text(r.vehicle.registration),
                const SizedBox(height: 12),
                StatRow([
                  Stat(r.kmpl == null ? '—' : formatKmpl(r.kmpl!), 'km/L'),
                  Stat(
                    r.costPerKmMinor == null
                        ? '—'
                        : formatMoney(r.costPerKmMinor!, currency),
                    'cost per km',
                  ),
                  Stat(formatKm(r.km), 'km measured'),
                  Stat(
                    '${formatLitres(r.excessMl)} L',
                    'unaccounted for',
                    ink: r.excessMl > 0
                        ? AppTheme.severityInk(
                            Severity.alert,
                            Theme.of(context).colorScheme,
                          )
                        : null,
                  ),
                ]),
                if (r.openLitresMl > 0 || r.uncountedLitresMl > 0) ...[
                  const SizedBox(height: 12),
                  Text(
                    [
                      if (r.openLitresMl > 0)
                        '${formatLitres(r.openLitresMl)} L since the last '
                            'full tank — counted at the next full fill.',
                      if (r.uncountedLitresMl > 0)
                        '${formatLitres(r.uncountedLitresMl)} L cannot be '
                            'placed in any tank (before the first full fill, '
                            'or odometer out of order).',
                    ].join(' '),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FillScreen(vehicleId: vehicleId),
                    ),
                  ),
                  icon: const Icon(Icons.local_gas_station),
                  label: const Text('Log a fill'),
                ),
              ],
            ),
          ),
          SectionTitle('Tanks (${r.tanks.length})'),
          if (r.tanks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Mileage is measured from one full-tank fill to the next. '
                'Log two full fills to see the first tank.',
              ),
            ),
          for (final t in r.tanks.reversed) _TankTile(t),
          if (r.drivers.isNotEmpty) ...[
            const SectionTitle('By driver'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Only tanks where every fill names the same driver.'),
            ),
            for (final d in r.drivers)
              ListTile(
                title: Text(d.driver),
                subtitle: Text(
                  '${d.tanks} tank${d.tanks == 1 ? '' : 's'} · '
                  '${formatKm(d.km)} km'
                  '${d.flaggedTanks > 0 ? ' · ${d.flaggedTanks} flagged' : ''}',
                ),
                trailing: Text(
                  '${formatKmpl(d.kmpl)} km/L',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
          ],
          SectionTitle('Fills (${r.reviews.length})'),
          for (final rev in r.reviews.reversed) _FillTile(rev, vehicleId),
        ],
      ),
    );
  }
}

class _TankTile extends StatelessWidget {
  const _TankTile(this.tank);
  final Tank tank;

  @override
  Widget build(BuildContext context) {
    final currency = FleetScope.of(context).book.currency;
    final t = tank;
    final y = t.yardstickKmpl;
    final verdict = y == null
        ? 'Not judged yet — needs $minYardstickTanks clean tanks or your '
              'expected km/L.'
        : 'Yardstick ${formatKmpl(y)} km/L (${t.yardstickSource})';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${formatDate(t.start.at)} → ${formatDate(t.end.at)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${formatKmpl(t.kmpl)} km/L',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: t.flags.isEmpty
                          ? null
                          : AppTheme.severityInk(
                              worstOf(t.flags)!,
                              Theme.of(context).colorScheme,
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${formatKm(t.km)} km · ${formatLitres(t.litresMl)} L · '
                '${formatMoney(t.costMinor, currency)} · '
                '${formatMoney(t.costPerKmMinor, currency)}/km'
                '${t.driver.isEmpty ? '' : ' · ${t.driver}'}',
              ),
              Text(
                verdict,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              FlagList(t.flags),
            ],
          ),
        ),
      ),
    );
  }
}

/// ` (+500)` after the odometer; ` (-100)` when it went backwards.
String _since(int? km) =>
    km == null ? '' : ' (${km >= 0 ? '+' : ''}${formatKm(km)})';

class _FillTile extends StatelessWidget {
  const _FillTile(this.review, this.vehicleId);
  final FillReview review;
  final String vehicleId;

  @override
  Widget build(BuildContext context) {
    final currency = FleetScope.of(context).book.currency;
    final f = review.fill;
    final worst = worstOf(
      review.flags.where((x) => x.severity != Severity.info),
    );
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FillScreen(vehicleId: vehicleId, existing: f),
        ),
      ),
      leading: Icon(
        worst == null ? Icons.local_gas_station : AppTheme.severityIcon(worst),
        color: worst == null ? null : AppTheme.severityInk(worst, scheme),
      ),
      title: Text(
        '${formatLitres(f.litresMl)} L · ${formatMoney(f.amountMinor, currency)}'
        '${f.full ? ' · full' : ' · part'}',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${formatDateTime(f.at)} · ${formatKm(f.odometerKm)} km'
            '${_since(review.kmSincePrevious)}'
            '${f.driver.isEmpty ? '' : ' · ${f.driver}'}',
          ),
          FlagList(review.flags, showInfo: false),
        ],
      ),
      trailing: f.hasPhoto
          ? const Icon(Icons.photo_camera, semanticLabel: 'has photo')
          : null,
    );
  }
}
