import 'package:arcto_reader_app/db/database_helper.dart';
import 'package:arcto_reader_app/screens/user_libraries_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'create validates empty name, saves details and opens empty library',
      (tester) async {
    databaseFactory = databaseFactorySqflitePlugin;
    final rows = <Map<String, Object?>>[];
    const channel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map? ?? {};
      final sql = args['sql'] as String? ?? '';
      switch (call.method) {
        case 'getDatabasesPath':
          return '/tmp/arcto-ui-test';
        case 'openDatabase':
          return {'id': 1};
        case 'query':
          if (sql.contains('PRAGMA user_version')) {
            return [
              {'user_version': 9}
            ];
          }
          if (sql.contains('user_libraries')) return rows;
          return <Map<String, Object?>>[];
        case 'insert':
          if (sql.contains('user_libraries')) {
            final values = args['arguments'] as List;
            rows.add(
                {'id': values[0], 'name': values[1], 'description': values[2]});
          }
          return 1;
        default:
          return null;
      }
    });
    await tester.pumpWidget(const MaterialApp(home: UserLibrariesScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Создать').last);
    await tester.pumpAndSettle();
    expect(find.text('Введите название'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).first, 'Личная коллекция');
    await tester.enterText(find.byType(TextFormField).last, 'Книги для чтения');
    await tester.tap(find.widgetWithText(FilledButton, 'Создать').last);
    await tester.pumpAndSettle();
    expect(rows.single['name'], 'Личная коллекция');
    expect(rows.single['description'], 'Книги для чтения');
    expect(find.text('Книги для чтения'), findsOneWidget);
    await tester.tap(find.text('Личная коллекция'));
    await tester.pumpAndSettle();
    expect(find.text('Главы не найдены. Добавьте книгу или измените поиск.'),
        findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await DatabaseHelper.instance.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}
