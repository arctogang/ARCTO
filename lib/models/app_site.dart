import 'package:flutter/foundation.dart';

/// Офлайн-библиотеки внутри приложения: "Арктогея" (arcto.apoliteia.ru),
/// ":ЛЕНИН:" (imperium.lenin.ru/LENIN), "Евгений ГОЛОВИН" (golovinfond.ru),
/// "Россия-3" (архив rossia3.ru за 2020 год) и "ПЛАТОН"
/// (билингва apoliteia.ru/plato) и книги Александра Дугина:
/// каждая книга — отдельная библиотека со своей обложкой,
/// каждая глава — отдельный текст.
/// «Черный фронт» объединяет архивы nbf.org.ru и schwarz-front.ru.
/// «Боевой устав» — БУ по подготовке и ведению общевойскового боя, часть 3.
/// «Элементы» — 9 номеров «Евразийского обозрения» (elements.lenin.ru).
/// «Евразийское движение» — тексты портала med.org.ru (без картинок).
/// «Барсук», «End of the World News» и «Ур-Реалист» — архивы lenin.ru.
/// У каждой свои тексты, свои фильтры и своё оформление.
enum AppSite {
  arcto,
  lenin,
  golovin,
  rossia3,
  plato,
  dugin4pt,
  nbf,
  bu3,
  elements,
  med,
  barsuk,
  eown,
  urrealist,
  apmw,
  ft,
}

extension AppSiteInfo on AppSite {
  String get key => switch (this) {
        AppSite.arcto => 'arcto',
        AppSite.lenin => 'lenin',
        AppSite.golovin => 'golovin',
        AppSite.rossia3 => 'rossia3',
        AppSite.plato => 'plato',
        AppSite.dugin4pt => 'dugin_4pt',
        AppSite.nbf => 'nbf',
        AppSite.bu3 => 'bu3',
        AppSite.elements => 'elements',
        AppSite.med => 'med',
        AppSite.barsuk => 'barsuk',
        AppSite.eown => 'eown',
        AppSite.urrealist => 'urrealist',
        AppSite.apmw => 'apmw',
        AppSite.ft => 'ft',
      };

  String get title => switch (this) {
        AppSite.arcto => 'АРКТОГЕЯ',
        AppSite.lenin => ':ЛЕНИН:',
        AppSite.golovin => 'Евгений ГОЛОВИН',
        AppSite.rossia3 => 'РОССИЯ-3',
        AppSite.plato => 'ПЛАТОН',
        AppSite.dugin4pt => 'ЧЕТВЕРТАЯ ПОЛИТИЧЕСКАЯ ТЕОРИЯ',
        AppSite.nbf => 'ЧЕРНЫЙ ФРОНТ',
        AppSite.bu3 => 'БОЕВОЙ УСТАВ',
        AppSite.elements => 'ЭЛЕМЕНТЫ',
        AppSite.med => 'ЕВРАЗИЙСКОЕ ДВИЖЕНИЕ',
        AppSite.barsuk => 'БАРСУК',
        AppSite.eown => 'END OF THE WORLD NEWS',
        AppSite.urrealist => 'УР-РЕАЛИСТ',
        AppSite.apmw => 'Against Post-Modern World',
        AppSite.ft => 'Философия традиционализма',
      };

  String get subtitle => switch (this) {
        AppSite.arcto => 'философский портал',
        AppSite.lenin => 'антикультурологический еженедельник',
        AppSite.golovin => 'тот, кто идет против дня, не должен бояться ночи',
        AppSite.rossia3 => 'портал сетевой войны',
        AppSite.plato => 'диалоги: русский и древнегреческий',
        AppSite.dugin4pt => 'Александр Дугин — книга по главам',
        AppSite.nbf => 'Национал-большевистский фронт · Традиция и Революция',
        AppSite.bu3 => 'часть 3 · взвод, отделение, танк (2005)',
        AppSite.elements => 'Евразийское обозрение · 1992–1998',
        AppSite.med => 'Международное Евразийское Движение · med.org.ru',
        AppSite.barsuk => 'журнал для детей · barsuk.lenin.ru',
        AppSite.eown => 'листок Санитаров леса · 1997–2000',
        AppSite.urrealist => 'UR-Realist Records · лейбл, альбомы, тексты',
        AppSite.apmw => 'Звенигород, 2011 · «Традиция» № 3 и 4',
        AppSite.ft => 'Александр Дугин · 15 лекций · 2002',
      };

  String get sourceUrl => switch (this) {
        AppSite.arcto => 'https://arcto.apoliteia.ru/',
        AppSite.lenin => 'http://imperium.lenin.ru/LENIN/',
        AppSite.golovin => 'https://golovinfond.ru/',
        AppSite.rossia3 => 'http://rossia3.ru/',
        AppSite.plato => 'https://apoliteia.ru/plato',
        AppSite.dugin4pt => 'https://www.4pt.su/',
        AppSite.nbf => 'http://schwarz-front.ru/',
        AppSite.bu3 => 'https://mil.ru/',
        AppSite.elements => 'http://elements.lenin.ru/',
        AppSite.med => 'http://med.org.ru/',
        AppSite.barsuk => 'http://barsuk.lenin.ru/',
        AppSite.eown => 'http://imperium.lenin.ru/EOWN/',
        AppSite.urrealist => 'http://imperium.lenin.ru/UR-REALIST/',
        AppSite.apmw => 'http://books.4pt.su/',
        AppSite.ft =>
          'https://dugin.ru/ru/book/filosofiya-tradicionalizma-2002',
      };

  /// Библиотека, которая показывается не при каждом запуске.
  bool get isRare => this == AppSite.dugin4pt;

  /// Книги читаются по порядку глав, а не по алфавиту.
  bool get isBook =>
      this == AppSite.dugin4pt || this == AppSite.bu3 || this == AppSite.ft;

  /// Порядок исходника (главы книги, номера журнала), а не алфавит.
  bool get keepsSourceOrder =>
      isBook ||
      this == AppSite.elements ||
      this == AppSite.barsuk ||
      this == AppSite.eown ||
      this == AppSite.urrealist ||
      this == AppSite.apmw;

  static AppSite fromKey(String key) => switch (key) {
        'lenin' => AppSite.lenin,
        'golovin' => AppSite.golovin,
        'rossia3' => AppSite.rossia3,
        'plato' => AppSite.plato,
        'dugin_4pt' => AppSite.dugin4pt,
        'nbf' => AppSite.nbf,
        'bu3' => AppSite.bu3,
        'elements' => AppSite.elements,
        'med' => AppSite.med,
        'barsuk' => AppSite.barsuk,
        'eown' => AppSite.eown,
        'urrealist' => AppSite.urrealist,
        'apmw' => AppSite.apmw,
        'ft' => AppSite.ft,
        _ => AppSite.arcto,
      };
}

/// Глобально выбранная библиотека. Переключение меняет и содержимое,
/// и тему оформления приложения.
class SiteController {
  SiteController._();

  static final ValueNotifier<AppSite> current = ValueNotifier(AppSite.arcto);

  static void select(AppSite site) => current.value = site;

  /// Показана ли в этом запуске редкая библиотека (см. rollRareSite).
  static final ValueNotifier<bool> rareVisible = ValueNotifier(false);

  static List<AppSite> get visibleSites => [
        for (final site in AppSite.values)
          if (!site.isRare || rareVisible.value) site,
      ];

  static void toggle() {
    final values = visibleSites;
    final index = values.indexOf(current.value);
    current.value = values[(index + 1) % values.length];
  }
}
