import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

void main() {
  test('starts online and follows checks', () async {
    var online = false;
    final c = ListeningConnectivity(check: () async => online);
    var changes = 0;
    c.addListener(() => changes++);
    expect(c.isOnline, isTrue);
    await c.refresh();
    expect(c.isOffline, isTrue);
    online = true;
    await c.refresh();
    expect(c.isOnline, isTrue);
    expect(changes, 2);
  });

  test('overlapping refreshes share one check', () async {
    var calls = 0;
    final done = Completer<bool>();
    final c = ListeningConnectivity(
      check: () {
        calls++;
        return done.future;
      },
    );
    final a = c.refresh();
    final b = c.refresh();
    done.complete(false);
    expect(await a, isFalse);
    expect(await b, isFalse);
    expect(calls, 1);
  });

  test('reported failures and successes notify once per change', () {
    final c = ListeningConnectivity(check: () async => true);
    var changes = 0;
    c.addListener(() => changes++);
    c.reportFailure();
    c.reportFailure();
    c.reportSuccess();
    expect(changes, 2);
  });
}
