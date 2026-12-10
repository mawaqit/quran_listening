import 'package:flutter/foundation.dart';

import '../utils/helpers/connectivity.dart';

/// Whether the Listening screens should show their offline state.
///
/// Starts online, so nothing flashes before the first check. Call [refresh]
/// when a screen opens, when the app resumes, and after a network error.
/// [reportFailure] / [reportSuccess] let the API and player update it
/// without a new check.
class ListeningConnectivity extends ChangeNotifier {
  ListeningConnectivity({Future<bool> Function()? check})
    : _check = check ?? checkInternetConnection;

  final Future<bool> Function() _check;
  bool _isOnline = true;
  Future<bool>? _inFlight;

  bool get isOnline => _isOnline;
  bool get isOffline => !_isOnline;

  /// Checks the connection; overlapping calls share one check.
  Future<bool> refresh() {
    return _inFlight ??= _check()
        .then((online) {
          _set(online);
          return online;
        })
        .whenComplete(() => _inFlight = null);
  }

  void reportFailure() => _set(false);
  void reportSuccess() => _set(true);

  void _set(bool online) {
    if (online == _isOnline) return;
    _isOnline = online;
    notifyListeners();
  }
}
