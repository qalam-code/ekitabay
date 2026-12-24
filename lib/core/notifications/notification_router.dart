import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/adhkar/presentation/adhkar_provider.dart';
import '../../features/adhkar/presentation/pages/adhkar_category_page.dart';
import '../../features/hadith/data/hadeethenc_repository.dart';
import '../../features/hadith/data/hadith_repository.dart';
import '../../features/hadith/presentation/pages/hadeethenc_pages.dart';
import '../../features/hadith/presentation/pages/hadith_page.dart';
import '../../features/mushaf/data/mushaf_repository.dart';
import '../../features/mushaf_audio/data/audio_download_manager.dart';
import '../../features/review/review_page.dart';
import '../../features/home/verse_of_day_page.dart';
import '../../features/mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../features/wird/data/wird.dart';
import '../../features/wird/presentation/pages/wird_pages.dart';
import '../../injection_container.dart';
import '../../features/translation/data/translation_repository.dart';
import '../share/share_builders.dart';
import '../share/share_content.dart';
import '../share/share_sheet.dart';
import '../resume/resume_restore.dart';
import 'daily_content_page.dart';
import 'notification_service.dart';

/// Placé autour de l'accueil (Mushaf chargé) : reprogramme les rappels à
/// chaque ouverture et ouvre le contenu d'une notification touchée.
class NotificationRouter extends StatefulWidget {
  const NotificationRouter({super.key, required this.child});
  final Widget child;

  @override
  State<NotificationRouter> createState() => _NotificationRouterState();
}

class _NotificationRouterState extends State<NotificationRouter> {
  final _service = sl<NotificationService>();

