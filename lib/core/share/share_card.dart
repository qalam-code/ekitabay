import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/premium_widgets.dart';
import 'share_content.dart';

/// Modèles d'image. Dimensions en pixels de l'image finale ; la carte est
/// dessinée au tiers (unités logiques) puis capturée au triple.
enum ShareTemplate {
  citation('Citation', 1080, 1350),
  mushaf('Page du Mushaf', 1080, 1350),
  note('Note', 1080, 1350),
  sable('Sable', 1080, 1350),
  lisible('Lisible', 1080, 1350);

  const ShareTemplate(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;

  /// Modèles proposés pour ce contenu (le bandeau porte le nom d'une sourate).
  static List<ShareTemplate> forContent(ShareContent c) => c.isVerse
      ? const [citation, lisible, mushaf, sable, note]
      : const [citation, lisible, note, sable];
}

const _logo = AssetImage('assets/branding/ekitabay_logo_1024.png');
const _green = Color(0xFF006437);
const _gold = Color(0xFFB8965B);
const _serif = 'serif';
const _sans = 'Roboto';

/// Une image de partage, dessinée à 1/3 de sa taille finale.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.content,
    required this.template,
    this.withTranslation = true,
    this.withArabic = true,
    this.onFit,
  });

  final ShareContent content;
  final ShareTemplate template;
  final bool withTranslation;

  /// false : seulement la traduction (plus lisible en statut WhatsApp).
  final bool withArabic;

  /// Appelé avec false quand le texte ne tient pas, même à la taille minimale.
  final ValueChanged<bool>? onFit;

  static const double u = 1 / 3; // 1 px de l'image finale en unités logiques

  @override
  Widget build(BuildContext context) {
    final w = template.width * u, h = template.height * u;
    return MediaQuery(
      // Taille du texte indépendante des réglages d'accessibilité du téléphone.
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        width: w,
        height: h,
        child: Directionality(textDirection: TextDirection.ltr, child: _build()),
      ),
    );
  }

  String get _tr => withTranslation ? content.translation : '';
  String get _arText => withArabic || _tr.isEmpty ? content.arabic : '';

  /// Couleur du module d'origine : Coran (vert), Hadith (bleu), Adhkar (ambre).
  Color get _accent => switch (content.kind) {
        ShareKind.verse => _green,
        ShareKind.hadith => const Color(0xFF1F4E79),
        ShareKind.dhikr => const Color(0xFF7A4E12),
      };

  /// Motif d'étoiles à huit branches, comme sur les bandeaux de l'application.
  static Widget _stars(Color color, {double scale = 1}) => Positioned.fill(
        child: IgnorePointer(child: CustomPaint(painter: _StarsPainter(color, scale))),
      );

  Widget _build() => switch (template) {
        ShareTemplate.citation => _citation(),
        ShareTemplate.mushaf => _mushafPage(),
        ShareTemplate.note => _note(),
        ShareTemplate.sable => _sable(),
        ShareTemplate.lisible => _lisible(),
      };

  // --- éléments communs ---

  static TextStyle _s(double px, Color c, {FontWeight w = FontWeight.w400, double ls = 0, String f = _sans}) =>
      TextStyle(fontFamily: f, fontSize: px * u, color: c, fontWeight: w, letterSpacing: ls * u, height: 1.25);

  Widget _logoBox(double px) => Container(
        padding: EdgeInsets.all(3 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular((px * 0.235 + 3) * u),
          border: Border.all(color: _gold, width: 2.5 * u),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(px * 0.235 * u),
          child: Image(image: _logo, width: px * u, height: px * u),
        ),
      );

  /// Texte arabe, filet et traduction, ajustés à la place disponible.
  Widget _texts({
    required double ar,
    required double tr,
    required Color arColor,
    required Color trColor,
    bool italic = true,
    FontWeight trWeight = FontWeight.w400,
    FontWeight arWeight = FontWeight.w400,
    String trFamily = _serif,
    TextAlign arAlign = TextAlign.center,
    TextAlign trAlign = TextAlign.center,
    Widget? divider,
    Widget? after,
    double gap = 40,
  }) {
    // Une seule langue : le texte prend la place, en plus grand.
    final arabic = _arText, translation = _tr;
    final solo = arabic.isEmpty || translation.isEmpty;
    return _FitTexts(
        arabic: arabic,
        translation: translation,
        arMax: (arabic.isNotEmpty && solo ? ar * 1.2 : ar) * u,
        trMax: (translation.isNotEmpty && solo ? tr * 1.35 : tr) * u,
        arMin: math.min(30, ar) * u,
        trMin: math.min(20, tr) * u,
        arColor: arColor,
        trColor: trColor,
        italic: italic,
        trWeight: trWeight,
        arWeight: arWeight,
        trFamily: trFamily,
        arAlign: arAlign,
        trAlign: trAlign,
        divider: solo ? null : divider,
        after: after,
        gap: gap * u,
        onFit: onFit,
      );
  }

  // --- modèles ---

  /// Signature discrète : logo et nom.
  Widget _mark(Color color, {double logo = 54}) => Row(mainAxisSize: MainAxisSize.min, children: [
        _logoBox(logo),
        SizedBox(width: 14 * u),
        Text('eKitabay', style: _s(30, color, w: FontWeight.w700, f: _serif)),
      ]);

  static String _arabicDigits(int n) =>
      n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();

  /// « Page du Mushaf » : comme la page de lecture de l'application (double
  /// cadre doré, losanges aux coins, cartouche de la sourate).
  Widget _mushafPage() {
    const ink = Color(0xFF14110C);
    final verseEnd = content.ayah != null && _arText.isNotEmpty ? ' ﴿${_arabicDigits(content.ayah!)}﴾' : '';
    Widget corner() => Transform.rotate(
          angle: math.pi / 4,
          child: Container(width: 26 * u, height: 26 * u, color: _gold),
        );
    return Container(
      color: const Color(0xFFEFE7D4),
      padding: EdgeInsets.all(44 * u),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: Container(
            padding: EdgeInsets.all(8 * u),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFDF6),
              border: Border.all(color: _gold, width: 4 * u),
            ),
            child: Container(decoration: BoxDecoration(border: Border.all(color: _gold, width: 1.5 * u))),
          ),
        ),
        Positioned(top: -13 * u, left: -13 * u, child: corner()),
        Positioned(top: -13 * u, right: -13 * u, child: corner()),
        Positioned(bottom: -13 * u, left: -13 * u, child: corner()),
        Positioned(bottom: -13 * u, right: -13 * u, child: corner()),
        Padding(
          padding: EdgeInsets.fromLTRB(58 * u, 66 * u, 58 * u, 46 * u),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 46 * u, vertical: 8 * u),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF3E1),
                  borderRadius: BorderRadius.circular(40 * u),
                  border: Border.all(color: _gold, width: 2.5 * u),
                ),
                child: Text(
                  content.surahArabic ?? content.label,
                  textDirection: content.surahArabic != null ? TextDirection.rtl : TextDirection.ltr,
                  style: content.surahArabic != null
                      ? TextStyle(fontFamily: 'UthmanicHafs', fontSize: 40 * u, color: ink)
                      : _s(32, ink, w: FontWeight.w700, f: _serif),
                ),
              ),
            ),
            SizedBox(height: 30 * u),
            Expanded(
              child: _FitTexts(
                arabic: _arText.isEmpty ? '' : '$_arText$verseEnd',
                translation: _tr,
                arMax: 104 * u,
                trMax: 68 * u,
                arMin: 30 * u,
                trMin: 20 * u,
                arColor: ink,
                trColor: ink,
                italic: false,
                trWeight: FontWeight.w700,
                arWeight: FontWeight.w700,
                trFamily: _sans,
                arAlign: TextAlign.center,
                trAlign: TextAlign.center,
                gap: 30 * u,
                after: content.ayah == null || _arText.isEmpty
                    ? Text(content.refLong,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontFamily: _serif, fontSize: 28 * u, fontStyle: FontStyle.italic, color: const Color(0xFF7A6A48)))
                    : null,
                onFit: onFit,
              ),
            ),
            SizedBox(height: 26 * u),
            Center(child: _mark(_green)),
          ]),
        ),
      ]),
    );
  }

  /// « Note » : fond blanc, trait vertical de la couleur du module, grand
  /// guillemet doré, texte aligné comme on le lit.
  Widget _note() {
    const ink = Color(0xFF111111);
    return Container(
      color: Colors.white,
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          width: 30 * u,
          decoration: BoxDecoration(
            color: _accent,
            border: Border(right: BorderSide(color: _gold, width: 6 * u)),
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(56 * u, 80 * u, 56 * u, 50 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('“', style: TextStyle(fontFamily: _serif, fontSize: 190 * u, height: 0.75, color: _gold)),
              Expanded(
                child: _texts(
                  ar: 90,
                  tr: 60,
                  italic: false,
                  trWeight: FontWeight.w700,
                  arWeight: FontWeight.w700,
                  trFamily: _sans,
                  arColor: ink,
                  trColor: ink,
                  arAlign: TextAlign.right,
                  trAlign: TextAlign.left,
                  after: Text(content.refLong,
                      style: TextStyle(fontFamily: _serif, fontSize: 30 * u, fontStyle: FontStyle.italic, color: const Color(0xFF666666))),
                  gap: 34,
                ),
              ),
              // guillemet fermant, même taille et même couleur que l'ouvrant
              Align(
                alignment: Alignment.centerRight,
                child: Text('”', style: TextStyle(fontFamily: _serif, fontSize: 190 * u, height: 0.75, color: _gold)),
              ),
              SizedBox(height: 10 * u),
              Align(alignment: Alignment.centerLeft, child: _mark(_green)),
            ]),
          ),
        ),
      ]),
    );
  }

  /// « Lisible » : fond blanc pur, texte noir au maximum de la largeur,
  /// numéro du verset dans un médaillon, petite signature. Le plus net
  /// après la compression des statuts WhatsApp.
  Widget _lisible() {
    const ink = Color(0xFF000000);
    const red = Color(0xFFB3261E);
    final verseEnd = content.ayah != null && _arText.isNotEmpty ? ' ﴿${_arabicDigits(content.ayah!)}﴾' : '';
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(36 * u, 44 * u, 36 * u, 30 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (content.isVerse && _arText.isNotEmpty) ...[
          Center(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 34 * u, vertical: 6 * u),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF59D),
                borderRadius: BorderRadius.circular(18 * u),
              ),
              child: Text('أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 34 * u, color: ink)),
            ),
          ),
          SizedBox(height: 18 * u),
        ],
        Expanded(
          child: _FitTexts(
            arabic: _arText.isEmpty ? '' : '$_arText$verseEnd',
            translation: _tr,
            arMax: 118 * u,
            trMax: 78 * u,
            arMin: 34 * u,
            trMin: 24 * u,
            arColor: ink,
            trColor: ink,
            italic: false,
            trWeight: FontWeight.w500,
            arWeight: FontWeight.w700,
            trFamily: _sans,
            arAlign: TextAlign.center,
            trAlign: TextAlign.center,
            gap: 22 * u,
            after: Text(
                content.isVerse
                    ? (verseEnd.isNotEmpty ? (content.surahName ?? content.refShort) : content.refShort)
                    : content.refLong,
                textAlign: TextAlign.center,
                style: _s(28, red, w: FontWeight.w700)),
            onFit: onFit,
          ),
        ),
        SizedBox(height: 16 * u),
        Center(child: _mark(_green, logo: 42)),
      ]),
    );
  }

  /// « Sable » : fond sable uni, texte vert foncé, titre en capitales espacées.
  Widget _sable() {
    const ink = Color(0xFF0B3D2A);
    final title = content.isVerse ? 'ALLAH ﷻ A DIT' : content.label.toUpperCase();
    return Container(
      color: const Color(0xFFEAD9B5),
      padding: EdgeInsets.fromLTRB(56 * u, 84 * u, 56 * u, 54 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, textAlign: TextAlign.center, style: _s(34, ink, w: FontWeight.w700, ls: 6, f: _serif)),
        SizedBox(height: 22 * u),
        Center(child: Container(width: 120 * u, height: 4 * u, color: ink)),
        SizedBox(height: 40 * u),
        Expanded(
          child: _texts(
            ar: 92,
            tr: 60,
            italic: false,
            trWeight: FontWeight.w700,
            arWeight: FontWeight.w700,
            trFamily: _sans,
            arColor: ink,
            trColor: ink,
            after: Text(content.refLong,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: _serif, fontSize: 30 * u, fontStyle: FontStyle.italic, color: const Color(0xFF5A4A2A))),
            gap: 36,
          ),
        ),
        SizedBox(height: 30 * u),
        Center(child: _mark(ink)),
      ]),
    );
  }

  /// « Citation » : fond ivoire uni, gros texte gras, une seule langue,
  /// bandeau émeraude avec le logo. Conçu pour rester net sur WhatsApp,
  /// qui recompresse les images (aucun motif ni dégradé derrière le texte).
  Widget _citation() {
    const ink = Color(0xFF1A1A1A);
    const brown = Color(0xFF7A6A48);
    final title = switch (content.kind) {
      ShareKind.verse => 'Allah ﷻ a dit :',
      _ => content.label,
    };
    return Container(
      color: const Color(0xFFFBF7EE),
      padding: EdgeInsets.all(22 * u),
      child: Container(
        // double filet doré
        padding: EdgeInsets.all(8 * u),
        decoration: BoxDecoration(border: Border.all(color: _gold, width: 4 * u)),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: _gold, width: 1.5 * u)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(46 * u, 60 * u, 46 * u, 34 * u),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: _s(40, _green, w: FontWeight.w700, f: _serif)),
                  SizedBox(height: 34 * u),
                  Expanded(
                    child: _texts(
                      ar: 92,
                      tr: 60,
                      italic: false,
                      trWeight: FontWeight.w700,
                      arWeight: FontWeight.w700,
                      trFamily: _sans,
                      arColor: ink,
                      trColor: ink,
                      after: Text(content.refLong,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: _serif,
                              fontSize: 30 * u,
                              fontStyle: FontStyle.italic,
                              color: brown,
                              height: 1.3)),
                      gap: 36,
                    ),
                  ),
                ]),
              ),
            ),
            // bandeau émeraude étoilé : logo et nom
            Stack(children: [
              Positioned.fill(child: Container(color: _green)),
              _stars(const Color(0xFFE8D3A6).withValues(alpha: 0.22), scale: 2.2),
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: _gold, width: 3 * u))),
                padding: EdgeInsets.symmetric(horizontal: 50 * u, vertical: 26 * u),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  _logoBox(66),
                  SizedBox(width: 18 * u),
                  Text('eKitabay', style: _s(36, const Color(0xFFF4EAD2), w: FontWeight.w700, f: _serif)),
                  Flexible(
                    child: Text('   ·   $kAppLinkLabel',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: _s(22, const Color(0xFFE8D3A6))),
                  ),
                ]),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Arabe + traduction (+ filet, + référence) : la plus grande taille qui
