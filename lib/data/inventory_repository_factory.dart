import '../config/app_config.dart';
import 'inventory_repository.dart';
import 'mock_inventory_repository.dart';
import 'supabase_inventory_repository.dart';

class InventoryRepositoryFactory {
  static Future<InventoryRepository> create() async {
    if (AppConfig.useSupabase) {
      return SupabaseInventoryRepository.initialize();
    }

    return AppConfig.libraryTrial ? MockInventoryRepository.library() : MockInventoryRepository.seeded();
  }
}
