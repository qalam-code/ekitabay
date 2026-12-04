import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/adhkar/presentation/adhkar_provider.dart';
import '../../features/adhkar/presentation/pages/adhkar_category_page.dart';
import '../../features/hadith/data/hadith_repository.dart';
import '../../features/hadith/presentation/pages/hadith_page.dart';
import '../../features/mushaf/data/mushaf_repository.dart';
import '../../features/mushaf/presentation/pages/mushaf_reader_page.dart';
import '../../features/wird/data/wird.dart';
import '../../features/wird/presentation/pages/wird_pages.dart';
import '../../injection_container.dart';
import '../../features/translation/data/translation_repository.dart';
import '../share/share_builders.dart';
import '../share/share_content.dart';
import '../share/share_sheet.dart';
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
    // Libellé des versets dans les wirds (« Al-Baqara 2:255 »).
    Wird.describeSerial = (serial) {
      final r = sl<MushafRepository>().refOf(serial);
      return '${r.surah.englishName} ${r.surah.number}:${r.ayah}';
    };
    // Anciens wirds de mémorisation (sourate + versets) : point de départ.
    sl<WirdProvider>().migrate((surah, ayah) => sl<MushafRepository>().surahs[surah - 1].firstSerial + ayah - 1);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _askOnce();
      unawaited(_service.reschedule());
      _open();
    });
  }

  /// Les rappels quotidiens sont actifs par défaut : on demande l'autorisation
  /// d'afficher des notifications une seule fois, au premier accueil.
  Future<void> _askOnce() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('notifications_asked_v1') ?? false) return;
    await prefs.setBool('notifications_asked_v1', true);
    await _service.requestPermission();
  }

  @override
  void dispose() {
    _service.pendingPayload.removeListener(_open);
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
          final serial = int.parse(parts[1]);
          final page = sl<MushafRepository>().pageOf(serial);
          await nav.push(MaterialPageRoute(
              builder: (_) => MushafReaderPage(initialPage: page, focusSerial: serial)));
        case 'adhkar':
          final adhkar = sl<AdhkarProvider>();
          if (adhkar.categories == null) unawaited(adhkar.load());
          await nav.push(MaterialPageRoute(
              builder: (_) => AdhkarCategoryPage(categoryId: int.parse(parts[1]))));
        case 'hadith':
          final book = await sl<HadithRepository>().book(HadithRepository.byId(parts[1]), 'fr');
          final list = book.hadiths.where((h) => h.translation.isNotEmpty).toList();
          if (!mounted || list.isEmpty) return;
          final i = int.parse(parts[2]).clamp(0, list.length - 1);
          await nav.push(MaterialPageRoute(builder: (_) => HadithPage(hadiths: list, initialIndex: i)));
        case 'wird':
          await nav.push(MaterialPageRoute(builder: (_) => WirdHomePage(highlight: parts.length > 1 ? parts[1] : null)));
      }
    } catch (e) {
      debugPrint('Notification : $e');
    }
  }

  /// « Partager » touché sur le verset ou le hadith du jour.
  Future<void> _share(String payload) async {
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
      } else if (parts.first == 'hadith') {
        final c = HadithRepository.byId(parts[1]);
        final list = (await sl<HadithRepository>().book(c, 'fr')).hadiths.where((h) => h.translation.isNotEmpty).toList();
        if (list.isEmpty) return;
        content = hadithShareContent(c, list[int.parse(parts[2]).clamp(0, list.length - 1)], label: 'Hadith du jour');
      }
      if (content != null && mounted) await showShareSheet(context, content);
    } catch (e) {
      debugPrint('Partage depuis la notification : $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
