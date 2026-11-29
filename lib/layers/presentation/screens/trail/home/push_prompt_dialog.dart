import 'package:flutter/material.dart';
import 'package:lume/common/strings/curiosity_strings.dart';
import 'package:lume_design_system/atoms/typography/typography.dart' as typ;
import 'package:lume_design_system/molecules/buttons/lume_button.dart';
import 'package:lume_design_system/organisms/dialogs/lume_dialog.dart';

/// Pre-permission dialog for the daily curiosity notification. Asking first
/// matters on iOS, where the system prompt can only be shown once.
///
/// Returns `true` for "Permitir" and `false` for "Agora não". Not
/// dismissible by barrier or back, so every outcome is an explicit answer.
Future<bool> showPushPromptDialog(BuildContext context) async {
  final cs = Theme.of(context).colorScheme;
  final allowed = await showLumeDialog<bool>(
    context: context,
    tone: LumeDialogTone.neutral,
    barrierDismissible: false,
    title: curiosityPushPromptTitle,
    content: Text(
      curiosityPushPromptBody,
      style: typ.body4Light.copyWith(color: cs.onSurface),
    ),
    actions: [
      Builder(
        builder: (dialogContext) => LumeButton(
          label: curiosityPushPromptAllow,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ),
      Builder(
        builder: (dialogContext) => LumeButton(
          label: curiosityPushPromptNotNow,
          type: LumeButtonType.outlined,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
      ),
    ],
  );
  return allowed ?? false;
}
