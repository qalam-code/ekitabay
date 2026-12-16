import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// Éléments du design premium partagés par les modules : médaillons étoilés,
/// titres de section ornés, étiquettes et bandeaux à motif. Chaque module
/// garde sa couleur (celle du fond de son logo) ; l'or sert aux ornements.

/// Bandeau d'un module : sa couleur, le motif d'étoiles et un liseré doré.
class PremiumBannerDecoration extends Decoration {
  const PremiumBannerDecoration({required this.color, this.radius = 20});

  final Color color;
  final double radius;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _BannerPainter(this);
}

class _BannerPainter extends BoxPainter {
  _BannerPainter(this.d);
  final PremiumBannerDecoration d;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null) return;
    final rect = offset & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(d.radius));
    canvas.drawRRect(rrect, Paint()..color = P.moduleBar(d.color));
    canvas.save();
    canvas.clipRRect(rrect);
    paintStars(canvas, rect, const Color(0xFFE8D3A6).withValues(alpha: P.dark ? 0.16 : 0.24));
    canvas.restore();
    canvas.drawRRect(
        rrect.deflate(0.4),
        Paint()
          ..color = P.gold.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8);
  }
}

/// Motif d'étoiles à huit branches sur [rect].
void paintStars(Canvas canvas, Rect rect, Color color) {
  const step = 26.0;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7;
  for (var y = rect.top; y < rect.bottom + step; y += step) {
    for (var x = rect.left; x < rect.right + step; x += step) {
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

/// Médaillon étoilé (étoile à huit branches) portant un numéro.
/// [done] : leçon validée (coche) ; [active] false : pas encore commencé (gris).
class StarMedal extends StatelessWidget {
  const StarMedal({
    super.key,
    required this.label,
    required this.color,
    this.done = false,
    this.active = true,
    this.size = 38,
    this.gold = false,
  });

  final String label;
  final Color color;
  final bool done;
  final bool active;
  final double size;

  /// Médaillon doré (sur un bandeau de couleur) : numéro dans la couleur du module.
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final fill = gold
        ? const Color(0xFFE8C46A)
        : active || done
            ? P.moduleBar(color)
            : P.muted.withValues(alpha: 0.35);
    final fg = gold ? P.moduleBar(color) : Colors.white;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MedalPainter(fill, P.gold),
        child: Center(
          child: done
              ? Icon(Icons.check_rounded, color: fg, size: size * 0.45)
              : label.isEmpty
                  // sans numéro : un livre ouvert
                  ? Icon(Icons.auto_stories_rounded, color: fg, size: size * 0.4)
                  : Text(label,
                  style: TextStyle(
                      fontFamily: 'Roboto',
                      fontSize: label.length > 2 ? size * 0.26 : size * 0.32,
                      fontWeight: FontWeight.w800,
                      color: fg)),
        ),
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  _MedalPainter(this.fill, this.gold);
  final Color fill;
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final path = Path();
    // 16 sommets : pointes (rayon r) et creux (rayon 0.78 r).
    for (var k = 0; k < 16; k++) {
      final a = -math.pi / 2 + k * math.pi / 8;
      final rr = k.isEven ? r : r * 0.78;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
        path,
        Paint()
          ..color = gold.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.fill != fill || old.gold != gold;
}

/// Titre de section orné : « ◆ LEÇONS ——— » en or.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.padding = EdgeInsets.zero});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final gold = P.dark ? P.gold : const Color(0xFF9A7B3C);
    return Padding(
      padding: padding,
      child: Row(children: [
        Text('◆ ', style: TextStyle(fontSize: 10, color: P.gold)),
        Flexible(
          child: Text(text,
              style: TextStyle(
                  fontFamily: 'Roboto', fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: gold)),
        ),
        const SizedBox(width: 8),
        Expanded(child: Container(height: 1, color: P.goldLine)),
      ]),
    );
  }
}

/// Petite étiquette d'avancement (« Lu », « Validée »…).
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: P.dark ? const Color(0xFF163126) : const Color(0xFFE8F1EA),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: P.dark ? const Color(0xFF8FD0AE) : const Color(0xFF2E6B45))),
      );
}

