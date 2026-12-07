import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/share/share_content.dart';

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

/// Nouveautés de la version [kAppVersion].
const _news = [
  'Invocations : traduction française, phonétique et audio',
  'Nouveaux livres : Les conditions de la prière, Les conditions de l\'Islam',
  'Images et vidéos de partage plus nettes',
  'Rappels plus fiables',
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

    Widget line(String text, {required bool check}) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(check ? Icons.check_circle_rounded : Icons.auto_awesome_rounded,
                    size: 13, color: _gold),
              ),
              const SizedBox(width: 7),
              Expanded(child: Text(text, style: t(11.2))),
            ],
          ),
        );

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Container(
        width: width,
        height: height,
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_green, _greenDark],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset('assets/branding/ekitabay_logo_1024.png', width: 52, height: 52),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('eKitabay', style: t(26, w: FontWeight.w800, h: 1.1)),
                      Text(kAppTagline, style: t(11.5, color: _gold, w: FontWeight.w600)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    border: Border.all(color: _gold),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('v$kAppVersion', style: t(10, color: _gold, w: FontWeight.w700)),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text('Pourquoi eKitabay ?', style: t(15, w: FontWeight.w700)),
            const SizedBox(height: 10),
            for (final a in _advantages) line(a, check: true),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Nouveautés de la version $kAppVersion', style: t(12.5, w: FontWeight.w700, color: _gold)),
                  const SizedBox(height: 8),
                  for (final n in _news) line(n, check: false),
                ],
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  Text('Téléchargez gratuitement (Android)',
                      style: t(13, color: _greenDark, w: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(kAppLinkLabel, style: t(11, color: _greenDark, w: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text('Celui qui guide vers un bien a la même récompense que celui qui le fait.',
                textAlign: TextAlign.center, style: t(9.5, color: Colors.white70, h: 1.35)),
          ],
        ),
      ),
    );
  }
}
