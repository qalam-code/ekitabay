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
  classique('Classique', 1080, 1350),
  nuit('Nuit', 1080, 1350),
  hadith('Carte', 1080, 1350),
  story('Statut (9:16)', 1080, 1920),
  carre('Carré (1:1)', 1080, 1080),
  bandeau('Bandeau', 1080, 1350);

  const ShareTemplate(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;

  /// Modèles proposés pour ce contenu (le bandeau porte le nom d'une sourate).
  static List<ShareTemplate> forContent(ShareContent c) => c.isVerse
      ? const [citation, mushaf, sable, note, classique, nuit, bandeau, story, carre, hadith]
      : const [citation, note, sable, hadith, classique, nuit, story, carre];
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

  /// Filet doré orné : ── ◆ ──
  static Widget _ornament(Color gold, {double width = 70}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: width * u, height: 2 * u, color: gold),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 14 * u),
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: 14 * u, height: 14 * u, color: gold),
          ),
        ),
        Container(width: width * u, height: 2 * u, color: gold),
      ]);

  Widget _build() => switch (template) {
        ShareTemplate.citation => _citation(),
        ShareTemplate.mushaf => _mushafPage(),
        ShareTemplate.note => _note(),
        ShareTemplate.sable => _sable(),
        ShareTemplate.classique => _classique(),
        ShareTemplate.nuit => _nuit(),
        ShareTemplate.hadith => _carte(),
        ShareTemplate.story => _story(),
        ShareTemplate.carre => _carre(),
        ShareTemplate.bandeau => _bandeau(),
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

  /// Signature : logo, nom, slogan et lien (toujours présente).
  Widget _footer({required Color name, required Color muted, required Color line, double logo = 76}) => Container(
        padding: EdgeInsets.only(top: 28 * u),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: line, width: 2 * u))),
        child: Row(children: [
          _logoBox(logo),
          SizedBox(width: 18 * u),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('eKitabay', style: _s(30, name, w: FontWeight.w700)),
              Text(kAppTagline, style: _s(21, muted)),
            ]),
          ),
          Text('Gratuit sur Android\n$kAppLinkLabel', textAlign: TextAlign.right, style: _s(19, muted)),
        ]),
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
          padding: EdgeInsets.fromLTRB(76 * u, 70 * u, 76 * u, 50 * u),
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
                arMax: 92 * u,
                trMax: 56 * u,
                arMin: 30 * u,
                trMin: 20 * u,
                arColor: ink,
                trColor: ink,
                italic: false,
                trWeight: FontWeight.w700,
                arWeight: FontWeight.w700,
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
            padding: EdgeInsets.fromLTRB(80 * u, 90 * u, 80 * u, 60 * u),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('“', style: TextStyle(fontFamily: _serif, fontSize: 190 * u, height: 0.75, color: _gold)),
              Expanded(
                child: _texts(
                  ar: 80,
                  tr: 54,
                  italic: false,
                  trWeight: FontWeight.w700,
                  arWeight: FontWeight.w700,
                  arColor: ink,
                  trColor: ink,
                  arAlign: TextAlign.right,
                  trAlign: TextAlign.left,
                  after: Text(content.refLong,
                      style: TextStyle(fontFamily: _serif, fontSize: 30 * u, fontStyle: FontStyle.italic, color: const Color(0xFF666666))),
                  gap: 34,
                ),
              ),
              SizedBox(height: 30 * u),
              Align(alignment: Alignment.centerLeft, child: _mark(_green)),
            ]),
          ),
        ),
      ]),
    );
  }

  /// « Sable » : fond sable uni, texte vert foncé, titre en capitales espacées.
  Widget _sable() {
    const ink = Color(0xFF0B3D2A);
    final title = content.isVerse ? 'ALLAH ﷻ A DIT' : content.label.toUpperCase();
    return Container(
      color: const Color(0xFFEAD9B5),
      padding: EdgeInsets.fromLTRB(90 * u, 100 * u, 90 * u, 64 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, textAlign: TextAlign.center, style: _s(34, ink, w: FontWeight.w700, ls: 6, f: _serif)),
        SizedBox(height: 22 * u),
        Center(child: Container(width: 120 * u, height: 4 * u, color: ink)),
        SizedBox(height: 40 * u),
        Expanded(
          child: _texts(
            ar: 82,
            tr: 54,
            italic: false,
            trWeight: FontWeight.w700,
            arWeight: FontWeight.w700,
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
      padding: EdgeInsets.all(30 * u),
      child: Container(
        // double filet doré
        padding: EdgeInsets.all(8 * u),
        decoration: BoxDecoration(border: Border.all(color: _gold, width: 4 * u)),
        child: Container(
          decoration: BoxDecoration(border: Border.all(color: _gold, width: 1.5 * u)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(70 * u, 70 * u, 70 * u, 40 * u),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: _s(40, _green, w: FontWeight.w700, f: _serif)),
                  SizedBox(height: 34 * u),
                  Expanded(
                    child: _texts(
                      ar: 82,
                      tr: 54,
                      italic: false,
                      trWeight: FontWeight.w700,
                      arWeight: FontWeight.w700,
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

  Widget _classique() => Container(
        color: const Color(0xFFFBF8F1),
        padding: EdgeInsets.all(56 * u),
        child: Container(
          padding: EdgeInsets.all(10 * u),
          decoration: BoxDecoration(
            border: Border.all(color: _accent, width: 3 * u),
            borderRadius: BorderRadius.circular(28 * u),
          ),
          child: Container(
            // filet doré intérieur
            padding: EdgeInsets.fromLTRB(62 * u, 54 * u, 62 * u, 38 * u),
            decoration: BoxDecoration(
              border: Border.all(color: _gold.withValues(alpha: 0.75), width: 1.5 * u),
              borderRadius: BorderRadius.circular(20 * u),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Text('◆  ', style: _s(20, _gold)),
                Text(content.label.toUpperCase(), style: _s(25, _accent, w: FontWeight.w700, ls: 4)),
                const Spacer(),
                Text(content.refShort, style: _s(25, const Color(0xFF8A7A55))),
              ]),
              SizedBox(height: 32 * u),
              Expanded(
                child: _texts(
                  ar: 66,
                  tr: 38,
                  arColor: const Color(0xFF1E2A24),
                  trColor: const Color(0xFF3A4A40),
                  divider: _ornament(_gold),
                  after: Text(content.refLong,
                      textAlign: TextAlign.center, style: _s(25, const Color(0xFF8A7A55))),
                ),
              ),
              SizedBox(height: 28 * u),
              _footer(name: _green, muted: const Color(0xFF6B6B5C), line: const Color(0xFFE6DCC4)),
            ]),
          ),
        ),
      );

  Widget _nuit() {
    const gold = Color(0xFFD4AF5A);
    final bg = content.isVerse ? const Color(0xFF0B3B26) : Color.lerp(_accent, Colors.black, 0.45)!;
    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: bg)),
      _stars(const Color(0xFFE8D3A6).withValues(alpha: 0.10), scale: 3),
      Positioned.fill(
        child: Container(
          margin: EdgeInsets.all(34 * u),
          decoration: BoxDecoration(
            border: Border.all(color: gold.withValues(alpha: 0.75), width: 2 * u),
            borderRadius: BorderRadius.circular(24 * u),
          ),
        ),
      ),
      Padding(
      padding: EdgeInsets.fromLTRB(88 * u, 88 * u, 88 * u, 60 * u),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 56 * u,
              height: 56 * u,
              decoration: BoxDecoration(border: Border.all(color: gold, width: 2 * u)),
            ),
          ),
        ),
        SizedBox(height: 30 * u),
        Text(content.label.toUpperCase(),
            textAlign: TextAlign.center, style: _s(26, gold, w: FontWeight.w600, ls: 5)),
        SizedBox(height: 36 * u),
        Expanded(
          child: _texts(
            ar: 70,
            tr: 38,
            italic: false,
            arColor: const Color(0xFFF4E9CF),
            trColor: const Color(0xFFD9E5DC),
            divider: _ornament(gold, width: 60),
            after: Text(content.refShort, textAlign: TextAlign.center, style: _s(28, gold, w: FontWeight.w600)),
            gap: 44,
          ),
        ),
        SizedBox(height: 32 * u),
        Container(
          padding: EdgeInsets.only(top: 26 * u),
          decoration: BoxDecoration(
              border: Border(top: BorderSide(color: gold.withValues(alpha: 0.45), width: 1.5 * u))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _logoBox(60),
            SizedBox(width: 16 * u),
            Text('eKitabay', style: _s(28, const Color(0xFFF4E9CF), w: FontWeight.w700)),
            Flexible(child: Text('  ·  $kAppLinkLabel', style: _s(22, const Color(0xFFA9C2B2)))),
          ]),
        ),
      ]),
      ),
    ]);
  }

  Widget _carte() {
    final accent = _accent;
    return Container(
      color: const Color(0xFFF6EFE3),
      padding: EdgeInsets.all(60 * u),
      child: Container(
        padding: EdgeInsets.fromLTRB(68 * u, 64 * u, 68 * u, 48 * u),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF8),
          borderRadius: BorderRadius.circular(32 * u),
          border: Border.all(color: const Color(0xFFD9C08A), width: 2 * u),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 20 * u, vertical: 9 * u),
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(40 * u)),
              child: Text(content.label.toUpperCase(), style: _s(23, Colors.white, w: FontWeight.w700, ls: 3)),
            ),
            SizedBox(width: 16 * u),
            Expanded(child: Text(content.refShort, style: _s(23, const Color(0xFF8A6A45)))),
          ]),
          SizedBox(height: 20 * u),
          Text('“', style: TextStyle(fontFamily: _serif, fontSize: 130 * u, height: 0.8, color: const Color(0xFFE2CFA9))),
          Expanded(
            child: _texts(
              ar: 58,
              tr: 42,
              italic: false,
              arColor: const Color(0xFF3B2A16),
              trColor: const Color(0xFF2E2418),
              arAlign: TextAlign.right,
              trAlign: TextAlign.left,
              after: Text(content.refLong, style: _s(25, const Color(0xFF8A6A45))),
              gap: 36,
            ),
          ),
          SizedBox(height: 28 * u),
          _footer(name: _green, muted: const Color(0xFF6B5B45), line: const Color(0xFFEFE3CC), logo: 72),
        ]),
      ),
    );
  }

  Widget _story() => Container(
        color: const Color(0xFFFBF8F1),
        padding: EdgeInsets.fromLTRB(96 * u, 180 * u, 96 * u, 160 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: _logoBox(120)),
          SizedBox(height: 22 * u),
          Text(content.label.toUpperCase(),
              textAlign: TextAlign.center, style: _s(30, _accent, w: FontWeight.w700, ls: 6)),
          SizedBox(height: 14 * u),
          Center(child: _ornament(_gold, width: 90)),
          SizedBox(height: 50 * u),
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(vertical: 50 * u),
              decoration: BoxDecoration(
                border: Border.symmetric(horizontal: BorderSide(color: _gold, width: 3 * u)),
              ),
              child: _texts(
                ar: 82,
                tr: 46,
                arColor: const Color(0xFF1E2A24),
                trColor: const Color(0xFF3A4A40),
                after: Text(content.refShort,
                    textAlign: TextAlign.center, style: _s(32, const Color(0xFF8A7A55), w: FontWeight.w600)),
                divider: _ornament(_gold, width: 50),
                gap: 50,
              ),
            ),
          ),
          SizedBox(height: 50 * u),
          Text('eKitabay', textAlign: TextAlign.center, style: _s(38, _green, w: FontWeight.w700)),
          Text('Lire, comprendre et mémoriser le Coran',
              textAlign: TextAlign.center, style: _s(27, const Color(0xFF6B6B5C))),
          Text(kAppLinkLabel, textAlign: TextAlign.center, style: _s(25, const Color(0xFF6B6B5C))),
        ]),
      );

  Widget _carre() => Container(
        color: Colors.white,
        padding: EdgeInsets.fromLTRB(90 * u, 80 * u, 90 * u, 60 * u),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
                width: 12 * u,
                height: 12 * u,
                decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(6 * u))),
            SizedBox(width: 14 * u),
            Expanded(child: Text(content.refShort, style: _s(24, _accent, w: FontWeight.w600))),
          ]),
          SizedBox(height: 30 * u),
          Expanded(
            child: _texts(
              ar: 64,
              tr: 50,
              italic: false,
              trWeight: FontWeight.w600,
              arColor: const Color(0xFF111A15),
              trColor: const Color(0xFF111A15),
              arAlign: TextAlign.right,
              trAlign: TextAlign.left,
              gap: 36,
            ),
          ),
          SizedBox(height: 26 * u),
          Container(height: 2 * u, color: _gold.withValues(alpha: 0.5)),
          SizedBox(height: 22 * u),
          Row(children: [
            _logoBox(54),
            SizedBox(width: 14 * u),
            Text('eKitabay', style: _s(26, const Color(0xFF111A15), w: FontWeight.w700)),
            const Spacer(),
            Text(kAppLinkLabel, style: _s(21, const Color(0xFF6B6F6A))),
          ]),
        ]),
      );

  Widget _bandeau() => Container(
        color: Colors.white,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Stack(children: [
            Positioned.fill(child: ColoredBox(color: _accent)),
            _stars(const Color(0xFFE8D3A6).withValues(alpha: 0.18), scale: 3),
            Container(
            padding: EdgeInsets.fromLTRB(80 * u, 60 * u, 80 * u, 52 * u),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    content.surahNumber != null
                        ? 'SOURATE ${content.surahNumber} · VERSET ${content.ayah}'
                        : content.label.toUpperCase(),
                    style: _s(23, const Color(0xFFCFE3D6), w: FontWeight.w600, ls: 4),
                  ),
                  SizedBox(height: 6 * u),
                  Text(content.surahName ?? content.refShort,
                      style: _s(54, Colors.white, w: FontWeight.w700)),
                ]),
              ),
              if (content.surahArabic != null)
                Text(content.surahArabic!,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 64 * u, color: const Color(0xFFE9CF8E))),
            ]),
          ),
          ]),
          Container(height: 10 * u, color: const Color(0xFFC9A65A)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(80 * u, 56 * u, 80 * u, 36 * u),
              child: _texts(
                ar: 64,
                tr: 38,
                italic: false,
                arColor: const Color(0xFF1E2A24),
                trColor: const Color(0xFF3A4A40),
                gap: 44,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(80 * u, 0, 80 * u, 46 * u),
            child: _footer(name: _green, muted: const Color(0xFF6B6B5C), line: const Color(0xFFEEE8DA), logo: 64),
          ),
        ]),
      );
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
  final TextAlign arAlign, trAlign;
  final Widget? divider;
  final Widget? after;
  final ValueChanged<bool>? onFit;

  TextStyle _ar(double s) =>
      TextStyle(fontFamily: 'UthmanicHafs', fontSize: s, height: 1.85, color: arColor, fontWeight: arWeight);
  TextStyle _tr(double s) => TextStyle(
      fontFamily: 'serif',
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
