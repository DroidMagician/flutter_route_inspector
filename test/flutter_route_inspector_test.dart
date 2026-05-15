import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_route_inspector/flutter_route_inspector.dart';

/// Widget type used to assert anonymous route labeling.
class ZAnonymousProfileTestPage extends StatelessWidget {
  const ZAnonymousProfileTestPage({super.key});

  @override
  Widget build(BuildContext context) => const Placeholder();
}

void main() {
  group('RouteNameResolver', () {
    const resolver = RouteNameResolver();

    test('uses RouteSettings.name when present', () {
      final route = MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'Home'),
        builder: (_) => const SizedBox(),
      );
      expect(resolver.resolve(route), 'Home');
    });

    test('without host context, anonymous MaterialPageRoute keeps route type', () {
      final route = MaterialPageRoute<void>(
        builder: (_) => const SizedBox(),
      );
      expect(resolver.resolve(route), contains('MaterialPageRoute'));
    });

    testWidgets('with host context, anonymous MaterialPageRoute uses page widget type', (
      WidgetTester tester,
    ) async {
      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              host = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final route = MaterialPageRoute<void>(
        builder: (_) => const ZAnonymousProfileTestPage(),
      );
      expect(resolver.resolve(route, host), 'ZAnonymousProfileTestPage');
    });

    testWidgets('PageRouteBuilder uses pageBuilder root widget type', (
      WidgetTester tester,
    ) async {
      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              host = c;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final route = PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) {
          return const ZAnonymousProfileTestPage();
        },
      );
      expect(resolver.resolve(route, host), 'ZAnonymousProfileTestPage');
    });

    test('reads name-like keys from Map arguments', () {
      final route = MaterialPageRoute<void>(
        settings: const RouteSettings(arguments: {'routeName': 'FromArgs'}),
        builder: (_) => const SizedBox(),
      );
      expect(resolver.resolve(route), 'FromArgs');
    });
  });

  group('RouteHistoryStore', () {
    test('exportAsPlainText includes events', () {
      final store = RouteHistoryStore(maxEvents: 10);
      store.recordEvent(
        RouteTransitionEvent(
          kind: RouteTransitionKind.push,
          timestamp: DateTime.utc(2026, 1, 1),
          fromRouteLabel: 'A',
          toRouteLabel: 'B',
        ),
      );
      expect(store.exportAsPlainText(), contains('[PUSH]'));
      expect(store.exportAsPlainText(), contains('A'));
    });

    test('auxiliaryLabel clears with clear()', () {
      final store = RouteHistoryStore(maxEvents: 10);
      store.setAuxiliaryLabel('HomeTab');
      expect(store.auxiliaryLabel, 'HomeTab');
      store.clear();
      expect(store.auxiliaryLabel, isNull);
    });
  });

  group('RouteTransitionEvent', () {
    test('describeForDisplay can omit screen time', () {
      final event = RouteTransitionEvent(
        kind: RouteTransitionKind.pop,
        timestamp: DateTime.utc(2026, 1, 1),
        fromRouteLabel: 'A',
        toRouteLabel: 'B',
        screenTimeMs: 1500,
      );
      expect(event.toString(), contains('[screen:'));
      expect(event.describeForDisplay(includeScreenTime: false), isNot(contains('[screen:')));
    });
  });
}
