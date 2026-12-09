import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../injection_container.dart';
import '../../../mushaf_assets/presentation/providers/mushaf_assets_provider.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../data/juz.dart';
import '../../data/mushaf_repository.dart';
import '../../data/mushaf_text_repository.dart';
import '../providers/highlights_provider.dart';
import 'highlight_palette_sheet.dart';
import 'mushaf_page_view.dart';

/// Une page du Mushaf en texte net (polices QPC V2 du complexe du roi Fahd) :
/// 15 lignes justifiées, net à toute taille. Mêmes gestes que les images :
/// toucher = commandes, appui long = fenêtre du verset, double-tap = écoute.
/// Si la page n'est pas encore téléchargée et qu'il n'y a pas de connexion,
/// l'image de la page est affichée à la place.
class MushafTextPageView extends StatefulWidget {
  const MushafTextPageView({
    super.key,
    required this.page,
    required this.pagesDir,
    this.focusSerial,
    this.onEmptyTap,
    this.onZoomChanged,
  });

  final int page;
  final String pagesDir;
  final int? focusSerial;
  final VoidCallback? onEmptyTap;
  final ValueChanged<bool>? onZoomChanged;

  @override
  State<MushafTextPageView> createState() => _MushafTextPageViewState();
}

class _MushafTextPageViewState extends State<MushafTextPageView> {
  late Future<QcfPage> _future = sl<MushafTextRepository>().page(widget.page);
  late final QcfPage? _ready = sl<MushafTextRepository>().readyPage(widget.page);
  int? _selected;

  static const _basmala = 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ';
  static const _ink = Color(0xFF1B1B1B);
  static const _gold = Color(0xFFB8965B);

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

  bool get _imagesInstalled =>
      context.read<MushafAssetsProvider>().status == MushafAssetsStatus.ready;

  Widget _offline() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onEmptyTap,
        child: ColoredBox(
          color: Colors.white,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off_rounded, size: 40, color: Color(0xFF8A7A55)),
                const SizedBox(height: 12),
                const Text(
                  'Cette page n\'est pas encore sur le téléphone.\nConnectez-vous pour l\'afficher : '
                  'elle restera ensuite disponible hors ligne.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Roboto', fontSize: 14, height: 1.4, color: Color(0xFF5B6660)),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => setState(() => _future = sl<MushafTextRepository>().page(widget.page)),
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
          // Hors ligne et page pas encore en texte : l'image si elle est sur
          // le téléphone, sinon un message.
          if (!_imagesInstalled) return _offline();
          return MushafPageView(
            page: widget.page,
            pagesDir: widget.pagesDir,
            focusSerial: widget.focusSerial,
            onEmptyTap: widget.onEmptyTap,
            onZoomChanged: widget.onZoomChanged,
          );
        }
        final page = snap.data;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onEmptyTap,
          child: ColoredBox(
            color: Colors.white,
            child: page == null
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _content(page),
          ),
        );
      },
    );
  }

  Widget _content(QcfPage page) {
    final repo = sl<MushafRepository>();
    final surah = repo.surahForPage(widget.page);
    const header = TextStyle(fontFamily: 'UthmanicHafs', fontSize: 15, color: Color(0xFF6B5B3A));
    final highlights = context.watch<HighlightsProvider>().highlights;
    final playing = context.select<MushafAudioProvider, int?>((a) => a.currentSerial);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
            child: Row(children: [
              Text(surah.name, style: header),
              const Spacer(),
              Text('الجزء ${arabicDigits(juzOfPage(widget.page))}', style: header),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: LayoutBuilder(
                  builder: (context, c) => _lines(page, c.maxWidth, c.maxHeight, highlights, playing)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(arabicDigits(widget.page), style: header),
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
    final widths = {for (final l in page.lines) l.number: _width(l, family, probe)};
    final widest = widths.values.fold<double>(0, math.max);
    final full = {for (final e in widths.entries) if (e.value >= widest * 0.82) e.key};
    var fs = probe * width / (widest == 0 ? width : widest);
    fs = math.min(fs, lineH * 0.62);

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
        rows.add(_surahTitle(repo.surahs[surahNumber - 1].name, lineH));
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
    final rowsCount = page.lines.length + (page.page == 2 ? 2 : 1);

    // Taille : la ligne la plus longue occupe la largeur du texte.
    const probe = 30.0;
    final widest = page.lines.fold<double>(0, (m, l) => math.max(m, _width(l, family, probe)));
    final lineH = math.min(height * 0.82 / rowsCount, frameW * 0.16);
    final fs = math.min(probe * textW / (widest == 0 ? textW : widest), lineH * 0.62);

    return Center(
      child: Container(
        width: frameW,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          border: Border.all(color: _gold, width: 2.5),
          borderRadius: BorderRadius.circular(28),
        ),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: lineH * 0.5, horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF6EA),
            border: Border.all(color: _gold, width: 1),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: lineH, child: _surahTitle(surah.name, lineH)),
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
      ),
    );
  }

  Widget _center(Widget child) => Center(child: FittedBox(fit: BoxFit.scaleDown, child: child));

  Widget _surahTitle(String name, double lineH) => Padding(
        padding: EdgeInsets.symmetric(vertical: lineH * 0.08, horizontal: 6),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: _gold, width: 1.2),
            borderRadius: BorderRadius.circular(6),
            color: const Color(0xFFFBF6EA),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(name,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: lineH * 0.5, color: _ink)),
          ),
        ),
      );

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
