import 'package:flutter/material.dart';
import 'package:lume/common/strings/trail_strings.dart';
import 'package:lume_design_system/organisms/dialogs/curiosity_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _title = 'O Egito antigo tinha férias';
const _paragraph =
    'Os trabalhadores que construíram as pirâmides tinham dias de folga '
    'regulares e festivais ao longo do ano. Registros em papiro mostram '
    'ausências justificadas por cerveja, doença e até aniversários.';

CuriosityDialog _dialog({String? imageUrl}) => CuriosityDialog(
  eyebrow: trailHomeCuriosityEyebrow,
  title: _title,
  paragraph: _paragraph,
  imageUrl: imageUrl,
  closeLabel: trailHomeCuriosityClose,
  onClose: () {},
);

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Curiosity Dialog',
  name: 'No image (gradient)',
  type: CuriosityDialog,
)
Widget curiosityDialogNoImage(BuildContext context) => _dialog();

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Curiosity Dialog',
  name: 'Image failed (gradient fallback)',
  type: CuriosityDialog,
)
Widget curiosityDialogBrokenImage(BuildContext context) =>
    _dialog(imageUrl: 'https://invalid.invalid/missing.jpg');
