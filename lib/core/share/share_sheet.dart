import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'share_card.dart';
import 'share_content.dart';

const _green = Color(0xFF006437);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5F5A50);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Feuille de partage : en texte ou en image (choix du modèle), avec ou sans
/// traduction. La signature eKitabay est toujours ajoutée.
Future<void> showShareSheet(BuildContext context, ShareContent content) async {
  await precacheImage(const AssetImage('assets/branding/ekitabay_logo_1024.png'), context);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFFFBF8F1),
    showDragHandle: true,
    builder: (_) => _ShareSheet(content: content),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.content});
  final ShareContent content;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _cardKey = GlobalKey();
  bool _image = true;
  late ShareTemplate _template = ShareTemplate.forContent(widget.content).first;
  late bool _withTranslation = widget.content.translation.isNotEmpty;
  bool _fits = true;
  bool _busy = false;

  Future<void> _share() async {
    final c = widget.content;
    if (!_image) {
      await SharePlus.instance.share(ShareParams(text: c.asText(withTranslation: _withTranslation), subject: c.refShort));
      if (mounted) Navigator.pop(context);
      return;
    }
    setState(() => _busy = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1 / ShareCard.u);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final slug = c.refShort.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-').toLowerCase();
      final file = File('${dir.path}/ekitabay-$slug.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        // texte d'accompagnement : la signature, avec le lien
        text: 'Partagé avec eKitabay · $kAppTagline\n$kAppLink',
        subject: c.refShort,
      ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Partage : $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Création de l\'image impossible.', style: _latin)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.content;
    final templates = ShareTemplate.forContent(c);
    final screenH = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Partager · ${c.refShort}',
              style: _latin.copyWith(fontSize: 18, fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: _green,
              selectedForegroundColor: Colors.white,
            ),
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.notes_rounded), label: Text('Texte', style: _latin)),
              ButtonSegment(value: true, icon: Icon(Icons.image_outlined), label: Text('Image', style: _latin)),
            ],
            selected: {_image},
            onSelectionChanged: (s) => setState(() => _image = s.first),
          ),
          const SizedBox(height: 14),
          if (_image) ...[
            // Aperçu : la carte réelle, réduite à l'écran.
            SizedBox(
              height: math.min(screenH * 0.42, 380),
              child: FittedBox(
                child: DecoratedBox(
                  decoration: BoxDecoration(boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3)),
                  ]),
                  child: RepaintBoundary(
                    key: _cardKey,
                    child: ShareCard(
                      content: c,
                      template: _template,
                      withTranslation: _withTranslation,
                      onFit: (f) {
                        if (mounted && f != _fits) setState(() => _fits = f);
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in templates)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(t.label,
                          style: _latin.copyWith(color: t == _template ? Colors.white : _ink, fontSize: 13)),
                      selected: t == _template,
                      selectedColor: _green,
                      showCheckmark: false,
                      onSelected: (_) => setState(() {
                        _template = t;
                        _fits = true;
                      }),
                    ),
                  ),
              ]),
            ),
            if (!_fits)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'Texte très long : il a été réduit au maximum. Pour une image plus lisible, '
                  'choisissez « Statut (9:16) » ou retirez la traduction.',
                  style: _latin.copyWith(fontSize: 12.5, color: const Color(0xFF9A5B12), height: 1.35),
                ),
              ),
          ] else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Text(c.asText(withTranslation: _withTranslation),
                  maxLines: 14, overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 13.5, color: _ink, height: 1.4)),
            ),
          if (c.translation.isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _withTranslation,
              activeColor: _green,
              title: const Text('Avec la traduction', style: _latin),
              onChanged: (v) => setState(() {
                _withTranslation = v;
                _fits = true;
              }),
            ),
          Row(children: [
            const Icon(Icons.verified_outlined, size: 18, color: _muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text('La signature eKitabay (nom, logo et lien) est ajoutée.',
                  style: _latin.copyWith(fontSize: 12, color: _muted)),
            ),
          ]),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _green, minimumSize: const Size.fromHeight(50)),
            onPressed: _busy ? null : _share,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.share_rounded),
            label: Text(_image ? 'Partager l\'image' : 'Partager le texte', style: _latin),
          ),
        ]),
      ),
    );
  }
}
