import 'dart:async';
import 'dart:io';

/// Message simple et clair pour l'utilisateur, sans détail technique.
/// Le détail reste dans les journaux (debugPrint) pour le développeur.
String userMessage(Object e, {String fallback = 'Une erreur est survenue. Réessayez dans un instant.'}) {
  final s = e.toString();
  if (e is HandshakeException || s.contains('CERT') || s.contains('Handshake')) {
    return 'Ce réseau bloque la connexion sécurisée. Essayez un autre Wi-Fi ou les données mobiles.';
  }
  if (e is SocketException ||
      e is TimeoutException ||
      s.contains('SocketException') ||
      s.contains('Failed host lookup') ||
      s.contains('ClientException') ||
      s.contains('Connection') ||
      s.contains('Timeout') ||
      s.contains('injoignable')) {
    return 'Pas de connexion internet. Vérifiez votre réseau puis réessayez.';
  }
  if (s.contains('404')) return 'Ce contenu n\'est pas disponible pour le moment.';
  if (RegExp(r'répondu \d{3}|\(\d{3}\)|indisponible').hasMatch(s)) {
    return 'Le service ne répond pas pour le moment. Réessayez un peu plus tard.';
  }
  if (e is FileSystemException || s.contains('No space') || s.contains('ENOSPC')) {
    return 'Enregistrement impossible : l\'espace libre du téléphone est peut-être insuffisant.';
  }
  if (s.contains('incomplet') || s.contains('interrompu') || s.contains('invalide') || s.contains('vide')) {
    return 'Le téléchargement n\'a pas abouti. Réessayez.';
  }
  return fallback;
}
