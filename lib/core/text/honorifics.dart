/// Certains livres (Word, pages IslamHouse, PDF) écrivent les formules
/// d'honneur — ﷺ, « qu'Allah l'agrée »… — avec une police spéciale qui
/// disparaît à l'extraction : il reste des parenthèses vides « () ».
/// Après « le Prophète », « le Messager d'Allah »… on remet ﷺ ; ailleurs
/// (Allah, un Compagnon) les parenthèses vides sont simplement retirées.
String fixHonorifics(String text) {
  if (!text.contains('(')) return text;
  return text
      .replaceAllMapped(_prophet, (m) => '${m.group(1)} ﷺ')
      .replaceAll(_empty, '')
      .replaceAll(RegExp(r' {2,}'), ' ');
}

final _prophet = RegExp(
  r"(proph[eè]te|messager(?: d[’']allah| de dieu)?|envoy[ée](?: d[’']allah)?|"
  r"mu[hḥ]ammad|mou[hḥ]ammad|mohamm?ed)\s*\(\s*\)",
  caseSensitive: false,
);
final _empty = RegExp(r'\s*\(\s*\)');
