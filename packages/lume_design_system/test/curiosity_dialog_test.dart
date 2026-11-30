import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/organisms/dialogs/curiosity_dialog.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: lumeLightTheme(),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('renders copy and closes via the button', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _wrap(
        CuriosityDialog(
          eyebrow: 'Eyebrow',
          title: 'Title',
          paragraph: 'Paragraph body',
          closeLabel: 'Close',
          onClose: () => closed++,
        ),
      ),
    );

    expect(find.text('Eyebrow'), findsOneWidget);
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Paragraph body'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.text('Close'));
    expect(closed, 1);
  });

  testWidgets('falls back to a gradient when the image fails', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CuriosityDialog(
          title: 'Title',
          paragraph: 'Paragraph',
          closeLabel: 'Close',
          imageUrl: 'http://invalid.invalid/none.png',
          onClose: () {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Title'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('is 70% of the screen height and scrolls long content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        CuriosityDialog(
          title: 'Title',
          paragraph: List.filled(80, 'Long paragraph text.').join(' '),
          closeLabel: 'Close',
          onClose: () {},
        ),
      ),
    );

    final size = tester.getSize(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ClipRRect),
      ),
    );
    expect(size.height, closeTo(800 * 0.7, 0.01));
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
