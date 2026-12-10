import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/merge_body.dart';
import 'package:lume/layers/presentation/screens/merge/merge_state.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void _noop() {}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Loading',
  type: MergeBody,
)
Widget mergeBodyLoading(BuildContext context) {
  return const MergeBody(state: MergeState(), onBack: _noop);
}

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Ready',
  type: MergeBody,
)
Widget mergeBodyReady(BuildContext context) {
  return const MergeBody(
    state: MergeState(status: MergeStatus.ready),
    onBack: _noop,
  );
}
