
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/hadith/data/hadeethenc_repository.dart';
import '../../features/hadith/data/hadith_repository.dart';
import '../../features/mushaf/data/mushaf_repository.dart';
import '../../features/translation/data/translation_repository.dart';
import '../../features/wird/data/wird.dart';
import '../../features/hifz/data/review_schedule.dart';
import '../../features/review/review_count.dart';
import '../review/review_store.dart';
import '../../injection_container.dart';

/// Un rappel quotidien : activé ou non, et son heure (minutes depuis minuit).
class DailyReminder {
  const DailyReminder(this.id, this.title, this.subtitle, this.defaultMinutes);
  final String id;
  final String title;
  final String subtitle;
  final int defaultMinutes;
}

/// Rappels quotidiens proposés, chacun à une heure différente par défaut.
const dailyReminders = [
  DailyReminder('adhkar_morning', 'Adhkâr du matin', 'Les invocations du matin (Ḥiṣn al-Muslim)', 6 * 60 + 30),
  DailyReminder('verse', 'Verset du jour', 'Un verset à méditer, avec sa traduction', 8 * 60),
  DailyReminder('hadith', 'Hadith du jour', 'Un hadith expliqué, chaque jour un autre thème', 13 * 60),
  DailyReminder('adhkar_evening', 'Adhkâr du soir', 'Les invocations du soir (Ḥiṣn al-Muslim)', 17 * 60 + 30),
  DailyReminder('review', 'Révisions du jour', 'Seulement les jours où des leçons sont à revoir', 19 * 60),
];

