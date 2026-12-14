import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import 'cards.dart';

/// A row describing a reminder, event or alert.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.icon,
    required this.title,
    required this.accent,
    this.subtitle,
    this.time,
    this.trailing,
    this.onTap,
    this.dense = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? time;
  final Color accent;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.md),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: dense ? 6 : 10),
        child: Row(
          children: [
            IconBadge(icon: icon, color: accent, size: dense ? 32 : 38),
            gap12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: context.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (time != null) ...[
              gap8,
              Text(time!, style: context.textTheme.labelMedium?.copyWith(color: p.textSecondary)),
            ],
            if (trailing != null) ...[gap8, trailing!],
          ],
        ),
      ),
    );
  }
}
