import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'progress.dart';

/// Base surface used by every card in the app.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = Insets.card,
    this.onTap,
    this.onLongPress,
    this.color,
    this.borderColor,
    this.radius = Radii.lg,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: color ?? p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: borderColor ?? p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Rounded square with a tinted background and an icon.
class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, required this.color, this.size = 36});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.52),
    );
  }
}

/// Card with an icon + title header, used for dashboard sections.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.child,
    this.trailing,
    this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final Color accent;
  final Widget child;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, color: accent, size: 32),
              gap12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.textTheme.titleSmall),
                    if (subtitle != null)
                      Text(subtitle!, style: context.textTheme.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
              if (trailing == null && onTap != null)
                Icon(Icons.chevron_right_rounded, color: context.palette.textTertiary),
            ],
          ),
          gap16,
          child,
        ],
      ),
    );
  }
}

/// Shows a value against a target with an animated bar.
class ProgressCard extends StatelessWidget {
  const ProgressCard({
    super.key,
    required this.title,
    required this.valueLabel,
    required this.progress,
    required this.icon,
    required this.accent,
    this.caption,
    this.onTap,
    this.trailing,
  });

  final String title;
  final String valueLabel;
  final String? caption;
  final double progress;
  final IconData icon;
  final Color accent;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, color: accent, size: 32),
              gap12,
              Expanded(child: Text(title, style: context.textTheme.titleSmall)),
              if (trailing != null) trailing!,
            ],
          ),
          gap16,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(valueLabel, style: context.textTheme.headlineSmall),
              ),
              Text(
                '${(progress.clamp(0, 1) * 100).round()}%',
                style: context.textTheme.labelMedium?.copyWith(color: accent),
              ),
            ],
          ),
          if (caption != null) ...[
            gap4,
            Text(caption!, style: context.textTheme.bodySmall),
          ],
          gap12,
          AnimatedProgressBar(value: progress, color: accent),
        ],
      ),
    );
  }
}

/// Compact metric: big value + small label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.icon,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final String value;
  final String label;
  final Color? color;
  final IconData? icon;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: color ?? context.palette.textSecondary),
              gap4,
            ],
            Text(
              value,
              style: context.textTheme.titleLarge?.copyWith(color: color),
            ),
          ],
        ),
        gap4,
        Text(label, style: context.textTheme.bodySmall),
      ],
    );
  }
}