/// Forme des cartes : coins arrondis et liseré doré fin.
ShapeBorder premiumCardShape([double radius = 16]) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: P.goldLine, width: 0.8),
    );


/// Bandeau d'ouverture d'une page de lecture, dans la continuité de la barre
/// du module : médaillon doré, surtitre « ◆ … » et titre (et titre arabe).
/// Laisser [overlap] de place en bas pour une carte qui chevauche.
class PremiumHero extends StatelessWidget {
  const PremiumHero({
    super.key,
    required this.color,
    required this.medal,
    required this.kicker,
    required this.title,
    this.arabic,
    this.overlap = 40,
  });

  final Color color;
  final String medal;
  final String kicker;
  final String title;
  final String? arabic;
  final double overlap;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: P.moduleBar(color),
      child: Stack(children: [
        const Positioned.fill(child: StarPattern()),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 14 + overlap),
          child: Row(children: [
            StarMedal(label: medal, color: color, gold: true, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Toujours sur une ligne : rétréci au besoin plutôt que coupé
                // (« CHAPITRE 1 SUR 1 » ne doit pas passer à la ligne).
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('◆ ${kicker.toUpperCase()}',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        color: Color(0xFFE8D3A6))),
                ),
                const SizedBox(height: 2),
                Text(title,
                    style: TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 17,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                        color: P.onBar)),
              ]),
            ),
            if (arabic != null && arabic!.isNotEmpty) ...[
              const SizedBox(width: 10),
              Flexible(
                child: Text(arabic!,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 20, height: 1.5, color: Color(0xFFF3E3B5))),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// Carte qui chevauche le bas d'un [PremiumHero].
class OverlapCard extends StatelessWidget {
  const OverlapCard({super.key, required this.child, this.overlap = 40, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final double overlap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(0, -overlap),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          padding: padding,
          decoration: BoxDecoration(
            color: P.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: P.goldLine, width: 0.8),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: P.dark ? 0.3 : 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: child,
        ),
      );
}

/// Ornement ── ❖ ── centré.
class Ornament extends StatelessWidget {
  const Ornament({super.key});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 28, height: 1, color: P.gold),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('❖', style: TextStyle(fontSize: 12, color: P.gold)),
        ),
        Container(width: 28, height: 1, color: P.gold),
      ]);
}

/// Bouton doré des pages premium : dégradé or, icône, flèche.
class GoldButton extends StatelessWidget {
  const GoldButton({super.key, required this.label, required this.onTap, this.icon, this.arrow = true, this.height = 48});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool arrow;
  final double height;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0B3B26);
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF1D98F), Color(0xFFD9B36C), Color(0xFFB8965B)],
            ),
            border: Border.all(color: const Color(0xFFFFF1C9).withValues(alpha: 0.7), width: 0.8),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 2)),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: ink),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w700, color: ink)),
                ),
                if (arrow) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 18, color: ink),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Progression de lecture : filet doré et « 24 / 42 ».
class ReadingProgress extends StatelessWidget {
  const ReadingProgress({super.key, required this.index, required this.total, this.prefix = ''});
  final int index;
  final int total;
  final String prefix;

