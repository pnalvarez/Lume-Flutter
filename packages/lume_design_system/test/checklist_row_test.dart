import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/molecules/badges/amount_badge.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: lumeLightTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('ChecklistRow', () {
    testWidgets('pending shows empty circle and fires onTap', (tester) async {
      var taps = 0;
      final row = ChecklistRow(title: 'Task', done: false, onTap: () => taps++);
      await tester.pumpWidget(_wrap(row));
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsOneWidget);
      await tester.tap(find.text('Task'));
      expect(taps, 1);
    });

    testWidgets('done shows check and strikes the title', (tester) async {
      const row = ChecklistRow(title: 'Task', done: true);
      await tester.pumpWidget(_wrap(row));
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      final text = tester.widget<Text>(find.text('Task'));
      expect(text.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('renders the trailing widget', (tester) async {
      const row = ChecklistRow(
        title: 'Task',
        done: false,
        trailing: AmountBadge(text: '+3'),
      );
      await tester.pumpWidget(_wrap(row));
      expect(find.text('+3'), findsOneWidget);
    });

    testWidgets('meets the minimum touch height', (tester) async {
      const row = ChecklistRow(title: 'Task', done: false);
      await tester.pumpWidget(_wrap(row));
      final size = tester.getSize(find.byType(ChecklistRow));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });
}
