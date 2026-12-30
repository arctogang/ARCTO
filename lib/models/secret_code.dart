/// Секретная фраза в поиске, открывающая мини-игру «Казино ТрадиционалЪ».
bool isCasinoCode(String query) {
  final normalized = query
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll(RegExp(r'[ъь"«»\.\!]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return normalized == 'казино традиционал' ||
      normalized == 'казино традицонал';
}
