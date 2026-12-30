import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:arcto_reader_app/screens/article_screen.dart';
import 'package:arcto_reader_app/widgets/reading_progress_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('reading progress persists, never decreases, and reloads', (tester) async {
    databaseFactory = databaseFactorySqflitePlugin;
    var saved = 0.0;
    const channel = MethodChannel('com.tekartik.sqflite');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map? ?? {};
      final sql = args['sql'] as String? ?? '';
      switch (call.method) {
        case 'getDatabasesPath': return '/tmp/arcto-test-db';
        case 'openDatabase': return {'id': 1};
        case 'query':
          if (sql.contains('PRAGMA user_version')) return [{'user_version': 6}];
          if (sql.contains('meta')) {
            final values = args['arguments'] as List;
            return [{'value': values.first == 'import_rossia3' ? '2' : '1'}];
          }
          return [{
            'id': 1, 'title': 'Тестовая статья', 'author': 'Автор',
            'text': List.filled(150, 'Длинный текст статьи для проверки прокрутки.').join('\n'),
            'reading_progress': saved, 'favorite': 0,
          }];
        case 'update':
          if (!sql.contains('reading_progress')) return 1;
          final next = ((args['arguments'] as List).first as num).toDouble();
          if (next > saved) { saved = next; return 1; }
          return 0;
        default: return null;
      }
    });
    await tester.pumpWidget(const MaterialApp(home: ArticleScreen(articleId: 1)));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    scroll.jumpTo(scroll.maxScrollExtent / 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(saved, closeTo(0.5, 0.02));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    expect(tester.widget<ReadingProgressBar>(find.byType(ReadingProgressBar)).value,
        closeTo(0.5, 0.02));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: ArticleScreen(articleId: 1)));
    await tester.pumpAndSettle();
    expect(tester.widget<ReadingProgressBar>(find.byType(ReadingProgressBar)).value,
        closeTo(0.5, 0.02));
    final reopened = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    reopened.jumpTo(reopened.maxScrollExtent);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(saved, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });
}
