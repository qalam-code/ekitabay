import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/share/share_builders.dart';
import '../../../../core/share/share_sheet.dart';

import '../../../../injection_container.dart';
import '../../../bookmarks/bookmarks_provider.dart';
import '../../../mushaf_audio/presentation/providers/mushaf_audio_provider.dart';
import '../../../tafsir/presentation/pages/tafsir_page.dart';
import '../../../tafsir/presentation/tafsir_provider.dart';
import '../../../translation/presentation/pages/translation_settings_page.dart';
import '../../../translation/presentation/providers/translation_provider.dart';
import '../../data/juz.dart';
import '../../data/models/mushaf_models.dart';
import '../../data/mushaf_repository.dart';
import '../providers/highlights_provider.dart';
import '../../../../core/share/share_content.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _latin = TextStyle(fontFamily: 'Roboto');
Color get _green => P.tone(const Color(0xFF006437));
Color get _ink => P.ink;
Color get _muted => P.muted;

/// Appui long sur un verset : légère vibration, puis sa fenêtre.
Future<void> openVerseSheet(BuildContext context, AyahRef ref) {
  HapticFeedback.lightImpact();
  return showHighlightPalette(context, ref);
}

/// Double-tap sur un verset : la récitation démarre à partir de ce verset.
void playFromVerse(BuildContext context, AyahRef ref) {
  HapticFeedback.selectionClick();
  context.read<MushafAudioProvider>().playFrom(ref.serial);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      duration: const Duration(milliseconds: 1500),
      content: Text('Lecture à partir de ${ref.surah.englishName}, verset ${ref.ayah}',
          style: _latin),
    ));
}

/// Fenêtre d'un verset : texte arabe et traduction, quatre actions
/// (écouter, signet, copier, partager), répétition et surlignage.
Future<void> showHighlightPalette(BuildContext context, AyahRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: P.bg,
    shape: RoundedRectangleBorder(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      side: BorderSide(color: P.gold, width: 1.2),
    ),
    builder: (ctx) => _VerseSheet(ref: ref),
  );
}

class _VerseSheet extends StatelessWidget {
  const _VerseSheet({required this.ref});
  final AyahRef ref;

  String _label() => '${ref.surah.englishName} ${ref.surah.number}:${ref.ayah}';

  /// Texte copié ou partagé : arabe, traduction, référence.
  String _shareText(TranslationProvider tr) {
    final parts = [
      if (tr.hasArabic) tr.arabicOf(ref.serial),
      if (tr.isReady) tr.translationOf(ref.serial),
      '— ${_label()}',
    ];
    return withSignature(parts.join('\n\n'));
  }

