import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../utils/helpers/connectivity.dart';

/// Whether the Listening screens should show their offline state.
///
/// Starts online, so nothing flashes before the first check. Call [refresh]
/// when a screen opens and after a network error, and [watch] while the
/// screens are shown: like the app's other screens, it then follows the
/// device's network changes and confirms each one with a real request
/// (a network can be up without internet, e.g. hotel Wi-Fi).
/// [reportFailure] / [reportSuccess] let the API and player update it
/// without a new check.
class ListeningConnectivity extends ChangeNotifier {
  ListeningConnectivity({
    Future<bool> Function()? check,
    Stream<Object?>? networkChanges,
  }) : _check = check ?? checkInternetConnection,
       _networkChanges = networkChanges;

  final Future<bool> Function() _check;
  final Stream<Object?>? _networkChanges;
  bool _isOnline = true;
  Future<bool>? _inFlight;

  StreamSubscription<Object?>? _sub;
  int _watchers = 0;
  Timer? _retry;

  /// After a network comes up, how often and how many times to check again
  /// while there is no internet yet (Wi-Fi can connect before it routes).
  static const retryEvery = Duration(seconds: 2);
  static const retries = 3;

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

  /// Follows the device's network changes until as many [unwatch] calls.
  void watch() {
    if (_watchers++ > 0) return;
    final changes = _networkChanges ?? Connectivity().onConnectivityChanged;
    _sub = changes.listen((_) => _networkChanged(), onError: (Object _) {});
  }

  void unwatch() {
    if (_watchers == 0 || --_watchers > 0) return;
    _sub?.cancel();
    _sub = null;
    _retry?.cancel();
    _retry = null;
  }

  Future<void> _networkChanged() async {
    _retry?.cancel();
    _retry = null;
    if (await refresh() || _sub == null) return;
    var left = retries;
    _retry = Timer.periodic(retryEvery, (t) async {
      if (--left <= 0) t.cancel();
      if (await refresh()) t.cancel();
    });
  }

  void reportFailure() => _set(false);
  void reportSuccess() => _set(true);

  void _set(bool online) {
    if (online == _isOnline) return;
    _isOnline = online;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _retry?.cancel();
    super.dispose();
  }
}
