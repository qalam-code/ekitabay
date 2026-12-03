import 'dart:math' as math;

/// Résultat d'un mot du verset attendu après la récitation.
enum WordVerdict {
  /// Pas encore récité (pendant l'écoute).
  pending,

  /// Récité correctement.
  correct,

  /// Récité, mais légèrement différent (une lettre, une voyelle longue…).
  close,

  /// Récité de façon erronée, ou oublié.
  wrong,
}

/// Compare une récitation reconnue (texte sans voyelles, orthographe courante)
/// au verset attendu (écriture uthmani, celle qui est affichée), mot par mot.
class RecitationMatcher {
  RecitationMatcher(String uthmani)
      : words = uthmani.split(RegExp(r'\s+')).where(_hasLetter).toList() {
    _keys = [for (final w in words) normalizeArabic(w)];
  }

  /// Mots du verset tels qu'affichés (les signes de pause isolés sont exclus).
  final List<String> words;
  late final List<String> _keys;

  /// Après [match] : pour chaque mot attendu, l'indice du (premier) mot
  /// entendu qui lui correspond, ou -1.
  List<int> heardIndex = const [];

  static bool _hasLetter(String w) => RegExp(r'[ء-يٱ]').hasMatch(w);

  /// Verdict de chaque mot pour le texte reconnu [heard].
  /// Avec [finished] à false (écoute en cours), les mots qui suivent le
  /// dernier mot reconnu restent « pending » au lieu d'être comptés oubliés.
  List<WordVerdict> match(String heard, {bool finished = true}) {
    final said = heard.split(RegExp(r'\s+')).map(normalizeArabic).where((w) => w.isNotEmpty).toList();
    final n = _keys.length, m = said.length;
    final out = List.filled(n, finished ? WordVerdict.wrong : WordVerdict.pending);
    heardIndex = List.filled(n, -1);
    if (m == 0 || n == 0) return out;

    // Alignement par programmation dynamique : coût minimal pour faire
    // correspondre les i premiers mots attendus aux j premiers mots entendus.
    const skipExpected = 1.0; // mot oublié
    const skipHeard = 0.6; // mot en trop (hésitation, répétition)
    final cost = List.generate(n + 1, (_) => List.filled(m + 1, 0.0));
    final move = List.generate(n + 1, (_) => List.filled(m + 1, 0));
    for (var i = 1; i <= n; i++) {
      cost[i][0] = i * skipExpected;
      move[i][0] = 1;
    }
    for (var j = 1; j <= m; j++) {
      cost[0][j] = j * skipHeard;
      move[0][j] = 2;
    }
    for (var i = 1; i <= n; i++) {
      for (var j = 1; j <= m; j++) {
        var best = cost[i - 1][j] + skipExpected;
        var how = 1;
        final heardSkip = cost[i][j - 1] + skipHeard;
        if (heardSkip < best) {
          best = heardSkip;
          how = 2;
        }
        final one = cost[i - 1][j - 1] + (1 - similarity(_keys[i - 1], said[j - 1])) * 1.6;
        if (one < best) {
          best = one;
          how = 3;
        }
        // Deux mots entendus pour un mot uthmani (يَٰٓأَيُّهَا = يا أيها).
        if (j >= 2) {
          final two = cost[i - 1][j - 2] +
              (1 - similarity(_keys[i - 1], said[j - 2] + said[j - 1])) * 1.6 +
              0.1;
          if (two < best) {
            best = two;
            how = 4;
          }
        }
        cost[i][j] = best;
        move[i][j] = how;
      }
    }

    // Pendant l'écoute, on aligne le texte entendu sur le meilleur début de
    // verset : les mots attendus après lui ne sont pas encore « oubliés ».
    var end = n;
    if (!finished) {
      var bestEnd = 0;
      var bestCost = cost[0][m];
      for (var i = 1; i <= n; i++) {
        if (cost[i][m] <= bestCost) {
          bestCost = cost[i][m];
          bestEnd = i;
        }
      }
      end = bestEnd;
    }

    var i = end, j = m;
    while (i > 0 && j >= 0) {
      if (j == 0) {
        out[i - 1] = WordVerdict.wrong;
        i--;
        continue;
      }
      switch (move[i][j]) {
        case 1:
          out[i - 1] = WordVerdict.wrong;
          i--;
        case 2:
          j--;
        case 3:
          out[i - 1] = _verdict(similarity(_keys[i - 1], said[j - 1]));
          heardIndex[i - 1] = j - 1;
          i--;
          j--;
        case 4:
          out[i - 1] = _verdict(similarity(_keys[i - 1], said[j - 2] + said[j - 1]));
          heardIndex[i - 1] = j - 2;
          i--;
          j -= 2;
        default:
          i--;
      }
    }
    return out;
  }

  static WordVerdict _verdict(double s) => s >= 0.75
      ? WordVerdict.correct
      : s >= 0.5
          ? WordVerdict.close
          : WordVerdict.wrong;

  /// Part des mots justes (les mots « proches » comptent pour moitié).
  static int score(List<WordVerdict> verdicts) {
    if (verdicts.isEmpty) return 0;
    var points = 0.0;
    for (final v in verdicts) {
      if (v == WordVerdict.correct) points += 1;
      if (v == WordVerdict.close) points += 0.5;
    }
    return (points * 100 / verdicts.length).round();
  }
}

/// Ramène un mot arabe à ses lettres de base : sans voyelles ni signes
/// coraniques, alifs et hamzas unifiés, tā' marbūṭa = hā', alif maqṣūra = yā'.
/// Ainsi « ٱلصَّلَوٰةَ » → « الصلوه » et « الصلاة » → « الصلاه ».
String normalizeArabic(String s) {
  var t = s
      // voyelles, sukūn, shadda, signes coraniques, alif suscrit, tatwīl
      .replaceAll(RegExp(r'[ؐ-ًؚ-ٰٟۖ-ۭـ]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ء', '');
  // ne garder que les lettres arabes
  t = t.replaceAll(RegExp(r'[^ء-ي]'), '');
  return t;
}

/// Ressemblance de deux mots normalisés, entre 0 et 1 (distance d'édition).
double similarity(String a, String b) {
  if (a == b) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  // L'alif long écrit ou non (الكتب / الكتاب, الصلوه / الصلاه) ne compte presque pas.
  final aa = a.replaceAll('ا', ''), bb = b.replaceAll('ا', '');
  final base = 1 - _levenshtein(a, b) / math.max(a.length, b.length);
  final noAlif = aa.isEmpty || bb.isEmpty
      ? 0.0
      : (1 - _levenshtein(aa, bb) / math.max(aa.length, bb.length)) * 0.95;
  return math.max(base, noAlif);
}

int _levenshtein(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (j) => j);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= b.length; j++) {
      cur[j] = math.min(
        math.min(prev[j] + 1, cur[j - 1] + 1),
        prev[j - 1] + (a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1),
      );
    }
    prev = cur;
  }
  return prev[b.length];
}
