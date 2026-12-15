import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'config/app_config.dart';
import 'data/inventory_repository_factory.dart';
import 'data/supabase_inventory_repository.dart';
import 'features/root/trial_gate.dart';
import 'features/root/research_setup.dart';
import 'l10n/app_language.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // Load the same decoder from this deployment even when the CDN is offline.
    MobileScannerPlatform.instance.setBarcodeLibraryScriptUrl('vendor/zxing/index.min.js');
  }
  // Date names for both UI languages (id_ID and en_US); see l10n/app_language.dart.
  await initializeDateFormatting();
  await loadSavedLanguage();
  if (AppConfig.researchServer) {
    runApp(const ResearchSetup());
    return;
  }
  if (!AppConfig.validBackend) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Konfigurasi server belum siap. Periksa SUPABASE_URL dan SUPABASE_ANON_KEY untuk proyek uji.',
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  final repository = await InventoryRepositoryFactory.create();
  final app = MonitoringApp(repository: repository);
  if (AppConfig.libraryTrial && repository is SupabaseInventoryRepository) {
    runApp(TrialGate(check: repository.trialReady, child: app));
  } else {
    runApp(app);
  }
}
