import 'package:flutter/material.dart';
import 'package:lume/layers/presentation/screens/merge/widgets/merge_order_card.dart';
import 'package:lume_design_system/atoms/spacing/spacings.dart';

/// The strip of open orders above the Merge board: up to [maxOrders] cards
/// side by side, each as wide as the others.
///
/// Bloc-free: it takes the orders and [onOrderPressed] only, which gets the
/// id of the tapped order. Orders past [maxOrders] are not shown; which ones
/// are open is decided by the caller. Cards keep their own height, so a card
/// with a short text is shorter than its neighbor.
class MergeOrderStrip extends StatelessWidget {
  const MergeOrderStrip({super.key, required this.orders, this.onOrderPressed});

  /// Most orders open at once.
  static const int maxOrders = 3;

  final List<MergeOrderCardUi> orders;

  /// Starts the delivery of the order with this id.
  final ValueChanged<String>? onOrderPressed;

  @override
  Widget build(BuildContext context) {
    final shown = orders.take(maxOrders).toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < shown.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacings.s),
          Expanded(
            child: MergeOrderCard(
              order: shown[i],
              onTap: onOrderPressed == null
                  ? null
                  : () => onOrderPressed!(shown[i].id),
            ),
          ),
        ],
      ],
    );
  }
}
