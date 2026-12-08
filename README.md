# Fuel log and mileage-theft detector

An offline Android/iOS app for fleet owners and owner-drivers. Log every fill — **litres,
amount, odometer, full tank or not, a photo of the pump or receipt** — and it computes
**km per litre for every tank**, **cost per km**, and flags the tanks whose mileage dropped
well below the vehicle's own normal, with the litres and money the distance did not need.

Part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) — open-source tools
for micro and small businesses in India and the Philippines.
Explainer site: <https://sreenivas-sadhu-prabhakara.github.io/fuel-log-mileage-theft-detector/>

## What it does

- **Vehicles.** Name, number plate, and optionally the tank capacity and the km/L the owner
  expects.
- **Fills.** Date and time, odometer (whole km), litres (up to 3 decimals, held as millilitres),
  amount (held as paise / centavos), *filled to the top* yes/no, driver, pump, note, and a camera
  or gallery photo of the pump display or receipt. The price per litre shows as you type.
- **Mileage per tank (full-to-full).** Between two full fills: distance = odometer difference;
  fuel = every litre after the first full fill up to and including the second, part fills
  carried in. The first full fill only sets the starting line; part fills before it, and fuel in
  a stretch whose odometer runs the wrong way, are reported as *cannot be placed*. Fuel after the
  last full fill is shown as *open*, counted at the next full fill.
- **Cost per km** per tank and per vehicle, rounded half-up to the paisa/centavo from integer
  totals.
- **Mileage-drop flag.** Each tank is judged against a yardstick: the owner's expected km/L if
  set, otherwise the median of the vehicle's last *N* tanks (default 5, at least 3) that were
  **not themselves flagged** and were long enough to judge — so a run of siphoned tanks cannot
  drag the yardstick down. A drop of ≥ the threshold (default 15%) is *watch*; ≥ twice the
  threshold is *alert*. The flag states the excess litres (fuel beyond `km ÷ yardstick`) and
  their cost at that tank's own average price. Tanks shorter than the minimum (default 50 km)
  are listed but not judged.
- **Receipt flags.** Odometer lower than the previous fill (*alert*) or unchanged (*watch*);
  more litres than the tank holds (*alert*); price per litre more than *X*% (default 8%) away
  from the median of the vehicle's recent receipts (*watch*); no photo (*info*).
- **By driver.** km/L per driver over the tanks where every fill, including the opening one,
  names that same driver; worst first.
- **Fleet overview.** Every vehicle with last-tank and overall km/L, cost per km and its
  alert/watch counts, alerts on top; totals for km measured, fuel bought and fuel unaccounted for.
- **Export.** Fills CSV and tanks CSV (with flags) copied to the clipboard; RFC 4180 quoting,
  and text cells starting with `= + - @` are defused against spreadsheet formula injection.
- **Settings.** ₹ INR or ₱ PHP, every threshold, and *delete everything*.

## Who it's for

Owners of small truck, tempo, pickup, bus, jeepney and taxi fleets, and owner-drivers, in India
and the Philippines, who pay for diesel or petrol by receipt and cannot ride along on every trip
— and who want to know which vehicle, which tank and which driver is costing more than it should.

## The named rules it implements

None. The catalog lists no regulation for this tool, and the app encodes none.

| Rule / method | Source | Where in the app |
| --- | --- | --- |
| *(no statutory rule)* — full-to-full ("tank-to-tank") fuel-economy measurement | Common practice for measuring a vehicle's real consumption; not a regulation | `lib/domain/mileage.dart` (`_buildTanks`) |
| Detection thresholds: 15% drop, 8% price gap, 5-tank yardstick (min 3), 50 km shortest tank | **This app's defaults, not standards** — user-editable in Settings; tune them to your vehicles and routes | `DetectionSettings` in `lib/domain/fleet.dart` |

## Install and run

Flutter 3.44 or newer (Dart 3.12).

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # units, mileage, flags, export, storage and widget tests
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

Layout: `lib/domain/` is pure Dart (no Flutter import — a test enforces it) and holds all the
arithmetic: `units.dart` (exact integer money/litres parsing and formatting), `fleet.dart`
(the log model, JSON, input checks), `mileage.dart` (tanks, yardstick, flags, drivers),
`export.dart` (dates and CSV). `lib/data/` keeps the log as one JSON file in the app folder
(atomic write; an unreadable file is renamed aside, never overwritten) and the photos next to
it. `lib/ui/` is the screens.

Dependencies, each doing something the app cannot do itself: `image_picker` (camera/gallery
photo) and `path_provider` (the app's private folder). No network library.

## Scope and accuracy

- **A flag is a question, not proof.** Load, gradient, traffic, idling, tyre pressure, a clogged
  filter, or a pump that clicks off early all move km/L. Full-to-full also depends on the tank
  being filled the same way each time; one early click-off makes one tank look bad and the next
  one look good.
- **Thresholds are defaults, not standards** — every one is editable. The rolling yardstick needs
  three clean tanks before it judges anything; set the expected km/L on the vehicle to be judged
  from the second full fill.
- **Only what is typed.** No fuel-level sensor, GPS, OBD or telematics. A consistently tampered
  odometer, or false figures with an unchecked photo, cannot be detected by arithmetic. The app
  does not read the photo — checking it is the owner's job.
- **Odometer in whole km.** A reading with a decimal is refused rather than rounded; so are
  litres beyond 3 decimals and amounts beyond 2.
- **Wrong-way odometers are saved, not refused** (with a warning), because a log that refuses a
  suspicious receipt cannot show it; the affected stretch is left out of mileage.
- **One phone, no sync, no backup.** Drivers cannot log into the owner's book from their own
  phones. The CSV export is the only copy. Photos are not included in the CSV.
- **Not accounting.** No GST, input tax credit or any tax; no fuel-price feed — the price per
  litre comes from your receipts. CNG by the kg is not modelled (litres only).
- Built and widget-tested for Android and iOS only. No web platform is shipped; a temporary web
  build was used for a browser smoke check, and in a browser the app keeps nothing.

## License

MIT — see [LICENSE](LICENSE).