  @override
  Widget build(BuildContext context) => Row(children: [
        if (prefix.isNotEmpty) ...[
          Text(prefix, style: TextStyle(fontFamily: 'Roboto', fontSize: 11.5, color: P.muted)),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : (index + 1) / total,
              minHeight: 3,
              color: P.gold,
              backgroundColor: P.line,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('${index + 1} / $total', style: TextStyle(fontFamily: 'Roboto', fontSize: 11.5, color: P.muted)),
      ]);
}


/// Pastilles de choix : l'option choisie en or, les autres sur papier.
class GoldChoices<T> extends StatelessWidget {
  const GoldChoices({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final v in values)
          Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                gradient: v == selected
                    ? const LinearGradient(colors: [Color(0xFFF1D98F), Color(0xFFD9B36C), Color(0xFFB8965B)])
                    : null,
                color: v == selected ? null : P.card,
                border: v == selected ? null : Border.all(color: P.goldLine, width: 0.8),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: () => onSelected(v),
                // Pas d'« alignment » ici : il étirerait la pastille sur toute la largeur.
                child: Container(
                  constraints: const BoxConstraints(minWidth: 46, minHeight: 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(label(v),
                      style: TextStyle(
                          fontFamily: 'Roboto',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: v == selected ? const Color(0xFF0B3B26) : P.ink)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ]);
}

// --- Listes premium (marque-pages, surlignages, récitateurs, tafsirs) -------

/// Barre du haut des listes : couleur du module, motif d'étoiles, sans ombre,
/// pour se fondre dans le [PremiumHero] qui suit.
PreferredSizeWidget premiumAppBar(String title,
        {Color color = const Color(0xFF006437), List<Widget>? actions}) =>
    AppBar(
      flexibleSpace: const StarPattern(),
      backgroundColor: P.moduleBar(color),
      foregroundColor: P.onBar,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text(title, style: const TextStyle(fontFamily: 'Roboto')),
      actions: actions,
    );

/// Champ de recherche sans cadre, à poser dans une [OverlapCard].
class PremiumSearchField extends StatelessWidget {
  const PremiumSearchField({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: TextStyle(fontFamily: 'Roboto', fontSize: 15, color: P.ink),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontFamily: 'Roboto', color: P.muted),
          prefixIcon: Icon(Icons.search_rounded, color: P.gold),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
        ),
      );
}

/// Coche dorée (choisi) ou cercle discret.
class GoldCheck extends StatelessWidget {
  const GoldCheck(this.selected, {super.key});
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? P.gold : Colors.transparent,
          border: Border.all(color: selected ? P.gold : P.goldLine, width: 1.4),
        ),
        child: selected ? const Icon(Icons.check_rounded, size: 17, color: Color(0xFF0B3B26)) : null,
      );
}

/// Ligne de liste en carte : liseré doré, teinte verte quand elle est choisie.
class PremiumTile extends StatelessWidget {
  const PremiumTile({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.selected = false,
    this.onTap,
    this.margin = const EdgeInsets.fromLTRB(14, 0, 14, 8),
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Widget? trailing;
  final bool selected;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin,
        child: Material(
          color: selected ? (P.dark ? const Color(0xFF163126) : const Color(0xFFEAF2EC)) : P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: selected ? P.gold : P.goldLine, width: selected ? 1.3 : 0.8),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: 'Roboto', fontSize: 15, fontWeight: FontWeight.w700, color: P.ink)),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Roboto', fontSize: 12.5, color: P.muted)),
                    ],
                    if (subtitleWidget != null) ...[const SizedBox(height: 4), subtitleWidget!],
                  ]),
                ),
                if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              ]),
            ),
          ),
        ),
      );
}

/// Liste vide : médaillon, titre et explication.
class PremiumEmpty extends StatelessWidget {
  const PremiumEmpty({super.key, required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 36, 32, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: P.card,
              border: Border.all(color: P.gold, width: 1.2),
            ),
            child: Icon(icon, color: P.gold, size: 30),
          ),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Roboto', fontSize: 17, fontWeight: FontWeight.w700, color: P.ink)),
          const SizedBox(height: 6),
          Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Roboto', fontSize: 13.5, height: 1.45, color: P.muted)),
        ]),
      );
}

/// Bandeau [hero] (créé avec overlap: 24) et carte de recherche à cheval sur
/// son bas, sans espace vide en dessous.
class HeroSearch extends StatelessWidget {
  const HeroSearch({super.key, required this.hero, required this.search});
  final Widget hero;
  final Widget search;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Column(children: [hero, const SizedBox(height: 28)]),
        Positioned(
          left: 14,
          right: 14,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              color: P.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: P.goldLine, width: 0.8),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: P.dark ? 0.3 : 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 5)),
              ],
            ),
            child: search,
          ),
        ),
      ]);
}
