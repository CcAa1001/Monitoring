import 'package:factory_monitoring_app/config/app_config.dart';
import 'package:factory_monitoring_app/features/root/research_setup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const url = 'https://abcdefghijklmnopqrst.supabase.co';
  const key = 'sb_publishable_abcdefghijklmnopq';
  test('setup accepts only a separate hosted trial and a publishable key', () {
    expect(AppConfig.isResearchProject(url, key), isTrue);
    expect(AppConfig.isResearchProject('$url/', key), isTrue);
    expect(AppConfig.isResearchProject('http://abcdefghijklmnopqrst.supabase.co', key), isFalse);
    expect(AppConfig.isResearchProject('$url/extra', key), isFalse);
    expect(AppConfig.isResearchProject('$url.invalid', key), isFalse);
    expect(AppConfig.isResearchProject('https://toldmzruqfktoxkmtrax.supabase.co', key), isFalse);
    expect(AppConfig.isResearchProject(url, 'sb_secret_fake'), isFalse);
  });
  testWidgets('invalid configuration stays on setup without saving', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ResearchSetup());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, url);
    await tester.enterText(find.byType(TextField).last, 'sb_secret_fake');
    await tester.tap(find.text('Periksa dan hubungkan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('kunci privat tidak diterima'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
}
