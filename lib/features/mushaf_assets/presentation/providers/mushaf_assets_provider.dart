import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../data/mushaf_assets_repository.dart';
import '../../../../core/errors/user_message.dart';

enum MushafAssetsStatus {
  checking,
  notInstalled,
  downloading,
  verifying,
  extracting,
  ready,
  error,
}

class MushafAssetsProvider extends ChangeNotifier {
  MushafAssetsProvider({required this.repository});

  final MushafAssetsRepository repository;

  MushafAssetsStatus _status = MushafAssetsStatus.checking;
  MushafAssetsStatus get status => _status;

  int _received = 0;
  int get receivedBytes => _received;
  int get totalBytes => repository.config.archiveSizeBytes;
  String get riwayaName => repository.config.name;
  double get progress => totalBytes == 0 ? 0 : _received / totalBytes;

  String? _error;
  String? get errorMessage => _error;

  bool get isBusy =>
      _status == MushafAssetsStatus.downloading ||
      _status == MushafAssetsStatus.verifying ||
      _status == MushafAssetsStatus.extracting;

  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> check() async {
    _set(MushafAssetsStatus.checking);
    if (await repository.isInstalled()) {
      _set(MushafAssetsStatus.ready);
    } else {
      _received = await repository.resumableBytes();
      _set(MushafAssetsStatus.notInstalled);
    }
  }

  Future<void> download() async {
    if (isBusy) return;
    _error = null;
    _set(MushafAssetsStatus.downloading);
    await WakelockPlus.enable();
    try {
      await repository.install(
        onProgress: (received, _) {
          _received = received;
          // Limite les rafraîchissements de l'UI à environ 10 par seconde.
          final now = DateTime.now();
          if (now.difference(_lastNotify).inMilliseconds > 100) {
            _lastNotify = now;
            notifyListeners();
          }
        },
        onVerifying: () => _set(MushafAssetsStatus.verifying),
        onExtracting: () => _set(MushafAssetsStatus.extracting),
      );
      _set(MushafAssetsStatus.ready);
    } on MushafAssetsException catch (e) {
      await _fail(e.message);
    } on SocketException {
      await _fail('Pas de connexion Internet. Vérifiez votre réseau puis réessayez.');
    } on TimeoutException {
      await _fail('La connexion est trop lente ou a été coupée. Réessayez : '
          'le téléchargement reprendra là où il s\'est arrêté.');
    } on ClientException {
      await _fail('Pas de connexion internet. Vérifiez votre réseau puis réessayez.');
    } catch (e) {
      debugPrint('Mushaf (images) : $e');
      await _fail(userMessage(e, fallback: 'Téléchargement impossible. Réessayez.'));
    } finally {
      await WakelockPlus.disable();
    }
  }

  Future<void> _fail(String message) async {
    _error = message;
    _received = await repository.resumableBytes();
    _set(MushafAssetsStatus.error);
  }

  void _set(MushafAssetsStatus s) {
    _status = s;
    notifyListeners();
  }
}
