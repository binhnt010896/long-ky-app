import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viet_su/state/unlock_store.dart';
import 'package:viet_su/widgets/art_viewer.dart';

void main() {
  const open = ValueKey<String>('art-view');
  const viewer = ValueKey<String>('art-viewer');

  Future<void> pump(WidgetTester tester, {required bool hidden}) =>
      tester.pumpWidget(ProviderScope(
        overrides: <Override>[
          artHiddenProvider.overrideWith((ref, key) => hidden),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ArtViewButton(visitKey: 'event:a', path: 'eras/a/hero.webp'),
          ),
        ),
      ));

  testWidgets('an open picture goes full screen and comes back', (tester) async {
    await pump(tester, hidden: false);
    await tester.tap(find.byKey(open));
    await tester.pumpAndSettle();
    expect(find.byKey(viewer), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byKey(viewer), findsNothing);
  });

  testWidgets('double-tapping zooms in, and again zooms out', (tester) async {
    await pump(tester, hidden: false);
    await tester.tap(find.byKey(open));
    await tester.pumpAndSettle();
    final picture = find.byType(InteractiveViewer);
    double scale() => tester
        .widget<InteractiveViewer>(picture)
        .transformationController!
        .value
        .getMaxScaleOnAxis();

    await tester.tap(picture);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(picture);
    await tester.pumpAndSettle();
    expect(scale(), 2.5);

    await tester.tap(picture);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(picture);
    await tester.pumpAndSettle();
    expect(scale(), 1);
  });

  testWidgets('a locked picture can not be opened', (tester) async {
    await pump(tester, hidden: true);
    expect(find.byKey(open), findsNothing);
  });
}