  @override
  void initState() {
    super.initState();
    _service.pendingPayload.addListener(_open);
    _service.remindersWiped.addListener(_warnWiped);
    // Libellé des versets dans les wirds (« Al-Baqara 2:255 »).
    Wird.describeSerial = (serial) {
      final r = sl<MushafRepository>().refOf(serial);
      return '${r.surah.englishName} ${r.surah.number}:${r.ayah}';
    };
    // Anciens wirds de mémorisation (sourate + versets) : point de départ.
    sl<WirdProvider>().migrate((surah, ayah) => sl<MushafRepository>().surahs[surah - 1].firstSerial + ayah - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Application fermée par le téléphone : on rouvre l'écran où l'on était
      // (sauf si on arrive par une notification, qui a sa propre page).
      if (_service.pendingPayload.value == null && mounted) {
        await restoreLastScreens(Navigator.of(context));
      }
      await _askOnce();
      unawaited(_service.reschedule());
      _open();
    });
  }

  static Future<File> _askedFile() async =>
      File('${(await getApplicationSupportDirectory()).path}/asked_on_this_phone.txt');

  static Future<bool> _askedHere(String what) async {
    try {
      final f = await _askedFile();
      return await f.exists() && (await f.readAsLines()).contains(what);
    } catch (_) {
      return false;
    }
  }

  static Future<void> _markAsked(String what) async {
    try {
      final f = await _askedFile();
      await f.writeAsString('$what\n', mode: FileMode.append);
    } catch (_) {}
  }

  /// Les rappels quotidiens sont actifs par défaut : on demande l'autorisation
  /// d'afficher des notifications une seule fois, au premier accueil.
  Future<void> _askOnce() async {
    final prefs = await SharedPreferences.getInstance();
    // Demandes faites sur CE téléphone : notées dans un fichier, car les
    // préférences peuvent revenir d'une sauvegarde faite sur un autre.
    if (!await _askedHere('notifications')) {
      await _markAsked('notifications');
      await prefs.setBool('notifications_asked_v1', true);
      await _service.requestPermission();
    }
    // Aussi pour ceux qui ont déjà l'application (demande ajoutée en 1.1.0).
    await _askBackground(prefs);
  }

  /// Une seule fois : sans cela, beaucoup de téléphones coupent les rappels
  /// dès que l'application est fermée.
  Future<void> _askBackground(SharedPreferences prefs) async {
    if (await _askedHere('background')) return;
    if (!await _service.backgroundRestricted() || !mounted) return;
    await _markAsked('background');
    await prefs.setBool('background_asked_v1', true);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rappels application fermée'),
        content: const Text(
            'Pour recevoir le verset du jour, le hadith du jour, les adhkâr et vos wirds '
            'même quand eKitabay est fermée, autorisez-la à ne pas être limitée par '
            'l\'économie de batterie.\n\nVous retrouverez ce réglage dans Paramètres › Rappels quotidiens.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Autoriser')),
        ],
      ),
    );
    if (ok == true) await _service.allowBackground();
  }

  /// Le téléphone a effacé les rappels pendant que l'appli était fermée :
  /// ils viennent d'être reprogrammés, mais cela recommencera sans réglage.
  Future<void> _warnWiped() async {
    if (!_service.remindersWiped.value || !mounted) return;
    _service.remindersWiped.value = false;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rappels effacés par le téléphone'),
        content: const Text(
            'Quand eKitabay a été fermée, votre téléphone a supprimé les rappels programmés : '
            'c\'est pour cela qu\'ils ne sont pas arrivés. Ils viennent d\'être reprogrammés.\n\n'
            'Pour que cela ne se reproduise pas, autorisez le démarrage automatique, retirez la '
            'limite de batterie, et ne fermez pas eKitabay en la balayant des applications récentes '
            '(sur Tecno, Infinix, itel : verrouillez-la avec le cadenas).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Plus tard')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Régler')),
        ],
      ),
    );
    if (open == true && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RemindersSettingsPage()));
    }
  }

  @override
  void dispose() {
    _service.pendingPayload.removeListener(_open);
    _service.remindersWiped.removeListener(_warnWiped);
    super.dispose();
  }

  Future<void> _open() async {
    final payload = _service.pendingPayload.value;
    if (payload == null || !mounted) return;
    _service.pendingPayload.value = null;
    if (payload.startsWith('share|')) {
      await _share(payload.substring(6));
      return;
    }
    final parts = payload.split(':');
    final nav = Navigator.of(context);
    try {
      switch (parts.first) {
        case 'verse':
          // Même page que la carte de l'accueil : écoute, explication
          // abrégée, tafsir et partage (et le Mushaf en un geste).
          await nav.push(MaterialPageRoute(builder: (_) => VerseOfDayPage(serial: int.parse(parts[1]))));
        case 'adhkar':
          final adhkar = sl<AdhkarProvider>();
          if (adhkar.categories == null) unawaited(adhkar.load());
          await nav.push(MaterialPageRoute(
              builder: (_) => AdhkarCategoryPage(categoryId: int.parse(parts[1]))));
        case 'hecday':
          final d = await _hecDay(parts[1]);
          if (!mounted || d == null) return;
          await nav.push(MaterialPageRoute(
              builder: (ctx) => DailyContentPage(
                    content: hecShareContent(d.hadith, label: 'Hadith du jour'),
                    color: const Color(0xFF1F4E79),
                    openLabel: 'Lire l\'explication',
                    onOpen: () => Navigator.of(ctx).pushReplacement(MaterialPageRoute(
                        builder: (_) => HecHadithPage(
                              items: [HecItem(d.hadith.id, d.hadith.title)],
                              index: 0,
                              title: d.theme,
                              categoryIds: [d.themeId],
                            ))),
                  )));
        case 'hadith':
          final book = await sl<HadithRepository>().book(HadithRepository.byId(parts[1]), 'fr');
          final list = book.hadiths.where((h) => h.translation.isNotEmpty).toList();
          if (!mounted || list.isEmpty) return;
          final i = int.parse(parts[2]).clamp(0, list.length - 1);
          final c = HadithRepository.byId(parts[1]);
          await nav.push(MaterialPageRoute(
              builder: (ctx) => DailyContentPage(
                    content: hadithShareContent(c, list[i], label: 'Hadith du jour'),
                    color: const Color(0xFF8A4B12),
                    openLabel: 'Lire dans le recueil',
                    onOpen: () => Navigator.of(ctx).pushReplacement(
                        MaterialPageRoute(builder: (_) => HadithPage(hadiths: list, initialIndex: i))),
                  )));
        case 'review':
          await nav.push(MaterialPageRoute(builder: (_) => const ReviewPage()));
        case 'dlcancel':
          sl<AudioDownloadManager>().cancelCurrent();
        case 'dlopen':
          final n = int.parse(parts[1]);
          final s = sl<MushafRepository>().surahs[n - 1];
          await nav.push(MaterialPageRoute(
              builder: (_) => MushafReaderPage(
                  initialPage: sl<MushafRepository>().pageOf(s.firstSerial), startSerial: s.firstSerial)));
        case 'wird':
          await nav.push(MaterialPageRoute(builder: (_) => WirdHomePage(highlight: parts.length > 1 ? parts[1] : null)));
      }
    } catch (e) {
      debugPrint('Notification : $e');
      // Contenu jamais téléchargé et pas de connexion : on le dit.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          duration: Duration(seconds: 6),
          content: Text(
              'Ce contenu n\'est pas encore sur le téléphone : connectez-vous à Internet '
              'puis touchez de nouveau la notification ou ouvrez le module.',
              style: TextStyle(fontFamily: 'Roboto')),
        ));
      }
    }
  }

  /// Le hadith expliqué du jour numéro [index] (celui de la notification).
  Future<HecDaily?> _hecDay(String index) async {
    final list = await HadeethEncRepository.instance.daily();
    if (list == null || list.isEmpty) return null;
    final d = list[(int.tryParse(index) ?? 0) % list.length];
    // gardé comme hadith ordinaire : l'explication s'ouvre hors ligne
    await HadeethEncRepository.instance.dailyFor(
        DateTime.utc(2024).add(Duration(days: int.tryParse(index) ?? 0)));
    return d;
  }

  /// « Partager » touché sur le verset ou le hadith du jour.
  Future<void> _share(String payload) async {
    try {
      final content = await _contentOf(payload);
      if (content != null && mounted) await showShareSheet(context, content);
    } catch (e) {
      debugPrint('Partage depuis la notification : $e');
    }
  }

  /// Le verset ou le hadith du jour d'une notification, prêt à partager.
  Future<ShareContent?> _contentOf(String payload) async {
    final parts = payload.split(':');
    try {
      ShareContent? content;
      if (parts.first == 'verse') {
        final serial = int.parse(parts[1]);
        final texts = sl<TranslationRepository>();
        final prefs = await SharedPreferences.getInstance();
        final edition = prefs.getString('translation_edition_v1') ?? TranslationRepository.defaultEdition.id;
        final arabic = await texts.isDownloaded(TranslationRepository.arabicEdition)
            ? (await texts.load(TranslationRepository.arabicEdition))[serial - 1]
            : '';
        final tr = await texts.isDownloaded(edition) ? (await texts.load(edition))[serial - 1] : '';
        content = verseShareContent(sl<MushafRepository>().refOf(serial),
            arabic: arabic, translation: tr, label: 'Verset du jour');
      } else if (parts.first == 'hecday') {
        final d = await _hecDay(parts[1]);
        if (d != null) content = hecShareContent(d.hadith, label: 'Hadith du jour');
      } else if (parts.first == 'hadith') {
        final c = HadithRepository.byId(parts[1]);
        final list = (await sl<HadithRepository>().book(c, 'fr')).hadiths.where((h) => h.translation.isNotEmpty).toList();
        if (list.isEmpty) return null;
        content = hadithShareContent(c, list[int.parse(parts[2]).clamp(0, list.length - 1)], label: 'Hadith du jour');
      }
      return content;
    } catch (e) {
      debugPrint('Notification : $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
