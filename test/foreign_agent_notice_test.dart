import 'package:arcto_reader_app/models/article.dart';
import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/widgets/about_dialog.dart';
import 'package:arcto_reader_app/models/foreign_agent_notice.dart';
import 'package:arcto_reader_app/widgets/foreign_agent_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only verified full author aliases match, not surnames or mentions', () {
    expect(
        ForeignAgentNotices.forAuthor('  Станислав   Белковский '), isNotNull);
    expect(
        ForeignAgentNotices.forAuthor('Олег Кашин')?.includedOn, '03.06.2022');
    expect(ForeignAgentNotices.forAuthor('Борис Гребенщиков')?.includedOn,
        '30.06.2023');
    expect(ForeignAgentNotices.forAuthor('Белковский'), isNull);
    expect(ForeignAgentNotices.forAuthor('Алексей Цветков'), isNull);
    expect(ForeignAgentNotices.forAuthor('Интервью со Станиславом Белковским'),
        isNull);
    expect(ForeignAgentNotices.forAuthor('Александр Дугин'), isNull);
  });
  test('archive epigraph is marked as a quotation, not authorship', () {
    Article article(int id, AppSite site) => Article(
        id: id,
        site: site,
        title: 'Мистика',
        author: 'Б. Гребенщиков',
        source: '',
        year: '',
        text: '',
        url: '');
    final quoted = article(1200040, AppSite.eown);
    expect(ForeignAgentNotices.isQuotation(quoted), isTrue);
    expect(ForeignAgentNotices.forArticle(quoted)?.name, 'Борис Гребенщиков');
    expect(
        ForeignAgentNotices.forArticle(article(1200041, AppSite.eown)), isNull);
    expect(
        ForeignAgentNotices.forArticle(article(1200040, AppSite.med)), isNull);
  });
  testWidgets(
      'welcome notice and close button remain accessible on small screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
        home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
      child: Scaffold(body: ArctoAboutDialog()),
    )));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(ForeignAgentNotices.general));
    await tester.pumpAndSettle();
    expect(
        find.text(ForeignAgentNotices.general).hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('Понятно'));
    await tester.pumpAndSettle();
    expect(find.text('Понятно').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final brightness in Brightness.values) {
    testWidgets('notice is readable with large text in $brightness',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
                body: SingleChildScrollView(
                    child: Column(children: [
              ForeignAgentNotice(),
            ])))),
      ));
      expect(find.text(ForeignAgentNotices.general), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