/// tient dans la place donnée, sans descendre sous le minimum lisible.
class _FitTexts extends StatelessWidget {
  const _FitTexts({
    required this.arabic,
    required this.translation,
    required this.arMax,
    required this.trMax,
    required this.arMin,
    required this.trMin,
    required this.arColor,
    required this.trColor,
    required this.italic,
    required this.trWeight,
    this.arWeight = FontWeight.w400,
    this.trFamily = 'serif',
    required this.arAlign,
    required this.trAlign,
    required this.gap,
    this.divider,
    this.after,
    this.onFit,
  });

  final String arabic;
  final String translation;
  final double arMax, trMax, arMin, trMin, gap;
  final Color arColor, trColor;
  final bool italic;
  final FontWeight trWeight;
  final FontWeight arWeight;

  /// Police de la traduction : sans empattements (Roboto) pour les modèles
  /// lus en statut, plus nette après la compression de WhatsApp.
  final String trFamily;
  final TextAlign arAlign, trAlign;
  final Widget? divider;
  final Widget? after;
  final ValueChanged<bool>? onFit;

  TextStyle _ar(double s) =>
      TextStyle(fontFamily: 'UthmanicHafs', fontSize: s, height: 1.85, color: arColor, fontWeight: arWeight);
  TextStyle _tr(double s) => TextStyle(
      fontFamily: trFamily,
      fontSize: s,
      height: 1.45,
      color: trColor,
      fontWeight: trWeight,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal);

