import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arcto_reader_app/models/app_site.dart';
import 'package:arcto_reader_app/theme/app_themes.dart';

void main() {
  tearDown(() => SiteController.select(AppSite.arcto));

  test('переключение сайта идёт по кругу, скрытая 4ПТ пропускается', () {
    expect(SiteController.current.value, AppSite.arcto);
    SiteController.rareVisible.value = false;
    final order = <AppSite>[];
    for (var i = 0; i < SiteController.visibleSites.length; i++) {
      SiteController.toggle();
      order.add(SiteController.current.value);
    }
    expect(order, [
      AppSite.lenin,
      AppSite.golovin,
      AppSite.rossia3,
      AppSite.plato,
      AppSite.nbf,
      AppSite.bu3,
      AppSite.elements,
      AppSite.med,
      AppSite.barsuk,
      AppSite.eown,
      AppSite.urrealist,
      AppSite.apmw,
      AppSite.ft,
      AppSite.arcto,
    ]);

    SiteController.rareVisible.value = true;
    expect(SiteController.visibleSites, AppSite.values);
    SiteController.rareVisible.value = false;
  });

  test('у каждой библиотеки свой ключ и свой источник', () {
    final keys = AppSite.values.map((s) => s.key).toSet();
    final urls = AppSite.values.map((s) => s.sourceUrl).toSet();
    final titles = AppSite.values.map((s) => s.title).toSet();

    expect(keys.length, AppSite.values.length);
    expect(urls.length, AppSite.values.length);
    expect(titles.length, AppSite.values.length);
    expect(AppSiteInfo.fromKey('golovin'), AppSite.golovin);
    expect(AppSiteInfo.fromKey('arcto_old'), AppSite.arcto);
    expect(titles, isNot(contains('Арктогея Олд')));
    expect(AppSite.golovin.sourceUrl, 'https://golovinfond.ru/');
    expect(AppSiteInfo.fromKey('rossia3'), AppSite.rossia3);
    expect(AppSite.rossia3.sourceUrl, 'http://rossia3.ru/');
    expect(AppSiteInfo.fromKey('plato'), AppSite.plato);
    expect(AppSite.plato.sourceUrl, 'https://apoliteia.ru/plato');
    expect(AppSiteInfo.fromKey('dugin_4pt'), AppSite.dugin4pt);
    expect(AppSiteInfo.fromKey('elements'), AppSite.elements);
    expect(AppSiteInfo.fromKey('med'), AppSite.med);
    expect(AppSiteInfo.fromKey('barsuk'), AppSite.barsuk);
    expect(AppSiteInfo.fromKey('eown'), AppSite.eown);
    expect(AppSiteInfo.fromKey('urrealist'), AppSite.urrealist);
    expect(AppSiteInfo.fromKey('apmw'), AppSite.apmw);
    expect(AppSiteInfo.fromKey('ft'), AppSite.ft);
  });

  test('у каждой библиотеки своя тема оформления', () {
    final primaries =
        AppSite.values.map((s) => lightThemeFor(s).colorScheme.primary).toSet();
    expect(primaries.length, AppSite.values.length);
    for (final site in AppSite.values) {
      expect(lightThemeFor(site).textTheme.bodyMedium?.fontFamily, isNotNull);
      expect(darkThemeFor(site).colorScheme.brightness, Brightness.dark);
    }
  });
}
