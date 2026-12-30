import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Observable connectivity state used by [OfflineGuard] and views to disable
/// mutating actions (reporting results, editing profile) when offline.
final class ConnectivityService extends ChangeNotifier {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity() {
    _init();
  }

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  Future<void> _init() async {
    try {
      final initial = await _connectivity.checkConnectivity();
      _updateStatus(initial);
    } catch (_) {
      // Keep optimistic online state if platform plugin is unavailable (e.g. tests).
    }

    try {
      _subscription = _connectivity.onConnectivityChanged.listen(_updateStatus);
    } catch (_) {
      // Ignore subscription errors on unsupported test hosts.
    }
  }

  void _updateStatus(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (online != _isOnline) {
      _isOnline = online;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
