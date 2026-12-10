import 'dart:io';

import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Client HTTP qui passe par la pile réseau du téléphone (Cronet sur Android,
/// NSURLSession sur iOS) plutôt que par celle de Dart.
///
/// Pourquoi : certains serveurs (dont les serveurs audio de mp3quran) envoient
/// une chaîne de certificats incomplète. Le lecteur audio natif et Chrome la
/// complètent seuls, mais le client HTTP de Dart échoue avec
/// « CERTIFICATE_VERIFY_FAILED: unable to get local issuer certificate ».
/// La vérification des certificats reste entière : rien n'est désactivé.
http.Client createHttpClient() {
  try {
    if (Platform.isAndroid) {
      final engine = CronetEngine.build(
        cacheMode: CacheMode.disabled,
        userAgent: 'eKitabay',
      );
      return CronetClient.fromCronetEngine(engine, closeEngine: true);
    }
    if (Platform.isIOS || Platform.isMacOS) {
      return CupertinoClient.defaultSessionConfiguration();
    }
  } catch (e) {
    // Cronet indisponible (téléphone sans services Google) : client Dart.
    debugPrint('Client HTTP natif indisponible : $e');
  }
  return IOClient();
}

/// API de mp3quran.net, sous ses deux adresses. Leurs certificats viennent
/// d'autorités différentes : certains téléphones anciens refusent celui de
/// « www » (ERR_CERT_AUTHORITY_INVALID). On essaie l'une puis l'autre, et on
/// garde celle qui marche.
class Mp3Quran {
  static const _hosts = ['https://mp3quran.net', 'https://www.mp3quran.net'];
  static int _preferred = 0;

  /// GET sur [path] (ex. « /api/v3/ayat_timing/reads »).
  static Future<http.Response> get(http.Client client, String path,
      {Duration timeout = const Duration(seconds: 20)}) async {
    Object? last;
    for (var k = 0; k < _hosts.length; k++) {
      final i = (_preferred + k) % _hosts.length;
      try {
        final res = await client.get(Uri.parse('${_hosts[i]}$path')).timeout(timeout);
        if (res.statusCode == 200) {
          _preferred = i;
          return res;
        }
        last = http.ClientException('Le serveur a répondu ${res.statusCode}.');
      } catch (e) {
        last = e;
      }
    }
    throw last ?? http.ClientException('mp3quran.net injoignable');
  }
}
