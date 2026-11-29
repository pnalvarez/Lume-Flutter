import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/trail/home/push_prompt_dialog.dart';
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Push Prompt Dialog',
  name: 'Default',
  type: LumeButton,
)
Widget pushPromptDialogDefault(BuildContext context) {
  return Scaffold(
    body: Center(
      child: LumeButton(
        label: 'Abrir diálogo de notificação',
        onPressed: () => showPushPromptDialog(context),
      ),
    ),
  );
}
