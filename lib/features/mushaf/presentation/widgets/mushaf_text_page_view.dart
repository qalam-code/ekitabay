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
    _started = DateTime.now();
    _ticker?.cancel();
    // l'étape en cours s'affiche et se met à jour pendant l'attente
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    final repo = sl<MushafTextRepository>();
    return repo.page(widget.page).timeout(const Duration(seconds: 40)).catchError((Object e) {
      // étape au moment de l'échec (elle peut finir plus tard)
      // détail pour le développeur seulement
      debugPrint('Page ${widget.page} : étape ${repo.stepOf(widget.page) ?? '?'} · '
          'fait ${repo.logOf(widget.page)} · $e');
      _failure = e is TimeoutException ? 'lent' : 'erreur';
      throw e;
    }).whenComplete(() => _ticker?.cancel());
  }

  String? _failure;
  DateTime _started = DateTime.now();
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
  late final QcfPage? _ready = sl<MushafTextRepository>().readyPage(widget.page);
  int? _selected;

  // Mesures de la page, gardées tant que la taille ne change pas.
  String? _measureKey;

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
                      if (DateTime.now().difference(_started).inSeconds >= 3)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
                          child: Text(
                            '${DateTime.now().difference(_started).inSeconds} s · '
                            '${sl<MushafTextRepository>().stepOf(widget.page) ?? '?'} · '
                            '${sl<MushafTextRepository>().logOf(widget.page)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Roboto', fontSize: 11, color: _muted),
                          ),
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
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
            child: Stack(clipBehavior: Clip.none, children: [
              // double cadre doré autour de la feuille
              Positioned.fill(
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    color: _paper,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _gold, width: 2),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: P.dark ? 0.35 : 0.10),
                          blurRadius: 18,
                          offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _gold, width: 0.8),
                    ),
                    child: LayoutBuilder(
                        builder: (context, c) => _lines(page, c.maxWidth, c.maxHeight, highlights, playing)),
                  ),
                ),
              ),
              // numéro de page dans un losange doré, à cheval sur le cadre
              Positioned(
                bottom: -17,
                left: 0,
                right: 0,
                child: Center(
                  child: Transform.rotate(
                    angle: math.pi / 4,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: _paper, border: Border.all(color: _gold, width: 1.2)),
                      child: Transform.rotate(
                        angle: -math.pi / 4,
                        child: Center(
                          child: Text(arabicDigits(widget.page),
                              style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 13, color: _ink)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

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
      final m = repo.measureOf(page.page);
      double widest;
      if (m != null && !_verified) {
        // Une fois par session : les mesures gardées concordent-elles avec
        // le moteur de texte ? Sinon on les abandonne.
        _verified = true;
        final widths = {for (final l in page.lines) l.number: _width(l, family, probe)};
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
        final widths = {for (final l in page.lines) l.number: _width(l, family, probe)};
        widest = widths.values.fold<double>(0, math.max);
        _full = {for (final e in widths.entries) if (e.value >= widest * 0.82) e.key};
      }
      _fs = math.min(probe * width / (widest == 0 ? width : widest), lineH * 0.62);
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
    final frameW = width * 0.94;
    final textW = frameW * 0.80;
    final rowsCount = page.lines.length + (page.page == 2 ? 2 : 1) + 2;

    // Taille : la ligne la plus longue occupe la largeur du texte.
    const probe = 30.0;
    final widest = page.lines.fold<double>(0, (m, l) => math.max(m, _width(l, family, probe)));
    final lineH = math.min(height * 0.82 / rowsCount, frameW * 0.16);
    final fs = math.min(probe * textW / (widest == 0 ? textW : widest), lineH * 0.62);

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
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: EdgeInsets.symmetric(vertical: lineH * 0.7, horizontal: 14),
          decoration: BoxDecoration(
            color: _cartouche,
            border: Border.all(color: _gold, width: 2),
            borderRadius: BorderRadius.all(Radius.elliptical(frameW / 2, lineH * 1.6)),
          ),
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
                child: Center(child: _wordLine(l, family, fs, false, textW, highlights, playing)),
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
  Widget _wordLine(QcfLine line, String family, double fs, bool full, double width,
      Map<int, int> highlights, int? playing) {
    final style = TextStyle(fontFamily: family, fontSize: fs, color: _ink, height: 1.45);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < line.words.length; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onEmptyTap,
            onLongPress: () => _longPress(line.words[i].serial),
            onDoubleTap: () => playFromVerse(context, sl<MushafRepository>().refOf(line.words[i].serial)),
            child: Container(
              color: _colorOf(line.words[i].serial, highlights, playing),
              child: Text(
                i < line.words.length - 1 ? '${line.words[i].code} ' : line.words[i].code,
                textDirection: TextDirection.rtl,
                style: style,
              ),
            ),
          ),
      ],
    );
    if (full) {
      return SizedBox(
        width: width,
        child: FittedBox(fit: BoxFit.contain, child: row),
      );
    }
    return Center(child: FittedBox(fit: BoxFit.scaleDown, child: row));
  }

  Color? _colorOf(int serial, Map<int, int> highlights, int? playing) {
    if (serial == _selected) return const Color(0xFFB9DFC6).withValues(alpha: 0.7);
    if (serial == playing) return const Color(0xFFE8C46A).withValues(alpha: 0.45);
    final argb = highlights[serial];
    return argb == null ? null : Color(argb).withValues(alpha: 0.45);
  }
}
