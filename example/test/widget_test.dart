import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_route_inspector_example/main.dart';

void main() {
  testWidgets('home loads and can push then pop Profile', (WidgetTester tester) async {
    await tester.pumpWidget(const RouteInspectorExampleApp());

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Push named ProfileScreen'), findsOneWidget);

    await tester.tap(find.text('Push named ProfileScreen'));
    await tester.pumpAndSettle();

    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Pop'));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
  });
}
