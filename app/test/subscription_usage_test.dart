import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/theme/tokens.dart';

import 'fixtures.dart';
import 'screens_test.dart' show fakeState, pumpApp, settle;

const _gb = 1024 * 1024 * 1024;

int _unix(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

Subscription _sub({int up = 0, int down = 0, int total = 0, DateTime? expire}) => Subscription.fromJson({
  'url': 'https://sub.example.net/s/abc',
  'upload': up,
  'download': down,
  'total': total,
  'expire': expire == null ? 0 : _unix(expire),
});

void main() {
  final now = DateTime(2026, 12, 12, 12);

  test('the share used, near the end and over', () {
    final plenty = _sub(up: 1 * _gb, down: 9 * _gb, total: 100 * _gb, expire: now.add(const Duration(days: 30)));
    expect(plenty.used, 10 * _gb);
    expect(plenty.usedShare, closeTo(0.1, 1e-9));
    expect(plenty.nearEnd(now), isFalse);
    expect(plenty.ended(now), isFalse);

    expect(_sub(down: 95 * _gb, total: 100 * _gb).nearEnd(now), isTrue, reason: 'nine tenths used');
    expect(_sub(expire: now.add(const Duration(days: 3))).nearEnd(now), isTrue, reason: 'a week or less left');
    expect(_sub(down: 120 * _gb, total: 100 * _gb).usedShare, 1.0);
    expect(_sub(down: 120 * _gb, total: 100 * _gb).ended(now), isTrue);
    expect(_sub(expire: now.subtract(const Duration(days: 1))).ended(now), isTrue);

    final silent = _sub();
    expect(silent.usedShare, isNull);
    expect(silent.expire, isNull);
    expect(silent.nearEnd(now), isFalse);
  });

  test('values past what can be real load as not reported', () {
    final wild = Subscription.fromJson({
      'url': 'https://sub.example.net/s/abc',
      'upload': 4611686018427387904,
      'download': -5,
      'total': 1e300,
      'expire': 4611686018427387904,
    });
    expect(wild.upload, 0);
    expect(wild.download, 0);
    expect(wild.total, 0);
    expect(wild.expire, isNull);
    final edge = Subscription.fromJson({'url': 'x', 'expire': 253402300799});
    expect(edge.expire!.toUtc().year, 9999);
  });

  testWidgets('Settings shows the traffic, a bar and the end of each subscription', (tester) async {
    final s = fakeState();
    final settings = settingsJson();
    final soon = DateTime.now().add(const Duration(days: 3));
    settings['subscriptions'] = [
      {
        'url': 'https://sub.example.net/s/abc',
        'updated_at': 1795000000,
        'upload': 1 * _gb,
        'download': 4 * _gb,
        'total': 50 * _gb,
        'expire': _unix(DateTime.now().add(const Duration(days: 90))),
      },
      {'url': 'https://almost.example.org/sub', 'updated_at': 1795000000, 'download': 48 * _gb, 'total': 50 * _gb},
      {'url': 'https://short.example.org/sub', 'updated_at': 1795000000, 'expire': _unix(soon)},
      {'url': 'https://quiet.example.org/sub', 'updated_at': 1795000000},
    ];
    s.settings = LocalSettings.fromJson(settings);
    await pumpApp(tester, s, 'en', const Size(1264, 1400));
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    final usage = find.byKey(const ValueKey('usage-https://sub.example.net/s/abc'));
    await tester.dragUntilVisible(usage, find.byType(ListView).last, const Offset(0, -300));
    await tester.pump();

    expect(find.textContaining('5.0 GB of 50.0 GB used'), findsOneWidget);
    expect(find.textContaining('expires on'), findsNWidgets(2));
    final bar = tester.widget<LinearProgressIndicator>(
      find.descendant(of: usage, matching: find.byType(LinearProgressIndicator)),
    );
    expect(bar.value, closeTo(0.1, 1e-9));
    expect(bar.color, Pa.accent);

    // Near the end: the warning colour.
    final almost = find.byKey(const ValueKey('usage-https://almost.example.org/sub'));
    final almostBar = find.descendant(of: almost, matching: find.byType(LinearProgressIndicator));
    expect(tester.widget<LinearProgressIndicator>(almostBar).color, Pa.warning);
    final shortText = tester.widget<Text>(
      find.descendant(of: find.byKey(const ValueKey('usage-https://short.example.org/sub')), matching: find.byType(Text)),
    );
    expect(shortText.style?.color, Pa.warning);
    // A provider that said nothing: no line, no bar.
    expect(find.byKey(const ValueKey('usage-https://quiet.example.org/sub')), findsNothing);
  });
}
