import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:lume_design_system/theme/lume_theme.dart';

void main() {
  testWidgets('SpeechBubble renders avatar and message', (tester) async {
    const bubble = SpeechBubble(avatar: Icon(Icons.star), message: 'Hello');
    await tester.pumpWidget(
      MaterialApp(
        theme: lumeLightTheme(),
        home: const Scaffold(body: Center(child: bubble)),
      ),
    );
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.text('Hello'), findsOneWidget);
  });
}
