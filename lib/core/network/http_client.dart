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
