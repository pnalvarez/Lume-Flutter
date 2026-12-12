import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume/common/strings/merge_strings.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_hud.dart';
import 'package:lume_design_system/molecules/buttons/lume_icon_button.dart';

Widget _host(Widget child, {double width = 360}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

LumeIconButton _rechargeButton(WidgetTester tester) {
  return tester.widget<LumeIconButton>(find.byType(LumeIconButton));
}

void main() {
  group('MergeHud.formatAmount', () {
    test('keeps numbers below a thousand as they are', () {
      expect(MergeHud.formatAmount(0), '0');
      expect(MergeHud.formatAmount(7), '7');
      expect(MergeHud.formatAmount(999), '999');
    });

    test('puts a dot between thousands', () {
      expect(MergeHud.formatAmount(1000), '1.000');
      expect(MergeHud.formatAmount(12345), '12.345');
      expect(MergeHud.formatAmount(9876543), '9.876.543');
    });

    test('shows a negative value as zero', () {
      expect(MergeHud.formatAmount(-5), '0');
    });
  });

  group('MergeHud', () {
    testWidgets('shows energy against the cap and the coins', (tester) async {
      await tester.pumpWidget(_host(const MergeHud(energy: 64, coins: 120)));
      expect(find.text(mergeHudEnergy), findsOneWidget);
      expect(find.text('64'), findsOneWidget);
      expect(find.text('/ 100'), findsOneWidget);
      expect(find.text(mergeHudCoins), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
    });

    testWidgets('energy above the cap shows its real value', (tester) async {
      await tester.pumpWidget(_host(const MergeHud(energy: 135, coins: 0)));
      expect(find.text('135'), findsOneWidget);
      expect(find.text('/ 100'), findsOneWidget);
    });

    testWidgets('large numbers are grouped', (tester) async {
      await tester.pumpWidget(
        _host(const MergeHud(energy: 12345, coins: 9876543)),
      );
      expect(find.text('12.345'), findsOneWidget);
      expect(find.text('9.876.543'), findsOneWidget);
    });

    testWidgets('large numbers on a narrow screen do not overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const MergeHud(energy: 12345, coins: 9876543), width: 240),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the recharge button calls onRechargePressed', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(
        _host(
          MergeHud(energy: 64, coins: 0, onRechargePressed: () => pressed++),
        ),
      );
      await tester.tap(find.byType(LumeIconButton));
      expect(pressed, 1);
    });

    testWidgets('the recharge button is outlined while there is energy', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const MergeHud(energy: 64, coins: 0)));
      expect(
        _rechargeButton(tester).variant,
        LumeIconButtonVariant.outline,
      );
      expect(_rechargeButton(tester).tooltip, mergeHudRecharge);
    });

    testWidgets('no energy highlights the recharge button', (tester) async {
      await tester.pumpWidget(_host(const MergeHud(energy: 0, coins: 0)));
      expect(_rechargeButton(tester).variant, LumeIconButtonVariant.filled);
    });

    test('energyEmpty and energyOverCap follow the amounts', () {
      expect(const MergeHud(energy: 0, coins: 0).energyEmpty, isTrue);
      expect(const MergeHud(energy: 1, coins: 0).energyEmpty, isFalse);
      expect(const MergeHud(energy: 100, coins: 0).energyOverCap, isFalse);
      expect(const MergeHud(energy: 101, coins: 0).energyOverCap, isTrue);
    });
  });
}
