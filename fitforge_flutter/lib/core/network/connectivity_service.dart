import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// Tells the rest of the app whether it is worth trying the network.
///
/// connectivity_plus only reports whether a network interface is up (Wi-Fi, mobile data); it
/// cannot tell whether the internet is reachable. So this is a hint: SyncService still treats a
/// failed request as "offline" and simply tries again later.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService(this._config);

  final AppConfig _config;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _hasNetwork = true;

  bool get hasNetwork => _hasNetwork;
  bool get forceOffline => _config.forceOffline;
  bool get isOnline => _hasNetwork && !_config.forceOffline;

  Future<void> init() async {
    final connectivity = Connectivity();
    try {
      update(await connectivity.checkConnectivity());
    } catch (_) {
      // Some emulators throw here; assume online and let requests decide.
    }
    _sub = connectivity.onConnectivityChanged.listen(update);
  }

  @visibleForTesting
  void update(List<ConnectivityResult> results) {
    setHasNetwork(results.any((r) => r != ConnectivityResult.none));
  }

  void setHasNetwork(bool value) {
    if (value == _hasNetwork) return;
    _hasNetwork = value;
    notifyListeners();
  }

  Future<void> setForceOffline(bool value) async {
    await _config.setForceOffline(value);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