  Widget _texts(BuildContext context) {
    final tr = context.watch<TranslationProvider>();
    if (!tr.hasArabic) {
      return TextButton.icon(
        onPressed: tr.downloading != null ? null : tr.ensureArabic,
        icon: const Icon(Icons.download_rounded),
        label: Text(
            tr.downloading != null ? 'Téléchargement du texte…' : 'Afficher le texte du verset',
            style: _latin),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: P.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: P.goldLine, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${tr.arabicOf(ref.serial)} ${arabicDigits(ref.ayah)}',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: TextStyle(
                fontFamily: 'UthmanicHafs', fontSize: 23, height: 1.8, color: P.arabic),
          ),
          if (tr.isReady) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Expanded(child: Divider(height: 1, color: P.line)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text('❖', style: TextStyle(fontSize: 9, color: P.gold)),
                ),
                Expanded(child: Divider(height: 1, color: P.line)),
              ]),
            ),
            Text(tr.translationOf(ref.serial),
                style: _latin.copyWith(fontSize: 15, height: 1.5, color: P.ink)),
            const SizedBox(height: 6),
            Text(tr.editionId, style: _latin.copyWith(fontSize: 11, color: _muted)),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TranslationSettingsPage()),
                ),
                icon: const Icon(Icons.translate_rounded, size: 18),
                label: const Text('Ajouter une traduction…', style: _latin),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final highlights = context.watch<HighlightsProvider>();
    final current = highlights.colorOf(ref.serial);
    final bookmarks = context.watch<BookmarksProvider>();
    final page = sl<MushafRepository>().pageOf(ref.serial);
    final marked = bookmarks.isVerseBookmarked(ref.serial);

    void close() => Navigator.pop(context);
    void toast(String msg) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2), content: Text(msg, style: _latin)));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // En-tête : référence à gauche, nom arabe de la sourate à droite.
              Row(
                children: [
                  StarMedal(label: '${ref.ayah}', color: const Color(0xFF006437), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${ref.surah.englishName} · verset ${ref.ayah}',
                            style: _latin.copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
                        const SizedBox(height: 2),
                        Text('Page $page · Juz ${juzOfPage(page)}',
                            style: _latin.copyWith(fontSize: 12, color: _muted)),
                      ],
                    ),
                  ),
                  Text(ref.surah.name,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                          fontFamily: 'UthmanicHafs', fontSize: 22, color: _green)),
                ],
              ),
              const SizedBox(height: 14),
              _texts(context),
              const SizedBox(height: 10),

              // Explication du verset (tafsir choisi dans les paramètres).
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _green,
                    backgroundColor: P.card,
                    side: BorderSide(color: P.goldLine),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    final nav = Navigator.of(context);
                    close();
                    nav.push(MaterialPageRoute(
                        builder: (_) => TafsirPage(serial: ref.serial)));
                  },
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text('Tafsir · ${context.watch<TafsirProvider>().edition.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _latin.copyWith(fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(height: 14),

              // Quatre grandes actions.
              Row(
                children: [
                  _BigAction(
                    icon: Icons.play_arrow_rounded,
                    label: 'Écouter',
                    filled: true,
                    onTap: () {
                      context.read<MushafAudioProvider>().playFrom(ref.serial);
                      close();
                    },
                  ),
                  const SizedBox(width: 8),
                  _BigAction(
                    icon: marked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    label: 'Signet',
                    active: marked,
                    onTap: () async {
                      final added = await context
                          .read<BookmarksProvider>()
                          .toggleVerse(ref.serial, page);
                      toast(added
                          ? 'Signet posé sur ${_label()}'
                          : 'Signet retiré');
                    },
                  ),
                  const SizedBox(width: 8),
                  _BigAction(
                    icon: Icons.copy_rounded,
                    label: 'Copier',
                    onTap: () async {
                      final text = _shareText(context.read<TranslationProvider>());
                      await Clipboard.setData(ClipboardData(text: text));
                      HapticFeedback.selectionClick();
                      toast('Verset copié');
                    },
                  ),
                  const SizedBox(width: 8),
                  _BigAction(
                    icon: Icons.share_rounded,
                    label: 'Partager',
                    onTap: () async {
                      final tr = context.read<TranslationProvider>();
                      // L'arabe suffit pour l'image et la vidéo ; la traduction
                      // s'ajoute quand elle est téléchargée.
                      await tr.ensureArabic();
                      if (!context.mounted) return;
                      if (!tr.hasArabic) {
                        // Hors ligne et texte jamais téléchargé : partage simple.
                        SharePlus.instance.share(ShareParams(text: _shareText(tr), subject: _label()));
                        return;
                      }
                      showShareSheet(
                        context,
                        verseShareContent(ref,
                            arabic: tr.arabicOf(ref.serial),
                            translation: tr.isReady ? tr.translationOf(ref.serial) : ''),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Répéter le verset seul n fois (0 = sans fin).
              const SectionTitle('RÉPÉTER CE VERSET'),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final n in const [2, 3, 5, 10, 0]) ...[
                    if (n != 2) const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: _ink,
                            backgroundColor: P.card,
                            side: BorderSide(color: P.goldLine),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            context
                                .read<MushafAudioProvider>()
                                .playRange(ref.serial, ref.serial, repeat: n);
                            close();
                          },
                          child: Text(n == 0 ? '∞' : '×$n',
                              style: _latin.copyWith(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // Surlignage.
              const SectionTitle('SURLIGNER'),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final c in highlightPalette) ...[
                    _ColorDot(
                      color: c,
                      selected: current?.toARGB32() == c.toARGB32(),
                      onTap: () {
                        highlights.setColor(ref.serial, c);
                        close();
                      },
                    ),
                    const SizedBox(width: 10),
                  ],
                  const Spacer(),
                  if (current != null)
                    TextButton(
                      onPressed: () {
                        highlights.remove(ref.serial);
                        close();
                      },
                      style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFB3261E),
                          minimumSize: const Size(44, 44)),
                      child: Text('Effacer',
                          style: _latin.copyWith(fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grande action carrée (icône + libellé), facile à toucher.
class _BigAction extends StatelessWidget {
  const _BigAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? const Color(0xFF0B3B26) : (active ? _green : _ink);
    return Expanded(
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: filled
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF1D98F), Color(0xFFD9B36C), Color(0xFFB8965B)])
                : null,
            color: filled ? null : (active ? _green.withValues(alpha: P.dark ? 0.2 : 0.08) : P.card),
            border: filled ? null : Border.all(color: active ? _green : P.goldLine, width: 0.8),
          ),
          child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 24),
                const SizedBox(height: 4),
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _latin.copyWith(
                        fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 26,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? _ink : Colors.black12,
            width: selected ? 3 : 1,
          ),
        ),
        child: selected ? Icon(Icons.check, size: 20, color: _ink) : null,
      ),
    );
  }
}
