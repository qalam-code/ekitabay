import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:provider/provider.dart';

import '../../core/notifications/notification_service.dart';
import '../../injection_container.dart';
import '../mushaf/data/mushaf_repository.dart';
import '../translation/presentation/providers/translation_provider.dart';

import '../mushaf/presentation/pages/surah_list_page.dart';
import '../settings/presentation/pages/settings_page.dart';
import 'app_modules.dart';
import 'verse_of_day_page.dart';
import '../learning/learning_page.dart';
import '../review/review_page.dart';
import '../review/review_count.dart';
import '../hifz/presentation/hifz_provider.dart';
import '../../core/review/review_store.dart';
import '../hifz/data/review_schedule.dart';
import '../../core/widgets/premium_widgets.dart';
import '../../core/resume/resume_service.dart';
import '../../core/theme/palette.dart';

Color get _paper => P.bg;
Color get _ink => P.ink;
Color get _muted => P.muted;
const _latin = TextStyle(fontFamily: 'Roboto');

/// Accueil d'eKitabay : reprendre la lecture, puis les modules.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const _PremiumHeader(),
            const _VerseOfTheDay(),
            const ResumeCard(),
            const _LearningCard(),
            const _ReviewCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text('MODULES',
                  style: _latin.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: P.gold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.82,
                children: [for (final m in appModules) _ModuleTile(module: m)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.module});
  final AppModule module;

  @override
  Widget build(BuildContext context) {
    final m = module;
    return Material(
      color: P.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          if (m.available) {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (ctx) => ResumeMarker(kind: 'module', args: {'id': m.id}, child: m.builder!(ctx))));
          } else {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(
                    m.maintenance
                        ? 'Le module ${m.title} est en maintenance. Il revient bientôt, in shā\' Allāh.'
                        : 'Le module ${m.title} arrive bientôt, in shā\' Allāh.',
                    style: _latin),
              ));
          }
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: P.goldLine, width: 0.8),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Opacity(
                    opacity: m.available ? 1 : 0.55,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: P.gold, width: 1),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: Image.asset(m.icon, width: 60, height: 60),
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (!m.available)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: P.soft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(m.maintenance ? 'En maintenance' : 'Bientôt',
                          style: _latin.copyWith(
                              fontSize: 11, fontWeight: FontWeight.w600, color: _muted)),
                    ),
                ],
              ),
              const Spacer(),
              Text(m.arabic,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 18, color: m.color)),
              Text(m.title,
                  style: _latin.copyWith(
                      fontSize: 17, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(height: 2),
              Text(m.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _latin.copyWith(fontSize: 12, color: _muted, height: 1.3)),
            ],
          ),
        ),
      ),
    );
  }
}


/// En-tête : motif d'étoiles sur fond émeraude, logo, salutation, date
/// hégirienne et accès aux paramètres.
class _PremiumHeader extends StatelessWidget {
  const _PremiumHeader();

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFFF4EAD2);
    return Container(
      color: P.bar,
      child: Stack(children: [
        const Positioned.fill(child: StarPattern()),
        Padding(
          padding: EdgeInsets.fromLTRB(18, 14 + MediaQuery.paddingOf(context).top, 8, 30),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: P.gold, width: 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset('assets/branding/ekitabay_logo_1024.png',
                    width: 44, height: 44, filterQuality: FilterQuality.medium),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Assalāmu ʿalaykum',
                    style: _latin.copyWith(fontSize: 12, color: light.withValues(alpha: 0.75))),
                Text('eKitabay',
                    style: _latin.copyWith(fontSize: 24, fontWeight: FontWeight.w800, color: light)),
                Text(hijriToday(), style: _latin.copyWith(fontSize: 12, color: P.gold)),
              ]),
            ),
            IconButton(
              tooltip: 'Paramètres',
              icon: const Icon(Icons.settings_outlined, color: light),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SettingsPage(global: true))),
            ),
          ]),
        ),
      ]),
    );
  }
}

const _hijriMonths = [
  'Muḥarram', 'Ṣafar', 'Rabīʿ al-Awwal', 'Rabīʿ ath-Thānī', 'Jumādā al-Ūlā', 'Jumādā al-Ākhira',
  'Rajab', 'Shaʿbān', 'Ramaḍān', 'Shawwāl', 'Dhū al-Qaʿda', 'Dhū al-Ḥijja',
];
const _weekdays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

