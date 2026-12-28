import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/palette.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/juz.dart';
import '../../data/mushaf_repository.dart';
import '../../data/mushaf_text_repository.dart';
import '../providers/highlights_provider.dart';
import 'highlight_palette_sheet.dart';

/// Une page du Mushaf en texte net (polices QPC V2 du complexe du roi Fahd) :
/// 15 lignes justifiées, net à toute taille. Mêmes gestes que les images :
/// toucher = commandes, appui long = fenêtre du verset, double-tap = écoute.
/// Si la page n'est pas encore sur le téléphone et qu'il n'y a pas de
/// connexion, un message propose de réessayer.
class MushafTextPageView extends StatefulWidget {
  const MushafTextPageView({
    super.key,
    required this.page,
    this.focusSerial,
    this.onEmptyTap,
  });

  final int page;
  final int? focusSerial;
  final VoidCallback? onEmptyTap;

  @override
  State<MushafTextPageView> createState() => _MushafTextPageViewState();
}

class _MushafTextPageViewState extends State<MushafTextPageView> {
  late Future<QcfPage> _future = _load();

  /// Jamais d'attente sans fin : au-delà de 40 s, message et « Réessayer ».
  Future<QcfPage> _load() {
    _failure = null;
    final repo = sl<MushafTextRepository>();
    return repo.page(widget.page).timeout(const Duration(seconds: 40)).catchError((Object e) {
      // étape au moment de l'échec (elle peut finir plus tard)
      // détail pour le développeur seulement
      debugPrint('Page ${widget.page} : étape ${repo.stepOf(widget.page) ?? '?'} · '
          'fait ${repo.logOf(widget.page)} · $e');
      _failure = e is TimeoutException ? 'lent' : 'erreur';
      throw e;
    });
  }

  String? _failure;

  late final QcfPage? _ready = sl<MushafTextRepository>().readyPage(widget.page);
  int? _selected;

  // Mesures de la page, gardées tant que la taille ne change pas.
  String? _measureKey;

