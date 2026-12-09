import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Apparence choisie dans les Paramètres.
enum Appearance { auto, light, dark }

/// Palette « premium » de l'application, en mode jour et en mode nuit :
/// vert émeraude, or mat, ivoire. Les écrans lisent leurs couleurs ici
/// (P.bg, P.ink…) ; au changement de mode, toute l'interface est redessinée.
class Palette extends ChangeNotifier with WidgetsBindingObserver {
  Palette._();
  static final instance = Palette._();

  static const _key = 'appearance_v1';

  Appearance _appearance = Appearance.auto;
  Appearance get appearance => _appearance;

  bool _dark = false;
  bool get isDark => _dark;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    _appearance = Appearance.values.firstWhere((a) => a.name == saved, orElse: () => Appearance.auto);
    WidgetsBinding.instance.addObserver(this);
    _resolve(notify: false);
  }

  Future<void> setAppearance(Appearance a) async {
    _appearance = a;
    _resolve();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, a.name);
  }

  @override
  void didChangePlatformBrightness() => _resolve();

  void _resolve({bool notify = true}) {
    final system = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    final dark = switch (_appearance) {
      Appearance.auto => system,
      Appearance.light => false,
      Appearance.dark => true,
    };
    if (dark == _dark && notify) return;
    _dark = dark;
    if (notify) notifyListeners();
  }
}

/// Couleurs du mode en cours.
abstract final class P {
  static bool get dark => Palette.instance.isDark;

  // Fonds
  static Color get bg => dark ? const Color(0xFF0E1613) : const Color(0xFFF6F1E6); // ivoire / vert nuit
  static Color get card => dark ? const Color(0xFF16221D) : const Color(0xFFFFFDF8); // papier / ardoise
  static Color get soft => dark ? const Color(0xFF1C2A24) : const Color(0xFFF1E8D3);

  // Barres (en-têtes)
  static Color get bar => dark ? const Color(0xFF07291C) : const Color(0xFF0B3D2A); // émeraude
  static Color get onBar => const Color(0xFFF4EAD2);

  // Textes
  static Color get ink => dark ? const Color(0xFFE9E2D0) : const Color(0xFF1C2620);
  static Color get arabic => dark ? const Color(0xFFF1E8D2) : Colors.black;
  static Color get muted => dark ? const Color(0xFFA9B3AC) : const Color(0xFF5B6660);

  // Ornements
  static Color get gold => dark ? const Color(0xFFD4B26A) : const Color(0xFFC9A55C);
  static Color get line => dark ? const Color(0xFF2F3F36) : const Color(0xFFE2D6B9); // bordures des cartes
  static Color get goldLine => dark ? const Color(0xFF5E5232) : const Color(0xFFD9C597);

  /// Couleur d'un module (bleu des Uṣūl, rouge du tajwid…) : éclaircie la nuit
  /// pour rester lisible sur fond sombre.
  static Color tone(Color c) => dark ? Color.lerp(c, Colors.white, 0.45)! : c;

  /// Barre du haut d'un module : la couleur de fond de son logo (un peu
  /// assombrie la nuit).
  static Color moduleBar(Color c) => dark ? Color.lerp(c, Colors.black, 0.3)! : c;
}

/// Motif d'étoiles à huit branches, discret, pour les en-têtes.
class StarPattern extends StatelessWidget {
  const StarPattern({super.key});

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(painter: _StarPainter(P.gold.withValues(alpha: P.dark ? 0.16 : 0.22))));
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const step = 26.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = 0.0; x < size.width + step; x += step) {
        final c = Offset(x + step / 2, y + step / 2);
        const r = step * 0.42, i = step * 0.15;
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..lineTo(c.dx + i, c.dy - i)
          ..lineTo(c.dx + r, c.dy)
          ..lineTo(c.dx + i, c.dy + i)
          ..lineTo(c.dx, c.dy + r)
          ..lineTo(c.dx - i, c.dy + i)
          ..lineTo(c.dx - r, c.dy)
          ..lineTo(c.dx - i, c.dy - i)
          ..close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.color != color;
}

/// Redessine toute l'interface (après un changement de mode jour/nuit),
/// sans perdre les écrans ouverts.
void rebuildAll(BuildContext context) {
  void rebuild(Element el) {
    el.markNeedsBuild();
    el.visitChildren(rebuild);
  }

  (context as Element).visitChildren(rebuild);
}
