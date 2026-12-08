import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/fleet_repository.dart';
import 'data/fleet_store.dart';
import 'data/photos.dart';
import 'ui/app_scope.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not give the app a folder (or has no file system, as
  // in a browser), the log still opens and still computes mileage — it just
  // cannot be kept, and the home screen says so rather than refusing to start.
  FleetRepository repository;
  PhotoSource photos;
  try {
    final dir = await getApplicationDocumentsDirectory();
    repository = FleetRepository(
      File('${dir.path}/${FleetRepository.fileName}'),
    );
    photos = DevicePhotos(Directory('${dir.path}/fill_photos'));
  } catch (_) {
    repository = FleetRepository.memory();
    photos = const NoPhotos();
  }

  runApp(FuelLogApp(store: FleetStore(repository), photos: photos));
}

class FuelLogApp extends StatefulWidget {
  const FuelLogApp({required this.store, required this.photos, super.key});

  final FleetStore store;
  final PhotoSource photos;

  @override
  State<FuelLogApp> createState() => _FuelLogAppState();
}

class _FuelLogAppState extends State<FuelLogApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FleetScope(
      notifier: widget.store,
      photos: widget.photos,
      child: MaterialApp(
        title: 'Fuel log',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeScreen(),
      ),
    );
  }
}
