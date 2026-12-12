import 'package:flutter/material.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';
import 'package:lume_design_system/molecules/badges/amount_badge.dart';
import 'package:lume_design_system/molecules/tiles/checklist_row.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(
  path: '[Lume]/[Components]/Checklist row',
  name: 'States',
  type: ChecklistRow,
)
Widget checklistRowStates(BuildContext context) {
  final title = context.knobs.string(label: 'Title', initialValue: 'Task');

  return Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(AppSpacings.xl2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChecklistRow(
            title: title,
            done: false,
            trailing: const AmountBadge(text: '+2', icon: Icons.bolt_rounded),
            onTap: () {},
          ),
          const SizedBox(height: AppSpacings.m),
          ChecklistRow(
            title: title,
            done: true,
            trailing: const AmountBadge(text: '+25'),
            onTap: () {},
          ),
          const SizedBox(height: AppSpacings.m),
          ChecklistRow(title: title, done: false),
        ],
      ),
    ),
  );
}