  String get _trText => translation.isEmpty ? '' : (italic ? '« $translation »' : translation);

  double _height(String text, TextStyle style, TextDirection dir, TextAlign align, double width) {
    if (text.isEmpty) return 0;
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: dir,
      textAlign: align,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: width);
    final h = p.height;
    p.dispose();
    return h;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth;
      // Hauteur fixe : filet, référence et espacements.
      final parts = [if (arabic.isNotEmpty) 0, if (divider != null) 1, if (_trText.isNotEmpty) 2, if (after != null) 3];
      final fixed = (parts.length - 1).clamp(0, 9) * gap + (divider != null ? 8 : 0) + (after != null ? 14 : 0);
      var ar = arMax, tr = trMax;
      var fits = false;
      for (var f = 1.0; f >= 0.3; f -= 0.04) {
        ar = math.max(arMin, arMax * f);
        tr = math.max(trMin, trMax * f);
        final total = _height(arabic, _ar(ar), TextDirection.rtl, arAlign, width) +
            _height(_trText, _tr(tr), TextDirection.ltr, trAlign, width) +
            fixed;
        if (total <= c.maxHeight) {
          fits = true;
          break;
        }
        if (ar <= arMin && tr <= trMin) break;
      }
      if (onFit != null) WidgetsBinding.instance.addPostFrameCallback((_) => onFit!(fits));
      // Au-delà du minimum, le bloc est encore réduit pour tenir (et le
      // partage propose un format plus haut ou sans traduction).
      return Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: width,
            child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, p) in parts.indexed) ...[
              if (i > 0) SizedBox(height: gap),
              switch (p) {
                0 => Text(arabic, textDirection: TextDirection.rtl, textAlign: arAlign, style: _ar(ar)),
                1 => Center(child: divider),
                2 => Text(_trText, textAlign: trAlign, style: _tr(tr)),
                _ => after!,
              },
            ],
          ],
            ),
          ),
        ),
      );
    });
  }
}

/// Motif d'étoiles des images partagées ([scale] : taille relative à l'écran).
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.color, this.scale);
  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale * ShareCard.u);
    paintStars(canvas, Offset.zero & (size / (scale * ShareCard.u)), color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StarsPainter old) => old.color != color || old.scale != scale;
}
