import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../share/share_content.dart';

/// Contenu d'un fichier de sauvegarde lu sur le téléphone.
class BackupFile {
  const BackupFile(this.date, this.appVersion, this.data);
  final DateTime? date;
  final String? appVersion;

  /// clé -> {'t': type, 'v': valeur}
  final Map<String, dynamic> data;
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Sauvegarde et restauration des données de l'utilisateur.
///
/// Toutes ses données (progression, mémorisation, révisions, favoris,
/// marque-pages, surlignages, wirds, rappels, réglages) sont dans les
/// préférences de l'application : la sauvegarde est un fichier JSON qui les
/// contient toutes. Les téléchargements (Mushaf, audio, livres) n'y sont pas :
/// ils se retéléchargent.
class BackupService {
  static const _channel = MethodChannel('ekitabay/system');
  static const _format = 1;

  /// Propres à ce téléphone (autorisations déjà demandées) : ni sauvegardés
  /// ni remplacés à la restauration.
  static const _deviceOnly = {
    'notifications_asked_v1',
    'background_asked_v1',
    'arabic_offline_voice_asked_at',
  };

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Enregistre la sauvegarde à l'endroit choisi par l'utilisateur.
  /// Renvoie false s'il a annulé.
  Future<bool> export() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final data = <String, dynamic>{};
    for (final k in prefs.getKeys()) {
      if (_deviceOnly.contains(k)) continue;
      final v = prefs.get(k);
      if (v is bool) {
        data[k] = {'t': 'b', 'v': v};
      } else if (v is int) {
        data[k] = {'t': 'i', 'v': v};
      } else if (v is double) {
        data[k] = {'t': 'd', 'v': v};
      } else if (v is String) {
        data[k] = {'t': 's', 'v': v};
      } else if (v is List) {
        data[k] = {'t': 'l', 'v': [for (final e in v) '$e']};
      }
    }
    final now = DateTime.now();
    final doc = {
      'app': 'ekitabay',
      'format': _format,
      'appVersion': kAppVersion,
      'date': now.toIso8601String(),
      'data': data,
    };
    final bytes = Uint8List.fromList(utf8.encode(const JsonEncoder.withIndent(' ').convert(doc)));
    final name = 'ekitabay-sauvegarde-${now.year}-${_two(now.month)}-${_two(now.day)}.json';
    return await _channel.invokeMethod<bool>('saveDocument', {'name': name, 'bytes': bytes}) ?? false;
  }

  /// Fait choisir un fichier de sauvegarde et le lit ; null si annulé.
  Future<BackupFile?> pick() async {
    final bytes = await _channel.invokeMethod<Uint8List>('openDocument');
    if (bytes == null) return null;
    Object? doc;
    try {
      doc = json.decode(utf8.decode(bytes));
    } catch (_) {
      throw const BackupFormatException('Ce fichier n\'est pas une sauvegarde eKitabay.');
    }
    if (doc is! Map || doc['app'] != 'ekitabay' || doc['data'] is! Map) {
      throw const BackupFormatException('Ce fichier n\'est pas une sauvegarde eKitabay.');
    }
    if ((doc['format'] as num? ?? 0) > _format) {
      throw const BackupFormatException(
          'Sauvegarde faite avec une version plus récente : mettez d\'abord eKitabay à jour.');
    }
    return BackupFile(
      DateTime.tryParse('${doc['date']}'),
      doc['appVersion'] as String?,
      Map<String, dynamic>.from(doc['data'] as Map),
    );
  }

  /// Remplace les données actuelles par celles de [backup], puis relance
  /// l'application pour que tout soit relu.
  Future<void> restore(BackupFile backup) async {
    final prefs = await SharedPreferences.getInstance();
    // Vérifie tout avant de toucher aux données actuelles.
    final entries = <MapEntry<String, Object>>[];
    for (final e in backup.data.entries) {
      if (_deviceOnly.contains(e.key)) continue;
      final m = e.value;
      if (m is! Map) continue;
      final v = m['v'];
      final Object? value = switch (m['t']) {
        'b' when v is bool => v,
        'i' when v is num => v.toInt(),
        'd' when v is num => v.toDouble(),
        's' when v is String => v,
        'l' when v is List => [for (final x in v) '$x'],
        _ => null,
      };
      if (value != null) entries.add(MapEntry(e.key, value));
    }
    if (entries.isEmpty) throw const BackupFormatException('Cette sauvegarde est vide.');

    for (final k in prefs.getKeys().toList()) {
      if (!_deviceOnly.contains(k)) await prefs.remove(k);
    }
    for (final e in entries) {
      final v = e.value;
      if (v is bool) {
        await prefs.setBool(e.key, v);
      } else if (v is int) {
        await prefs.setInt(e.key, v);
      } else if (v is double) {
        await prefs.setDouble(e.key, v);
      } else if (v is String) {
        await prefs.setString(e.key, v);
      } else if (v is List<String>) {
        await prefs.setStringList(e.key, v);
      }
    }
    await _channel.invokeMethod('restartApp');
  }
}
