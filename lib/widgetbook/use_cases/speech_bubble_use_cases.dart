import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/molecules/bubbles/speech_bubble.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  path: '[Lume]/[Components]/Speech bubble',
  name: 'Default',
  type: SpeechBubble,
)
Widget speechBubbleDefault(BuildContext context) {
  final message = context.knobs.string(
    label: 'Message',
    initialValue: 'Welcome back!',
  );

  return Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(AppSpacings.xl2),
      child: SpeechBubble(
        avatar: const CircleAvatar(child: Icon(Icons.person_rounded)),
        message: message,
      ),
    ),
  );
}
