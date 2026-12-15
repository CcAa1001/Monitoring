import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/features/desktop/desktop_shell_screen_v2.dart';
import 'package:factory_monitoring_app/models/allowed_location.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/item_category.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('registration selects the first active rack and editing preserves a loan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1366, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = MockInventoryRepository.library();
    Future<String?> location(Item? item) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ItemEditorDialog(
              key: ValueKey(item),
              repository: repo,
              item: item,
              locations: const [
                AllowedLocation(id: '1', code: 'RUANG BACA', type: LocationType.line, isActive: true),
                AllowedLocation(id: '2', code: 'RAK A1', type: LocationType.rack, isActive: false),
                AllowedLocation(id: '3', code: 'RAK A2', type: LocationType.rack, isActive: true),
              ],
              categories: const [ItemCategory(id: 'b', name: 'Buku', isActive: true)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(DropdownButtonFormField<String>);
      return tester.widget<DropdownButtonFormField<String>>(fields.last).initialValue;
    }

    expect(await location(null), 'RAK A2');
    const loan = Item(
      id: 'x',
      qrCode: 'Q',
      name: 'Buku',
      category: 'Buku',
      currentLocation: 'RUANG BACA',
      status: ItemStatus.borrowed,
      lastBorrowerName: 'P01',
    );
    expect(await location(loan), 'RUANG BACA');
  });
}
