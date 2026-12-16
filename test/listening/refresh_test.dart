import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

import '_harness.dart';

/// Records the loads the Listening scope asks for.
class FakeReciters extends RecitorsProvider {
  FakeReciters(this.loaded)
    : super(QuranListeningRepository(ReciterHiveManager()));

  /// The language last loaded, null if none.
  String? loaded;
  final calls = <String?>[];

  @override
  String? get language => loaded;

  @override
  Future<void> getReciters(BuildContext context, {String? language}) async {
    calls.add(language);
    loaded = language;
  }
}

void main() {
  final env = ListeningTestEnv();
  setUp(env.setUp);
  tearDown(env.tearDown);

  testWidgets('back online, the screens load what failed offline', (
    tester,
  ) async {
    final reciters =
        FakeReciters('en')
          ..reciters = []
          ..state = RecitersScreenState.failed;
    env.reciters = reciters;
    env.online = false;
    await tester.runAsync(env.controller.connectivity.refresh);
    var rebuilds = 0;
    env.controller.addListener(() => rebuilds++);
    await tester.pumpWidget(env.app(const ListeningScope(child: SizedBox())));
    await tester.pump();
    expect(reciters.calls, isEmpty, reason: 'still offline');

    // Wi-Fi connects: checked, and the screens hear about it.
    env.online = true;
    env.network.add('wifi');
    await tester.pump();
    await tester.pump();
    expect(env.controller.connectivity.isOnline, isTrue);
    expect(rebuilds, greaterThan(0));
    expect(reciters.calls, ['en']);
  });

  testWidgets('a network without internet yet is checked again', (
    tester,
  ) async {
    env.online = false;
    await tester.runAsync(env.controller.connectivity.refresh);
    await tester.pumpWidget(env.app(const ListeningScope(child: SizedBox())));
    env.network.add('wifi');
    await tester.pump();
    expect(env.controller.connectivity.isOffline, isTrue);

    env.online = true;
    await tester.pump(ListeningConnectivity.retryEvery);
    await tester.pump();
    expect(env.controller.connectivity.isOnline, isTrue);
  });

  testWidgets('the network going away shows offline', (tester) async {
    await tester.pumpWidget(env.app(const ListeningScope(child: SizedBox())));
    env.online = false;
    env.network.add('none');
    await tester.pump();
    await tester.pump();
    expect(env.controller.connectivity.isOffline, isTrue);
    // Leaves no retry timer behind.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('a language change reloads the names in the new language', (
    tester,
  ) async {
    final reciters = FakeReciters('en');
    env.reciters = reciters;
    const scope = ListeningScope(child: SizedBox());
    await tester.pumpWidget(env.app(scope));
    await tester.pump();
    expect(reciters.calls, isEmpty, reason: 'already in English');

    await tester.pumpWidget(env.app(scope, locale: const Locale('ar')));
    await tester.pump();
    expect(reciters.calls, ['ar']);

    // A language the reciters API lacks reads English.
    await tester.pumpWidget(env.app(scope, locale: const Locale('it')));
    await tester.pump();
    expect(reciters.calls, ['ar', 'en']);
  });

  testWidgets('no reload before the first load', (tester) async {
    final reciters = FakeReciters(null);
    env.reciters = reciters;
    await tester.pumpWidget(
      env.app(
        const ListeningScope(child: SizedBox()),
        locale: const Locale('ar'),
      ),
    );
    await tester.pump();
    expect(reciters.calls, isEmpty);
  });
}
