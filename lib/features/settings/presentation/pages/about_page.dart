import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/share/share_content.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _green = Color(0xFF006437);
const _greenDark = Color(0xFF00452A);
const _gold = Color(0xFFD9B36C);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Avantages présentés dans « À propos » et sur l'image de présentation.
const _advantages = [
  '100 % gratuit, sans publicité',
  'Hors ligne : le contenu téléchargé reste sur le téléphone',
  'Légère : on ne télécharge que ce dont on a besoin',
  'Coran : Mushaf, récitateurs avec suivi du verset, mémorisation et tajwîd',
  'Hadiths, fiqh, croyance (Uṣūl), langue arabe',
  'Rappels quotidiens et wird pour rester régulier',
  'Versets en image ou vidéo pour vos statuts',
];

/// Nouveautés en version courte pour l'image.
const _newsShort = [
  'Mushaf en texte net, lisible à toute taille',
  'Lecture du Coran et traduction redessinées',
  'Paramètres et partages plus clairs',
];

/// Nouveautés de la version [kAppVersion].
const _news = [
  'Mushaf en texte net, dessiné avec les polices du complexe du roi Fahd : téléchargé une seule fois, disponible hors ligne',
  'Lecture du Coran redessinée : feuille à cadre doré, cartouches de sourate, mode nuit',
  'Lecture avec traduction, lecteur et fenêtre du verset au nouveau design',
  'Livres et cours plus agréables à lire (arabe, français ou bilingue), paramètres réorganisés',
  'Partage des versets et hadiths en une seule langue, plus lisible en statut WhatsApp',
];

String get _message => [
      'Assalamu alaykum wa rahmatullah 🌙',
      '',
      '*eKitabay $kAppVersion* : $kAppTagline',
      '',
      '📱 *Pourquoi eKitabay ?*',
      for (final a in _advantages) '✅ $a',
      '',
      '✨ *Nouveautés*',
      for (final n in _news) '• $n',
      '',
      '📥 *Télécharger (Android)* :',
      kAppLink,
      '',
      'Celui qui guide vers un bien a la même récompense que celui qui le fait. Partagez 🤲',
    ].join('\n');

/// « À propos » : présentation de l'application, à partager en image
/// (format statut WhatsApp) ou en texte.
class AboutPage extends StatefulWidget {
  const AboutPage({super.key});

  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  final _cardKey = GlobalKey();
  bool _busy = false;

  static const _system = MethodChannel('ekitabay/system');

  /// Image 900 × 1600 (format statut, nette sur WhatsApp).
  Future<void> _shareImage() async {
    setState(() => _busy = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 900 / _PresentationCard.width);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final png = File('${dir.path}/ekitabay-presentation.png');
      await png.writeAsBytes(bytes!.buffer.asUint8List());
      var file = png;
      var mime = 'image/png';
      if (Platform.isAndroid) {
        try {
          final jpg = '${dir.path}/ekitabay-presentation.jpg';
          await _system.invokeMethod<String>('toJpeg', {'src': png.path, 'out': jpg, 'quality': 92});
          file = File(jpg);
          mime = 'image/jpeg';
        } catch (_) {/* on garde le PNG */}
      }
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: mime)],
        text: '📥 Télécharger eKitabay (gratuit) :\n$kAppLink',
        subject: 'eKitabay',
      ));
    } catch (e) {
      debugPrint('À propos : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Partage impossible.', style: _latin)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('À propos', style: _latin)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: FittedBox(
                child: RepaintBoundary(key: _cardKey, child: const _PresentationCard()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(50)),
            onPressed: _busy ? null : _shareImage,
            icon: _busy
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.image_rounded),
            label: const Text('Partager l\'image', style: _latin),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => SharePlus.instance.share(ShareParams(text: _message, subject: 'eKitabay')),
            icon: const Icon(Icons.chat_rounded),
            label: const Text('Partager le message (texte)', style: _latin),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(const ClipboardData(text: kAppLink));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lien de téléchargement copié', style: _latin)));
            },
            icon: const Icon(Icons.link_rounded),
            label: const Text('Copier le lien de téléchargement', style: _latin),
          ),
        ],
      ),
    );
  }
}

/// Image de présentation, dessinée en 360 × 640 (9:16) puis capturée en 900 × 1600.
class _PresentationCard extends StatelessWidget {
  const _PresentationCard();

  static const double width = 360;
  static const double height = 640;

  @override
  Widget build(BuildContext context) {
    TextStyle t(double size, {Color color = Colors.white, FontWeight w = FontWeight.w400, double h = 1.3}) =>
        _latin.copyWith(fontSize: size, color: color, fontWeight: w, height: h);

    Widget line(String text, {required bool check, Color color = Colors.white, double size = 15}) => Padding(
          padding: EdgeInsets.only(bottom: size < 15 ? 7 : 9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(check ? Icons.check_circle_rounded : Icons.auto_awesome_rounded,
                    size: size + 3, color: _gold),
              ),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(text,
                      style: t(size, color: color, w: size < 15 ? FontWeight.w500 : FontWeight.w600, h: size < 15 ? 1.2 : 1.25))),
            ],
          ),
        );

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
        decoration: const _StarredGradient(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _gold, width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/branding/ekitabay_logo_1024.png', width: 56, height: 56),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('eKitabay', style: t(30, w: FontWeight.w800, h: 1.1)),
                      Text(kAppTagline, style: t(13, color: _gold, w: FontWeight.w700)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    border: Border.all(color: _gold),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('v$kAppVersion', style: t(12, color: _gold, w: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Pourquoi eKitabay ?', style: t(20, w: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final a in _advantages) line(a, check: true, size: 13),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _gold.withValues(alpha: 0.6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Dernières nouveautés', style: t(16, w: FontWeight.w800, color: _gold)),
                  const SizedBox(height: 10),
                  for (final n in _newsShort) line(n, check: false),
                ],
              ),
            ),
            // Écart minimum avec le bouton, même quand la carte est pleine.
            const SizedBox(height: 14),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  Text('Téléchargez gratuitement',
                      style: t(18, color: _greenDark, w: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text('Android · lien ci-dessous', style: t(13, color: _greenDark, w: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text('Partagez : guider vers un bien,\nc\'est en avoir la récompense.',
                textAlign: TextAlign.center, style: t(12.5, color: Colors.white, w: FontWeight.w500, h: 1.35)),
          ],
        ),
      ),
    );
  }
}

/// Fond vert dégradé avec le motif d'étoiles de l'application.
class _StarredGradient extends Decoration {
  const _StarredGradient();
  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _StarredPainter();
}

class _StarredPainter extends BoxPainter {
  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration cfg) {
    final rect = offset & (cfg.size ?? Size.zero);
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_green, _greenDark],
          ).createShader(rect));
    canvas.save();
    canvas.clipRect(rect);
    paintStars(canvas, rect, const Color(0xFFE8D3A6).withValues(alpha: 0.12));
    canvas.restore();
  }
}
