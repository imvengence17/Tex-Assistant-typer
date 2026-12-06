import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Tracks real device network connectivity so the UI can show Online vs Offline clearly.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = false;

  bool get isOnline => _isOnline;

  Future<void> initialize() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateFromResults(results);
      _subscription = _connectivity.onConnectivityChanged.listen(
        _updateFromResults,
      );
    } catch (_) {
      _isOnline = false;
      notifyListeners();
    }
  }

  void _updateFromResults(List<ConnectivityResult> results) {
    final nextOnline = results.any((r) => r != ConnectivityResult.none);
    if (_isOnline != nextOnline) {
      _isOnline = nextOnline;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