/// Notifications locales : rappels quotidiens et rappels des wirds, programmés
/// sur le téléphone (aucun serveur). Le contenu du verset et du hadith du jour
/// est préparé pour les 30 prochains jours, et reprogrammé à chaque ouverture.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Notification touchée, à ouvrir quand l'accueil est prêt.
  final ValueNotifier<String?> pendingPayload = ValueNotifier(null);

  static const _prefix = 'reminder_';
  // Son sobre propre à eKitabay (android/app/src/main/res/raw/rappel.ogg).
  // Le son d'un canal Android ne peut plus changer une fois créé : d'où
  // les identifiants « _v2 » (les anciens canaux sont supprimés à l'ouverture).
  static const _sound = RawResourceAndroidNotificationSound('rappel');
  static const _oldChannels = ['ekitabay_rappels', 'ekitabay_wird', 'ekitabay_salawat_rappel'];

  static const _channelDaily = AndroidNotificationDetails(
    'ekitabay_rappels_v2',
    'Rappels quotidiens',
    channelDescription: 'Verset du jour, hadith du jour, adhkâr du matin et du soir',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    sound: _sound,
    styleInformation: BigTextStyleInformation(''),
  );
  static const _channelWird = AndroidNotificationDetails(
    'ekitabay_wird_v2',
    'Wird',
    channelDescription: 'Rappels de vos pratiques régulières',
    importance: Importance.high,
    priority: Priority.high,
    sound: _sound,
    styleInformation: BigTextStyleInformation(''),
  );

  // --- Vendredi : prière sur le Prophète ﷺ ---------------------------------
  //
  // Son du canal : res/raw/salawat.ogg, fin du verset 33:56 « يَٰٓأَيُّهَا
  // ٱلَّذِينَ ءَامَنُوا۟ صَلُّوا۟ عَلَيْهِ وَسَلِّمُوا۟ تَسْلِيمًا » récitée par ʿAlī
  // al-Ḥudhayfī (tool/salawat). Le son d'un canal ne change plus une fois
  // créé : son nom fait partie de l'identifiant du canal.
  static const salawatSound = 'salawat';
  static const _channelSalawat = AndroidNotificationDetails(
    'ekitabay_salawat_$salawatSound',
    'Vendredi : prière sur le Prophète ﷺ',
    channelDescription: 'Rappels du vendredi pour prier sur le Prophète ﷺ',
    importance: Importance.high,
    priority: Priority.high,
    sound: RawResourceAndroidNotificationSound(salawatSound),
    styleInformation: BigTextStyleInformation(''),
  );

  /// Fréquences proposées (minutes).
  static const salawatEvery = [30, 60, 120, 180];

  Future<({bool on, int start, int end, int every})> salawatSettings() async {
    final p = await SharedPreferences.getInstance();
    return (
      on: p.getBool('salawat_on') ?? true,
      start: p.getInt('salawat_start') ?? 8 * 60,
      end: p.getInt('salawat_end') ?? 18 * 60,
      every: p.getInt('salawat_every') ?? 60,
    );
  }

  Future<void> setSalawat({bool? on, int? start, int? end, int? every}) async {
    final p = await SharedPreferences.getInstance();
    if (on != null) await p.setBool('salawat_on', on);
    if (start != null) await p.setInt('salawat_start', start);
    if (end != null) await p.setInt('salawat_end', end);
    if (every != null) await p.setInt('salawat_every', every);
    await reschedule();
  }

  /// Chaque vendredi, de [start] à [end], toutes les [every] minutes :
  /// une notification répétée chaque semaine (même heure, même jour).
  Future<void> _scheduleSalawat(tz.TZDateTime now) async {
    final s = await salawatSettings();
    if (!s.on || s.every <= 0) return;
    var i = 0;
    for (var m = s.start; m <= s.end && i < 48; m += s.every, i++) {
      var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, m ~/ 60, m % 60);
      while (t.weekday != DateTime.friday || !t.isAfter(now)) {
        t = t.add(const Duration(days: 1));
      }
      await _schedule(
        id: 5000 + i,
        title: 'Vendredi : priez sur le Prophète ﷺ',
        body: 'صَلِّ عَلَى مُحَمَّدٍ ﷺ',
        when: t,
        payload: 'salawat',
        details: _channelSalawat,
        repeat: DateTimeComponents.dayOfWeekAndTime,
      );
    }
  }

  Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => pendingPayload.value = _payloadOf(r),
      );
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      for (final id in _oldChannels) {
        try {
          await android?.deleteNotificationChannel(id);
        } catch (_) {}
      }
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final r = launch!.notificationResponse;
        if (r != null) pendingPayload.value = _payloadOf(r);
      }
      _ready = true;
    } catch (e) {
      debugPrint('Notifications : $e');
    }
  }

  /// Bouton « Partager » d'une notification : « share|<contenu> ».
  /// Bouton « Annuler » d'un téléchargement : « dlcancel ».
  static String? _payloadOf(NotificationResponse r) => r.actionId == 'dlcancel'
      ? 'dlcancel'
      : r.actionId == 'share' && r.payload != null
          ? 'share|${r.payload}'
          : r.payload;

  // --- téléchargement de l'audio des sourates ---
  static const _downloadProgressId = 900001;
  static const _downloadDoneId = 900002;

  /// Progression du téléchargement (silencieuse, mise à jour sur place).
  Future<void> showDownloadProgress({
    required String title,
    required String body,
    required int progress,
    required bool indeterminate,
    required int surah,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        _downloadProgressId,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'ekitabay_telechargements',
            'Téléchargements',
            channelDescription: 'Progression du téléchargement de l\'audio des sourates',
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
            onlyAlertOnce: true,
            ongoing: true,
            autoCancel: false,
            showProgress: true,
            maxProgress: 100,
            progress: progress,
            indeterminate: indeterminate,
            actions: const [AndroidNotificationAction('dlcancel', 'Annuler', showsUserInterface: true)],
          ),
        ),
        payload: 'dlopen:$surah',
      );
    } catch (e) {
      debugPrint('Notification de téléchargement : $e');
    }
  }

  Future<void> hideDownloadProgress() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(_downloadProgressId);
    } catch (_) {}
  }

  /// Sourate téléchargée : prête à écouter hors ligne.
  Future<void> showDownloadDone({required String title, required String body, required int surah}) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(_downloadProgressId);
      await _plugin.show(
        _downloadDoneId,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'ekitabay_telechargements',
            'Téléchargements',
            channelDescription: 'Progression du téléchargement de l\'audio des sourates',
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
          ),
        ),
        payload: 'dlopen:$surah',
      );
    } catch (e) {
      debugPrint('Notification de téléchargement : $e');
    }
  }

  // --- fiabilité appli fermée (Android) ---

  static const _system = MethodChannel('ekitabay/system');

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// L'économie de batterie du téléphone limite-t-elle l'application ?
  Future<bool> backgroundRestricted() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _system.invokeMethod<bool>('batteryRestricted') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ouvre la demande « ne pas limiter eKitabay » (économie de batterie).
  Future<void> allowBackground() async {
    try {
      await _system.invokeMethod('allowBackground');
    } catch (_) {}
  }

  /// Ouvre le « démarrage automatique » du fabricant, sinon la fiche de l'appli.
  Future<void> openAutostart() async {
    try {
      await _system.invokeMethod('openAutostart');
    } catch (_) {}
  }

  /// Les rappels peuvent-ils être programmés à l'heure exacte ?
  Future<bool> exactAllowed() async {
    if (!_ready) return false;
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Ouvre l'autorisation « Alarmes et rappels » puis reprogramme.
  Future<void> requestExact() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
    await reschedule();
  }

  bool _exact = false;

  /// Vrai quand le téléphone a effacé les rappels programmés pendant que
  /// l'application était fermée (arrêt forcé par le système ou le fabricant).
  final ValueNotifier<bool> remindersWiped = ValueNotifier(false);

  /// Les rappels encore attendus ont-ils disparu du système ? On en vérifie
  /// quelques-uns : après un arrêt forcé, Android les efface tous d'un coup.
  Future<bool> _alarmsWiped() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      if (pending.isEmpty) return false;
      for (final p in pending.take(3)) {
        if (await _system.invokeMethod<bool>('alarmAlive', {'id': p.id}) != false) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Demande l'autorisation d'afficher des notifications (Android 13+, iOS).
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
  }

  // --- réglages des rappels quotidiens ---

  /// Activé par défaut, sauf les révisions (à choisir soi-même).
  Future<bool> isEnabled(DailyReminder r) async =>
      (await SharedPreferences.getInstance()).getBool('$_prefix${r.id}_on') ?? r.id != 'review';

  Future<int> minutesOf(DailyReminder r) async =>
      (await SharedPreferences.getInstance()).getInt('$_prefix${r.id}_min') ?? r.defaultMinutes;

  Future<void> setReminder(DailyReminder r, {bool? enabled, int? minutes}) async {
    final prefs = await SharedPreferences.getInstance();
    if (enabled != null) await prefs.setBool('$_prefix${r.id}_on', enabled);
    if (minutes != null) await prefs.setInt('$_prefix${r.id}_min', minutes);
    await reschedule();
  }

  // --- programmation ---

  bool _busy = false;
  bool _again = false;

  /// Reprogramme tous les rappels (à l'ouverture de l'accueil et après chaque
  /// changement de réglage ou de wird).
  Future<void> reschedule() async {
    if (!_ready) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      if (await _alarmsWiped()) remindersWiped.value = true;
      await _plugin.cancelAll();
      _exact = await exactAllowed();
      final now = tz.TZDateTime.now(tz.local);
      for (final r in dailyReminders) {
        if (!await isEnabled(r)) continue;
        final minutes = await minutesOf(r);
        switch (r.id) {
          case 'adhkar_morning':
          case 'adhkar_evening':
            // Même contenu chaque jour : une notification répétée.
            final morning = r.id == 'adhkar_morning';
            await _schedule(
              id: morning ? 3000 : 3001,
              title: morning ? 'Adhkâr du matin' : 'Adhkâr du soir',
              body: morning
                  ? 'C\'est le moment des invocations du matin. Touchez pour les ouvrir.'
                  : 'C\'est le moment des invocations du soir. Touchez pour les ouvrir.',
              when: _next(now, minutes),
              payload: 'adhkar:1',
              details: _channelDaily,
              repeat: DateTimeComponents.time,
            );
          case 'verse':
            await _scheduleVerses(now, minutes);
          case 'hadith':
            await _scheduleHadiths(now, minutes);
          case 'review':
            await _scheduleReviews(now, minutes);
        }
      }
      await _scheduleWirds(now);
      await _scheduleSalawat(now);
    } catch (e) {
      debugPrint('Notifications : $e');
    } finally {
      _busy = false;
    }
    if (_again) {
      _again = false;
      await reschedule();
    }
  }

  tz.TZDateTime _next(tz.TZDateTime now, int minutes, {int dayOffset = 0}) {
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day, minutes ~/ 60, minutes % 60)
        .add(Duration(days: dayOffset));
    if (dayOffset == 0 && !t.isAfter(now)) t = t.add(const Duration(days: 1));
    return t;
  }

  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    required String payload,
    required AndroidNotificationDetails details,
    DateTimeComponents? repeat,
    bool shareAction = false,
  }) =>
      _plugin.zonedSchedule(
        id,
        title,
        body,
        when,
        NotificationDetails(
          android: AndroidNotificationDetails(
            details.channelId,
            details.channelName,
            channelDescription: details.channelDescription,
            importance: details.importance,
            priority: details.priority,
            sound: details.sound,
            playSound: true,
            styleInformation: BigTextStyleInformation(body),
            // Partager le verset ou le hadith du jour depuis la notification.
            actions: shareAction
                ? const [AndroidNotificationAction('share', 'Partager', showsUserInterface: true)]
                : null,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        // Heure exacte si le téléphone l'autorise : moins de rappels retardés
        // ou perdus en veille profonde.
        androidScheduleMode:
            _exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeat,
        payload: payload,
      );

  /// Jour de l'année depuis une date fixe : un contenu différent chaque jour.
  static int dayIndex(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(2024)).inDays;

  /// Révisions : les 14 prochains jours, seulement ceux où des leçons ou
  /// des sourates sont à revoir (le calendrier est connu à l'avance).
  Future<void> _scheduleReviews(tz.TZDateTime now, int minutes) async {
    await ReviewStore.instance.load();
    await ReviewSchedule.instance.load();
    final first = _next(now, minutes);
    for (var d = 0; d < 14; d++) {
      final when = first.add(Duration(days: d));
      final n = reviewsDueCount(DateTime(when.year, when.month, when.day));
      if (n == 0) continue;
      await _schedule(
        id: 4000 + d,
        title: 'Révisions du jour',
        body: n == 1
            ? '1 révision vous attend, pour ne pas oublier ce que vous avez appris.'
            : '$n révisions vous attendent, pour ne pas oublier ce que vous avez appris.',
        when: when,
        payload: 'review',
        details: _channelDaily,
      );
    }
  }

  Future<void> _scheduleVerses(tz.TZDateTime now, int minutes) async {
    final repo = sl<MushafRepository>();
    final texts = sl<TranslationRepository>();
    List<String>? arabic;
    List<String>? translation;
    try {
      if (await texts.isDownloaded(TranslationRepository.arabicEdition)) {
        arabic = await texts.load(TranslationRepository.arabicEdition);
      }
      final prefs = await SharedPreferences.getInstance();
      final edition = prefs.getString('translation_edition_v1') ?? TranslationRepository.defaultEdition.id;
      if (await texts.isDownloaded(edition)) translation = await texts.load(edition);
    } catch (_) {}
    final first = _next(now, minutes);
    for (var d = 0; d < 30; d++) {
      final when = first.add(Duration(days: d));
      final (surah, ayah) = dailyVerses[dayIndex(when) % dailyVerses.length];
      final s = repo.surahs[surah - 1];
      final serial = s.firstSerial + ayah - 1;
      final tr = translation?[serial - 1];
      final ar = arabic?[serial - 1];
      final body = tr != null
          ? '$tr\n\n${s.englishName} $surah:$ayah'
          : ar != null
              ? '$ar\n\n${s.englishName} $surah:$ayah'
              : '${s.englishName}, verset $ayah. Touchez pour le lire.';
      await _schedule(
        id: 1000 + d,
        title: 'Verset du jour · ${s.englishName} $surah:$ayah',
        body: body,
        when: when,
        payload: 'verse:$serial',
        details: _channelDaily,
        shareAction: tr != null || ar != null,
      );
    }
  }

  Future<void> _scheduleHadiths(tz.TZDateTime now, int minutes) async {
    // Hadith expliqué du jour (HadeethEnc) : le même pour tous, un thème par jour.
    List<HecDaily>? daily;
    try {
      daily = await HadeethEncRepository.instance.daily();
    } catch (_) {}
    if (daily != null && daily.isNotEmpty) {
      final first = _next(now, minutes);
      for (var d = 0; d < 30; d++) {
        final when = first.add(Duration(days: d));
        final day = daily[HadeethEncRepository.dayIndex(when) % daily.length];
        var text = day.hadith.text;
        if (text.length > 600) text = '${text.substring(0, 600)}…';
        await _schedule(
          id: 2000 + d,
          title: 'Hadith du jour · ${day.theme}',
          body: text,
          when: when,
          payload: 'hecday:${HadeethEncRepository.dayIndex(when)}',
          details: _channelDaily,
          shareAction: true,
        );
      }
      return;
    }
    // Fichier pas encore reçu (jamais connecté) : les 40 hadiths d'an-Nawawī.
    final repo = sl<HadithRepository>();
    final nawawi = HadithRepository.byId('nawawi');
    List<Hadith>? hadiths;
    try {
      // Recueil court (42 hadiths) : téléchargé si besoin, discrètement.
      hadiths = (await repo.book(nawawi, 'fr')).hadiths.where((h) => h.translation.isNotEmpty).toList();
    } catch (_) {}
    final first = _next(now, minutes);
    for (var d = 0; d < 30; d++) {
      final when = first.add(Duration(days: d));
      if (hadiths == null || hadiths.isEmpty) {
        await _schedule(
          id: 2000 + d,
          title: 'Hadith du jour',
          body: 'Un hadith des 40 de an-Nawawī vous attend. Touchez pour le lire.',
          when: when,
          payload: 'hadith:nawawi:0',
          details: _channelDaily,
        );
        continue;
      }
      final i = dayIndex(when) % hadiths.length;
      final h = hadiths[i];
      var text = h.translation.trim();
      if (text.length > 600) text = '${text.substring(0, 600)}…';
      await _schedule(
        id: 2000 + d,
        title: 'Hadith du jour · an-Nawawī n° ${h.label}',
        body: text,
        when: when,
        payload: 'hadith:nawawi:$i',
        details: _channelDaily,
        shareAction: true,
      );
    }
  }

  Future<void> _scheduleWirds(tz.TZDateTime now) async {
    final wirds = sl<WirdProvider>().items;
    for (final (i, w) in wirds.indexed) {
      if (!w.reminder) continue;
      for (final day in w.weekdays) {
        // Prochain jour de la semaine voulu, à l'heure du wird ; répété chaque semaine.
        var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, w.minutes ~/ 60, w.minutes % 60);
        while (when.weekday != day || !when.isAfter(now)) {
          when = when.add(const Duration(days: 1));
        }
        await _schedule(
          id: 10000 + i * 10 + day,
          title: 'Wird · ${w.title}',
          body: w.detail,
          when: when,
          payload: 'wird:${w.id}',
          details: _channelWird,
          repeat: DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  }

  /// Pour le diagnostic : nombre de rappels programmés.
  Future<int> pendingCount() async => _ready ? (await _plugin.pendingNotificationRequests()).length : 0;

}

/// Versets du jour : versets connus et courts, à méditer.
const dailyVerses = <(int, int)>[
  (2, 152), (2, 153), (2, 186), (2, 201), (2, 255), (2, 286), (3, 8), (3, 26),
  (3, 103), (3, 139), (3, 173), (3, 190), (3, 200), (6, 162), (7, 23), (9, 51),
  (13, 28), (14, 7), (16, 97), (16, 128), (17, 23), (17, 80), (18, 10), (20, 25),
  (20, 114), (21, 87), (23, 1), (25, 74), (29, 69), (33, 41), (33, 56), (39, 53),
  (40, 60), (49, 13), (51, 56), (55, 13), (57, 4), (59, 22), (64, 16), (65, 2),
  (65, 3), (67, 2), (94, 5), (94, 6), (103, 3), (112, 1),
];
