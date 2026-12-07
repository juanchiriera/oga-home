import 'package:oga/design_system/shape.dart';
import 'package:flutter/material.dart';

/// Default filled card: M3 CornerMedium (12 dp) via [CardTheme].
///
/// Use [CozyCard.hero] for empty-state / focal containers (CornerExtraLarge 28).
class CozyCard extends StatelessWidget {
  const CozyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  }) : _radius = M3Shape.medium;

  /// Emphasized container for empty states and single-topic callouts.
  const CozyCard.hero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  }) : _radius = M3Shape.extraLarge;

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double _radius;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius),
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );
  }
}

class CozyPrimaryButton extends StatelessWidget {
  const CozyPrimaryButton({
    super.key,
    required this.onPressed,
    required this.label,
    required this.icon,
    this.fullWidth = false,
  });

  final VoidCallback? onPressed;
  final String label;
  final IconData icon;

  /// When true, stretches to the parent's max width (e.g. form CTAs).
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