/// « Mercredi 18 Jumādā al-Ākhira 1448 » (calendrier Umm al-Qurā ; peut
/// différer d'un jour de l'observation locale du croissant).
String hijriToday() {
  final now = DateTime.now();
  final h = HijriCalendar.fromDate(now);
  return '${_weekdays[now.weekday - 1]} ${h.hDay} ${_hijriMonths[h.hMonth - 1]} ${h.hYear}';
}

/// Le verset du jour (le même que celui de la notification), en carte
/// posée à cheval sur l'en-tête. Touché : page du verset du jour
/// (écoute, explication, tafsir, partage).
class _VerseOfTheDay extends StatelessWidget {
  const _VerseOfTheDay();

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<TranslationProvider>();
    final repo = sl<MushafRepository>();
    final (surah, ayah) = dailyVerses[NotificationService.dayIndex(DateTime.now()) % dailyVerses.length];
    final s = repo.surahs[surah - 1];
    final serial = s.firstSerial + ayah - 1;
    final arabic = tr.hasArabic ? tr.arabicOf(serial) : '';
    final french = tr.showTranslation ? tr.translationOf(serial) : '';
    // Nouvelle installation : le texte arabe et la traduction ne sont pas
    // encore là (ou leur premier téléchargement a échoué) : on les prépare.
    if (arabic.isEmpty && tr.downloading == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => tr.prefetchDefault());
    }
    return Transform.translate(
      offset: const Offset(0, -18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: P.card,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => VerseOfDayPage(serial: serial))),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: P.goldLine, width: 0.8),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: P.soft, borderRadius: BorderRadius.circular(10)),
                    child: Text('Verset du jour',
                        style: _latin.copyWith(fontSize: 11, fontWeight: FontWeight.w500, color: P.gold)),
                  ),
                  const Spacer(),
                  Text('${s.englishName} $surah:$ayah', style: _latin.copyWith(fontSize: 11, color: P.gold)),
                ]),
                if (arabic.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(arabic,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 20, height: 1.8, color: P.arabic)),
                ],
                if (french.isNotEmpty)
                  Text(french,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _latin.copyWith(fontSize: 12.5, height: 1.4, color: P.muted)),
                if (arabic.isEmpty && french.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: tr.downloading != null
                        ? Column(children: [
                            Text('Préparation du texte du Coran…',
                                textAlign: TextAlign.center,
                                style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(minHeight: 3, color: P.gold, backgroundColor: P.soft),
                            ),
                          ])
                        : Text('Touchez pour lire le verset du jour.',
                            textAlign: TextAlign.center, style: _latin.copyWith(fontSize: 12.5, color: P.muted)),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// « À réviser aujourd'hui » : visible seulement quand des révisions attendent.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([ReviewStore.instance, ReviewSchedule.instance, sl<HifzProvider>()]),
        builder: (context, _) {
          final n = reviewsDueCount();
          if (n == 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Material(
              color: P.card,
              shape: premiumCardShape(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReviewPage())),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: P.soft, shape: BoxShape.circle),
                      child: Icon(Icons.event_repeat_rounded, color: P.gold),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('À réviser aujourd\'hui',
                            style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                        const SizedBox(height: 2),
                        Text(n == 1 ? '1 révision pour ne pas oublier' : '$n révisions pour ne pas oublier',
                            style: _latin.copyWith(fontSize: 12.5, height: 1.35, color: _muted)),
                      ]),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: P.gold, borderRadius: BorderRadius.circular(12)),
                      child: Text('$n',
                          style: _latin.copyWith(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, color: P.gold),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

/// Entrée vers le parcours d'apprentissage et la progression.
class _LearningCard extends StatelessWidget {
  const _LearningCard();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Material(
          color: P.card,
          shape: premiumCardShape(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LearningPage())),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              child: Row(children: [
                const StarMedal(label: '', color: Color(0xFF006437), size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Apprendre pas à pas',
                        style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                    const SizedBox(height: 2),
                    Text('Parcours par niveau, révisions du jour et ma progression',
                        style: _latin.copyWith(fontSize: 12.5, height: 1.35, color: _muted)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: P.gold),
              ]),
            ),
          ),
        ),
      );
}
