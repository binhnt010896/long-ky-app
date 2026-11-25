import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:viet_su/widgets/scroll_chrome.dart';

void main() {
  Color background(WidgetTester tester) {
    final box = tester.widget<AnimatedContainer>(
      find.byKey(const ValueKey<String>('scroll-chrome-background')),
    );
    return (box.decoration! as BoxDecoration).color!;
  }

  Future<void> pump(
    WidgetTester tester, {
    Object? pageKey,
    VoidCallback? onScrolled,
    VoidCallback? onContentTap,
  }) =>
      tester.pumpWidget(MaterialApp(
        home: ScrollChrome(
          pageKey: pageKey,
          onScrolled: onScrolled,
          bar: const SizedBox(height: 56, child: Text('bar')),
          body: ListView(
            padding: EdgeInsets.zero,
            children: <Widget>[
              GestureDetector(
                onTap: onContentTap,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(height: 2000),
              ),
            ],
          ),
        ),
      ));

  testWidgets('the bar is clear at the top and solid once scrolled',
      (tester) async {
    await pump(tester);
    expect(background(tester).a, 0);

    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(background(tester).a, greaterThan(0.9));
    expect(background(tester).r, closeTo(VSColors.lacquerVoid.r, 0.01));

    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(background(tester).a, 0);
  });

  testWidgets('a new page clears the bar', (tester) async {
    await pump(tester, pageKey: 'a');
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await pump(tester, pageKey: 'b');
    await tester.pumpAndSettle();
    expect(background(tester).a, 0);
  });

  testWidgets('scrolling is reported, and a tap beside the buttons gets through',
      (tester) async {
    var scrolled = 0;
    var tapped = 0;
    await pump(
      tester,
      onScrolled: () => scrolled++,
      onContentTap: () => tapped++,
    );
    await tester.tapAt(const Offset(400, 20));
    expect(tapped, 1);
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scrolled, greaterThan(0));
  });
}
