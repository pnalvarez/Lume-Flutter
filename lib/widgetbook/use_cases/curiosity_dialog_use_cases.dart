import 'package:flutter/material.dart';
import 'package:lume/common/strings/trail_strings.dart';
import 'package:lume_design_system/organisms/dialogs/curiosity_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _title = 'O Egito antigo tinha férias';
const _paragraph =
    'Os trabalhadores que construíram as pirâmides tinham dias de folga '
    'regulares e festivais ao longo do ano. Registros em papiro mostram '
    'ausências justificadas por cerveja, doença e até aniversários.';

/// Public demo image (Great Pyramid of Giza, Wikimedia Commons) so Widgetbook
/// shows the photo background under the scrim.
const _demoImageUrl =
    'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e3/'
    'Kheops-Pyramid.jpg/960px-Kheops-Pyramid.jpg';

/// Never resolves quickly, so the dialog stays in its loading state.
const _slowImageUrl = 'https://httpstat.us/200?sleep=600000';

CuriosityDialog _dialog({String? imageUrl, String paragraph = _paragraph}) =>
    CuriosityDialog(
      eyebrow: trailHomeCuriosityEyebrow,
      title: _title,
      paragraph: paragraph,
      imageUrl: imageUrl,
      closeLabel: trailHomeCuriosityClose,
      onClose: () {},
    );

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Curiosity Dialog',
  name: 'With image',
  type: CuriosityDialog,
)
Widget curiosityDialogWithImage(BuildContext context) =>
    _dialog(imageUrl: _demoImageUrl);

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

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Curiosity Dialog',
  name: 'Long content (scrolls)',
  type: CuriosityDialog,
)
Widget curiosityDialogLongContent(BuildContext context) => _dialog(
  imageUrl: _demoImageUrl,
  paragraph: List.filled(12, _paragraph).join('\n\n'),
);

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Curiosity Dialog',
  name: 'Loading (spinner, text hidden)',
  type: CuriosityDialog,
)
Widget curiosityDialogLoading(BuildContext context) =>
    _dialog(imageUrl: _slowImageUrl);
