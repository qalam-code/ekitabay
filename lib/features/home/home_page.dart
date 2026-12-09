import 'package:flutter/material.dart';

import '../mushaf/presentation/pages/surah_list_page.dart';
import '../settings/presentation/pages/settings_page.dart';
import 'app_modules.dart';
import '../../core/resume/resume_service.dart';

const _paper = Color(0xFFFBF8F1);
const _ink = Color(0xFF1E2A24);
const _muted = Color(0xFF5B6660);
const _latin = TextStyle(fontFamily: 'Roboto');

/// Accueil d'eKitabay : reprendre la lecture, puis les modules.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset('assets/branding/ekitabay_logo_1024.png',
                        width: 44, height: 44, filterQuality: FilterQuality.medium),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('eKitabay',
                            style: _latin.copyWith(
                                fontSize: 24, fontWeight: FontWeight.w800, color: _ink)),
                        Text('Coran · Hadith · Invocations · Tajwid · Usul · Fiqh · Arabe',
                            style: _latin.copyWith(fontSize: 12, color: _muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Paramètres',
                    icon: const Icon(Icons.settings_outlined, color: _ink),
                    onPressed: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const SettingsPage(global: true))),
                  ),
                ],
              ),
            ),
            const ResumeCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text('MODULES',
                  style: _latin.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: _muted)),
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
      color: Colors.white,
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
            border: Border.all(color: const Color(0xFFECE6D8)),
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(m.icon, width: 64, height: 64),
                    ),
                  ),
                  const Spacer(),
                  if (!m.available)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3EFE5),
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
