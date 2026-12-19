import 'package:flutter/material.dart';

import '../../../../core/backup/backup_service.dart';
import '../../../../core/theme/palette.dart';
import '../../../../core/widgets/premium_widgets.dart';

const _latin = TextStyle(fontFamily: 'Roboto');

/// Sauvegarder ses données dans un fichier, et les remettre (changement de
/// téléphone, réinstallation).
class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  final _service = BackupService();
  bool _busy = false;

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text, style: _latin)));
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final saved = await _service.export();
      if (saved) _say('Sauvegarde enregistrée.');
    } catch (e) {
      _say('Sauvegarde impossible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} à ${two(d.hour)} h ${two(d.minute)}';
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final backup = await _service.pick();
      if (backup == null || !mounted) return;
      final when = backup.date == null ? '' : ' du ${_date(backup.date!.toLocal())}';
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Restaurer cette sauvegarde ?', style: _latin),
          content: Text(
            'Sauvegarde$when'
            '${backup.appVersion == null ? '' : ' (eKitabay ${backup.appVersion})'}.\n\n'
            'Vos données actuelles seront remplacées par celles de la sauvegarde, '
            'puis l\'application redémarrera.',
            style: _latin,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler', style: _latin)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Restaurer', style: _latin)),
          ],
        ),
      );
      if (ok != true) return;
      await _service.restore(backup); // l'application redémarre
    } on BackupFormatException catch (e) {
      _say(e.message);
    } catch (e) {
      _say('Restauration impossible : $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card({required IconData icon, required String title, required String text, required Widget button}) =>
      Material(
        color: P.card,
        shape: premiumCardShape(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(icon, color: P.gold),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(title,
                      style: _latin.copyWith(fontSize: 16, fontWeight: FontWeight.w700, color: P.ink))),
            ]),
            const SizedBox(height: 8),
            Text(text, style: _latin.copyWith(fontSize: 13.5, color: P.muted, height: 1.4)),
            const SizedBox(height: 14),
            button,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: P.bg,
      appBar: premiumAppBar('Sauvegarde et restauration'),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        _card(
          icon: Icons.save_alt_rounded,
          title: 'Sauvegarder mes données',
          text: 'Un fichier contenant votre progression (mémorisation, révisions, leçons, hadiths), '
              'vos favoris, marque-pages, surlignages, wirds, rappels et réglages. '
              'Enregistrez-le dans Google Drive, vos fichiers ou envoyez-le-vous.',
          button: GoldButton(
            label: 'Créer une sauvegarde',
            icon: Icons.save_alt_rounded,
            arrow: false,
            onTap: _busy ? null : _export,
          ),
        ),
        const SizedBox(height: 14),
        _card(
          icon: Icons.settings_backup_restore_rounded,
          title: 'Restaurer une sauvegarde',
          text: 'Choisissez un fichier de sauvegarde eKitabay : vos données actuelles sont remplacées '
              'par les siennes. Le Mushaf, l\'audio et les livres ne sont pas dans la sauvegarde : '
              'ils se retéléchargent.',
          button: GoldButton(
            label: 'Restaurer',
            icon: Icons.settings_backup_restore_rounded,
            arrow: false,
            onTap: _busy ? null : _restore,
          ),
        ),
        if (_busy) ...[
          const SizedBox(height: 20),
          const Center(child: CircularProgressIndicator()),
        ],
      ]),
    );
  }
}
