import 'package:factory_monitoring_app/data/mock_inventory_repository.dart';
import 'package:factory_monitoring_app/models/allowed_location.dart';
import 'package:factory_monitoring_app/models/app_user.dart';
import 'package:factory_monitoring_app/models/item.dart';
import 'package:factory_monitoring_app/models/item_category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('F01 and F07 new role is retained when the password field is left blank', () async {
    final repo = MockInventoryRepository.library();
    const person = AppUser(
      id: 'staff',
      name: 'Pengamat',
      badgeId: 'A01',
      password: 'demo',
      role: UserRole.operator,
      isActive: true,
    );
    Future<AppUser?> login() => repo.authenticate(badgeId: person.badgeId, password: person.password);
    await repo.addUser(person);
    expect((await login())!.role, UserRole.operator);
    expect(await repo.authenticate(badgeId: 'A01', password: 'wrong'), isNull);
    await repo.updateUser(person.copyWith(role: UserRole.viewer, password: ''));
    expect((await login())!.role, UserRole.viewer);
    await repo.updateUser(person.copyWith(isActive: false));
    expect(await login(), isNull);
    await repo.deleteUser(person.id);
    expect((await repo.getUsers()).any((u) => u.id == person.id), isFalse);
  });

  test('F07 temporary book, category and shelf leave the baseline intact', () async {
    final repo = MockInventoryRepository.library();
    final initial = await repo.getItems();
    expect(initial.length, 20);
    expect(initial.map((e) => e.qrCode).toSet().length, 20);
    const category = ItemCategory(id: 'c', name: 'Referensi', isActive: true);
    const rack = AllowedLocation(id: 'r', code: 'RAK D', type: LocationType.rack, isActive: true);
    await repo.addCategory(category);
    await repo.addLocation(rack);
    await repo.updateCategory(category.copyWith(name: 'Majalah'));
    await repo.updateLocation(rack.copyWith(code: 'RAK D1'));
    expect((await repo.getCategories()).singleWhere((c) => c.id == 'c').name, 'Majalah');
    expect((await repo.getAllowedLocations()).singleWhere((l) => l.id == 'r').code, 'RAK D1');
    const book = Item(
      id: 'tmp',
      qrCode: 'UJI-TMP',
      name: 'Referensi',
      category: 'Majalah',
      currentLocation: 'RAK D1',
      status: ItemStatus.available,
    );
    await repo.addItem(book);
    expect((await repo.findItemByQr(book.qrCode))!.name, book.name);
    await repo.updateItem(book.copyWith(name: 'Referensi 2'));
    expect((await repo.findItemByQr(book.qrCode))!.name, 'Referensi 2');
    await repo.deleteItem(book.id);
    await repo.deleteCategory(category.id);
    await repo.deleteLocation(rack.id);
    expect(await repo.getItems(), initial);
    expect((await repo.getCategories()).length, 1);
    expect((await repo.getAllowedLocations()).length, 11);
  });
}
