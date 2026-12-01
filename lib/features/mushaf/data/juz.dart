/// Pages de début des 30 juzʾ dans le Mushaf de Médine (604 pages).
const List<int> juzStartPages = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, //
  201, 222, 242, 262, 282, 302, 322, 342, 362, 382, //
  402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
];

/// Numéro du juzʾ (1 à 30) d'une page.
int juzOfPage(int page) {
  var juz = 1;
  for (var i = 0; i < juzStartPages.length; i++) {
    if (juzStartPages[i] <= page) juz = i + 1;
  }
  return juz;
}

/// Chiffres arabes orientaux : 12 -> ١٢.
String arabicDigits(int n) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return n.toString().split('').map((c) => digits[int.parse(c)]).join();
}