  // Écran en largeur : la page défile, et le verset lu doit rester visible.
  final _scroll = ScrollController();
  String? _followKey;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Fait défiler la page (écran en largeur) jusqu'au verset [serial], une
  /// fois par verset et par orientation : l'utilisateur reste libre de
  /// faire défiler entre deux versets.
  void _follow(QcfPage page, int? serial, double pageH, double viewH) {
    if (serial == null) return;
    final key = '$serial:${pageH.round()}';
    if (_followKey == key) return;
    _followKey = key;
    int? first, last;
    for (final l in page.lines) {
      if (l.words.any((w) => w.serial == serial)) {
        first ??= l.number;
        last = l.number;
      }
    }
    if (first == null || last == null) return;
    final lineH = pageH / 15;
    final top = (first - 1) * lineH;
    final bottom = last * lineH;
    // tout le verset au milieu s'il tient, sinon son début en haut
    final target = bottom - top <= viewH - lineH
        ? (top + bottom) / 2 - viewH / 2
        : top - lineH / 2;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      final to = target.clamp(0.0, max);
      // déjà entièrement visible : on ne bouge pas
      final now = _scroll.offset;
      if (top >= now && bottom <= now + viewH) return;
      _scroll.animateTo(to, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    });
  }

  /// Mesures gardées comparées une fois au moteur de texte (par session).
  static bool _verified = false;
  Set<int> _full = const {};
  double _fs = 20;

  static const _basmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';

  // Feuille ivoire (jour) ou vert très sombre (nuit), ornements dorés.
  static Color get _bg => P.dark ? const Color(0xFF0B120F) : const Color(0xFFEFE7D4);
  static Color get _paper => P.dark ? const Color(0xFF15201B) : const Color(0xFFFFFDF6);
  static Color get _ink => P.dark ? const Color(0xFFEDE4CC) : const Color(0xFF14110C);
  static Color get _gold => P.dark ? const Color(0xFFC9A55C) : const Color(0xFFB8965B);
  static Color get _cartouche => P.dark ? const Color(0xFF22302A) : const Color(0xFFFBF3E1);
  static Color get _muted => P.dark ? const Color(0xFFA9B3AC) : const Color(0xFF7A6A48);

  @override
  void initState() {
    super.initState();
    _selected = widget.focusSerial;
    // Pages voisines préparées pendant la lecture : elles s'ouvrent sans attente.
    _future.whenComplete(() {
      final p = widget.page;
      sl<MushafTextRepository>().prefetch([p + 1, p - 1, p + 2, p + 3]);
    }).ignore();
  }

  Widget _offline([Object? error]) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onEmptyTap,
        child: ColoredBox(
          color: _bg,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(sl<MushafTextRepository>().installed ? Icons.auto_stories_outlined : Icons.wifi_off_rounded,
                    size: 40, color: _gold),
                const SizedBox(height: 12),
                Text(
                  sl<MushafTextRepository>().installed
                      ? (_failure == 'lent'
                          ? 'La page met plus de temps que prévu à s\'afficher.\nTouchez « Réessayer ».'
                          : 'Cette page n\'a pas pu s\'afficher.\nTouchez « Réessayer ».')
                      : 'Cette page n\'est pas encore sur le téléphone.\nConnectez-vous pour l\'afficher : '
                          'elle restera ensuite disponible hors ligne.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Roboto', fontSize: 14, height: 1.4, color: _muted),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _future = _load()),
                  child: const Text('Réessayer', style: TextStyle(fontFamily: 'Roboto')),
                ),
              ]),
            ),
          ),
        ),
      );

  Future<void> _longPress(int serial) async {
    final repo = sl<MushafRepository>();
    setState(() => _selected = serial);
    await openVerseSheet(context, repo.refOf(serial));
    if (mounted) setState(() => _selected = null);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QcfPage>(
      future: _future,
      initialData: _ready,
      builder: (context, snap) {
        if (snap.hasError) {
          // Hors ligne et page pas encore sur le téléphone : un message.
          return _offline(snap.error);
        }
        final page = snap.data;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onEmptyTap,
          child: ColoredBox(
            color: _bg,
            child: page == null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      CircularProgressIndicator(strokeWidth: 2, color: _gold),
                      const SizedBox(height: 12),
                      Text(
                        sl<MushafTextRepository>().installed
                            ? 'Préparation de la page…'
                            : 'Téléchargement de la page…',
                        style: TextStyle(fontFamily: 'Roboto', fontSize: 13, color: _muted),
                      ),
                    ]),
                  )
                : _content(context, page),
          ),
        );
      },
    );
  }

  /// [ctx] : contexte du FutureBuilder, en cours de construction (les
  /// abonnements aux fournisseurs doivent se faire pendant un build).
  Widget _content(BuildContext ctx, QcfPage page) {
    final repo = sl<MushafRepository>();
    final surah = repo.surahForPage(widget.page);
    final header = TextStyle(fontFamily: 'UthmanicHafs', fontSize: 14, color: _muted);
    final highlights = ctx.watch<HighlightsProvider>().highlights;
    final playing = ctx.select<MushafAudioProvider, int?>((a) => a.currentSerial);
    final hizb = page.hizb == null ? '' : ' · الحزب ${arabicDigits(page.hizb!)}';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ColoredBox(
        color: _paper,
        child: Column(children: [
        // sourate · ❖ · juzʾ et hizb
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 4),
          child: Row(children: [
            Text(surah.name, style: header),
            Expanded(child: Center(child: Text('❖', style: TextStyle(fontSize: 11, color: _gold)))),
            Text('الجزء ${arabicDigits(juzOfPage(widget.page))}$hizb', style: header),
          ]),
        ),
        // Page sans cadre, comme le Mushaf imprimé et Quran.com : le texte
        // prend 94 % de la largeur (sa taille est calculée pour que les
        // lignes pleines la remplissent).
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 11),
            child: LayoutBuilder(builder: (context, c) {
              // Écran en largeur : la page garde les proportions d'une page du
              // Mushaf (plus haute que large) et défile verticalement, sinon
              // les lettres, limitées par la hauteur, rapetissent et les mots
              // des lignes pleines s'écartent pour remplir la largeur.
              if (c.maxWidth > c.maxHeight) {
                final pageH = c.maxWidth * 1.6;
                if (page.page > 2) _follow(page, playing, pageH, c.maxHeight);
                return SingleChildScrollView(
                  controller: _scroll,
                  child: SizedBox(
                    height: pageH,
                    child: _lines(page, c.maxWidth, pageH, highlights, playing),
                  ),
                );
              }
              _followKey = null; // en portrait : tout est visible
              return _lines(page, c.maxWidth, c.maxHeight, highlights, playing);
            }),
          ),
        ),
        // numéro de page
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: Text(arabicDigits(widget.page),
              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 14, color: _muted)),
        ),
      ]),
      ),
    );
  }

  /// Largeur naturelle d'un mot seul à la taille [fs].
  double _wordWidth(String code, String family, double fs) {
    final tp = TextPainter(
      text: TextSpan(text: code, style: TextStyle(fontFamily: family, fontSize: fs)),
      textDirection: TextDirection.rtl,
    )..layout();
    return tp.width;
  }

  /// Largeur d'une ligne de l'édition 1405, mots collés (leur espacement
  /// est dessiné dans les mots), à la taille [fs].
  double _glued(QcfLine line, String family, double fs) =>
      line.words.fold<double>(0, (w, x) => w + _wordWidth(x.code, family, fs));

  /// Largeur naturelle d'une ligne à la taille [fs].
  double _width(QcfLine line, String family, double fs) {
    final tp = TextPainter(
      text: TextSpan(
          text: line.words.map((w) => w.code).join(' '),
          style: TextStyle(fontFamily: family, fontSize: fs)),
      textDirection: TextDirection.rtl,
    )..layout();
    return tp.width;
  }

  Widget _lines(QcfPage page, double width, double height, Map<int, int> highlights, int? playing) {
    if (page.page <= 2) return _opening(page, width, height, highlights, playing);
    final lineH = height / 15;
    final family = page.fontFamily;

    // Taille commune : les lignes pleines remplissent la largeur.
    const probe = 30.0;
    // Mesure des lignes : coûteuse, faite une fois (pas à chaque verset lu).
    final key = '${page.page}:${width.round()}x${height.round()}';
    if (_measureKey != key) {
      final repo = sl<MushafTextRepository>();
      final glued = repo.isV1;
      double measure(QcfLine l) => glued ? _glued(l, family, probe) : _width(l, family, probe);
      final m = repo.measureOf(page.page);
      double widest;
      if (m != null && !_verified) {
        // Une fois par session : les mesures gardées concordent-elles avec
        // le moteur de texte ? Sinon on les abandonne.
        _verified = true;
        final widths = {for (final l in page.lines) l.number: measure(l)};
        final real = widths.values.fold<double>(0, math.max);
        if (real > 0 && ((m.widest * probe - real) / real).abs() > 0.02) {
          debugPrint('Mesures du Mushaf écartées : ${m.widest * probe} au lieu de $real');
          repo.discardMeasures();
        }
      }
      final cached = repo.measureOf(page.page);
      if (cached != null) {
        // mesures préparées une fois pour toutes les pages
        widest = cached.widest * probe;
        _full = cached.full;
      } else {
        final widths = {for (final l in page.lines) l.number: measure(l)};
        widest = widths.values.fold<double>(0, math.max);
        _full = {for (final e in widths.entries) if (e.value >= widest * 0.82) e.key};
      }
      // la ligne la plus longue tient tout juste dans la largeur (petite marge)
      // Taille commune à toutes les pages : calculée sur la ligne la plus
      // longue de 99 % des pages (16,01 em, mesuré sur les 604 polices par
      // tool/mushaf_stats). Seules les rares pages plus larges (443, 400,
      // 27, 177, 254, 575) prennent une taille un peu plus petite.
      final commonEm = repo.commonEm; // V2 : 16,01 em ; V1 : donné par son pack
      // Édition 1405 : une page aux lignes plus étroites grandit (3 % au plus)
      // au lieu d'ajouter de l'espace entre les mots. 1441 : taille stricte.
      final grow = repo.isV1 ? 1.03 : 1.0;
      final common = commonEm == null ? double.infinity : width * 0.995 / commonEm * grow;
      // Édition 1405, comme le Mushaf imprimé et Quran.com : chaque page
      // remplit la largeur avec ses mots collés, placés par la police
      // elle-même (elle fait déjà chevaucher les mots comme à l'impression).
      // Une page étroite grandit au lieu d'étirer ses espaces : la taille
      // varie un peu d'une page à l'autre (mesures : tool/mushaf_stats/spacing_v1.py).
      // Lignes pleines justifiées : leurs espaces sont recalculés et peuvent
      // rétrécir un peu (au moins 3/4 de l'espace naturel). Une page aux
      // lignes un peu larges garde ainsi la taille des autres (3 % au plus).
      final own = probe * width * 0.995 / (widest == 0 ? width : widest) * 1.03;
      _fs = glued
          ? math.min(probe * width * 0.995 / (widest == 0 ? width : widest), lineH * 0.62)
          : math.min(math.min(common, own), lineH * 0.62);
      _measureKey = key;
    }
    final full = _full;
    final fs = _fs;

    final repo = sl<MushafRepository>();

    // Lignes vides : titre de sourate et basmala avant le premier verset.
    final byNumber = {for (final l in page.lines) l.number: l};
    final rows = <Widget>[];
    for (var n = 1; n <= 15; n++) {
      final line = byNumber[n];
      if (line != null) {
        rows.add(_wordLine(line, family, fs, full.contains(n), width, highlights, playing));
        continue;
      }
      // Prochaine ligne écrite : commence-t-elle une sourate ?
      var next = n + 1;
      while (next <= 15 && !byNumber.containsKey(next)) {
        next++;
      }
      int? surahNumber;
      var basmala = false;
      if (next <= 15) {
        // avant un début de sourate : titre, puis basmala juste avant le verset 1
        final first = byNumber[next]!.words.first.serial;
        final ref = repo.refOf(first);
        if (ref.ayah == 1) surahNumber = ref.surah.number;
        basmala = next == n + 1;
      } else if (page.lines.isNotEmpty && page.page > 2) {
        // fin de page : titre de la sourate suivante, puis sa basmala ;
        // les lignes vides qui restent le sont vraiment
        final lastWritten = page.lines.last.number;
        final last = repo.refOf(page.lines.last.words.last.serial).surah.number;
        if (last < 114 && n - lastWritten <= 2) surahNumber = last + 1;
        basmala = n - lastWritten == 2;
      }
      final wantsBasmala = surahNumber != null && surahNumber != 1 && surahNumber != 9;
      if (basmala && wantsBasmala) {
        rows.add(_center(Text(_basmala,
            textDirection: TextDirection.rtl,
            style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: lineH * 0.5, color: _ink))));
      } else if (surahNumber != null) {
        rows.add(_surahTitle(repo.surahs[surahNumber - 1].name, lineH, surahNumber: surahNumber));
      } else {
        rows.add(const SizedBox.shrink());
      }
    }
    return Column(children: [for (final r in rows) SizedBox(height: lineH, child: r)]);
  }

  /// Pages 1 et 2, comme dans le Mushaf imprimé : un cadre orné au milieu
  /// de la page, le titre de la sourate en cartouche, la basmala (page 2),
  /// et les lignes courtes centrées, en grand.
  Widget _opening(QcfPage page, double width, double height, Map<int, int> highlights, int? playing) {
    final repo = sl<MushafRepository>();
    final family = page.fontFamily;
    final surah = page.page == 1 ? repo.surahs[0] : repo.surahs[1];
    // Pas de cadre autour du texte : il prend toute la largeur, comme sur
    // les autres pages (les coupures de ligne du Mushaf sont fixes, c'est la
    // ligne la plus longue qui décide de la taille).
    final frameW = width;
    final textW = width * 0.995;
    final rowsCount = page.lines.length + (page.page == 2 ? 2 : 1) + 2;

    // Taille : la ligne la plus longue occupe la largeur du texte.
    // Édition 1405 : l'espace de ses polices d'ouverture est très large ; les
    // mots sont mesurés sans lui, séparés par un petit écart régulier
    // (gap × taille), serrés comme sur Quran.com.
    const probe = 30.0;
    final gapEm = page.family == 'QCF1P' ? 0.08 : null;
    double lineWidth(QcfLine l) => gapEm == null
        ? _width(l, family, probe)
        : l.words.fold<double>(0, (w, x) => w + _wordWidth(x.code, family, probe)) +
            (l.words.length - 1) * gapEm * probe;
    final widest = page.lines.fold<double>(0, (m, l) => math.max(m, lineWidth(l)));
    final lineH = math.min(height * 0.82 / rowsCount, frameW * 0.18);
    final fs = math.min(probe * textW / (widest == 0 ? textW : widest), lineH * 0.68);

    Widget frieze() => Container(
          height: 14,
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            border: Border.symmetric(horizontal: BorderSide(color: _gold, width: 1)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (var i = 0; i < 14; i++)
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(width: 5, height: 5, color: _gold.withValues(alpha: 0.6)),
              ),
          ]),
        );

    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        frieze(),
        Container(
          width: frameW,
          padding: EdgeInsets.symmetric(vertical: lineH * 0.4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: lineH, child: _surahTitle(surah.name, lineH, surahNumber: surah.number)),
            if (page.page == 2)
              SizedBox(
                height: lineH,
                child: _center(Text(_basmala,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: lineH * 0.5, color: _ink))),
              ),
            for (final l in page.lines)
              SizedBox(
                height: lineH,
                child: Center(
                    child: _wordLine(l, family, fs, false, textW, highlights, playing,
                        gap: gapEm == null ? null : gapEm * fs)),
              ),
          ]),
        ),
        frieze(),
      ]),
    );
  }

  Widget _center(Widget child) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: child));

  /// Cartouche du début de sourate : double liseré, nom au centre,
  /// type de révélation et nombre de versets de part et d'autre.
  Widget _surahTitle(String name, double lineH, {int? surahNumber}) {
    final repo = sl<MushafRepository>();
    final surah = surahNumber == null ? null : repo.surahs[surahNumber - 1];
    final side = TextStyle(fontFamily: 'Roboto', fontSize: math.min(10.5, lineH * 0.2), color: _muted);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: lineH * 0.08, horizontal: 4),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _cartouche,
          borderRadius: BorderRadius.circular(lineH),
          border: Border.all(color: _gold, width: 1.4),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(lineH),
            border: Border.all(color: _gold.withValues(alpha: 0.7), width: 0.7),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            if (surah != null)
              Text(surah.revelationType, style: side, textDirection: TextDirection.ltr),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(name,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: lineH * 0.48, color: _ink)),
                ),
              ),
            ),
            if (surah != null)
              Text('${surah.ayahCount} versets', style: side, textDirection: TextDirection.ltr),
          ]),
        ),
      ),
    );
  }

  /// Une ligne écrite : les mots avec l'espace de la police, comme à
  /// l'impression. Les polices QPC sont dessinées pour que chaque ligne
  /// pleine ait la même largeur : on la met simplement à la largeur de la
  /// page, sans étirer les espaces.
  /// Une ligne écrite, à la même taille de police que toutes les autres
  /// lignes de la page (comme à l'impression). Ligne pleine : justifiée en
  /// répartissant l'espace entre les mots, sans agrandir les lettres. Autres
  /// lignes (fin de sourate…) : centrées.
  Widget _wordLine(QcfLine line, String family, double fs, bool full, double width,
      Map<int, int> highlights, int? playing, {double? gap}) {
    final style = TextStyle(fontFamily: family, fontSize: fs, color: _ink, height: 1.45);
    final words = line.words;
    Widget word(int i, {bool trailingSpace = false}) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onEmptyTap,
          onLongPress: () => _longPress(words[i].serial),
          onDoubleTap: () => playFromVerse(context, sl<MushafRepository>().refOf(words[i].serial)),
          child: Container(
            color: _colorOf(words[i].serial, highlights, playing),
            child: Text(
              trailingSpace ? '${words[i].code} ' : words[i].code,
              textDirection: TextDirection.rtl,
              style: style,
            ),
          ),
        );

    if (full && words.length > 1) {
      // L'espace entre deux mots du même verset garde la couleur du verset.
      return SizedBox(
        width: width,
        child: Row(children: [
          for (var i = 0; i < words.length; i++) ...[
            word(i),
            if (i < words.length - 1)
              Expanded(
                child: Container(
                  height: fs * 1.45,
                  color: words[i].serial == words[i + 1].serial
                      ? _colorOf(words[i].serial, highlights, playing)
                      : null,
                ),
              ),
          ],
        ]),
      );
    }
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < words.length; i++) ...[
          word(i, trailingSpace: gap == null && i < words.length - 1),
          if (gap != null && i < words.length - 1) SizedBox(width: gap),
        ],
      ],
    );
    return Center(child: FittedBox(fit: BoxFit.scaleDown, child: row));
  }

  Color? _colorOf(int serial, Map<int, int> highlights, int? playing) {
    if (serial == _selected) return const Color(0xFFB9DFC6).withValues(alpha: 0.7);
    if (serial == playing) return const Color(0xFFE8C46A).withValues(alpha: 0.45);
    final argb = highlights[serial];
    return argb == null ? null : Color(argb).withValues(alpha: 0.45);
  }
}
