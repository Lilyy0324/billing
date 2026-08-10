import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/mobile.dart';
import '../../utils/date_utils.dart';
import '../../utils/formatters.dart';
import 'mobile_status_badge.dart';

/// A handset summary card.
///
/// Used where a table row would be too cramped — search results, the
/// dashboard's recent-stock strip, and the confirmation panel that
/// appears after a scan during billing.
///
/// Purchase price and profit are never shown here. This widget appears on
/// staff-facing screens, so it carries only the selling price.
class MobileCard extends StatelessWidget {
  final Mobile mobile;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showThumbnail;
  final bool isSelected;
  final bool compact;

  const MobileCard({
    super.key,
    required this.mobile,
    this.onTap,
    this.trailing,
    this.showThumbnail = true,
    this.isSelected = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      color: isSelected
          ? theme.colorScheme.primary.withValues(alpha: .05)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: .5)
              : theme.colorScheme.outline,
          width: isSelected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: EdgeInsets.all(compact ? 11 : 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showThumbnail) ...[
                _Thumbnail(mobile: mobile, size: compact ? 40 : 50),
                SizedBox(width: compact ? 11 : 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            mobile.shortName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: compact ? 13 : 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        MobileStatusBadge(
                          status: mobile.status,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (mobile.variant.trim().isNotEmpty) mobile.variant,
                        if (mobile.color.trim().isNotEmpty) mobile.color,
                        if (mobile.batteryHealth != null)
                          'Battery ${mobile.batteryHealth}%',
                      ].join(' · '),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 11.5 : 12.5,
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: .62),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 3,
                      children: [
                        _MetaChip(
                          icon: Icons.qr_code_2,
                          text: mobile.internalId,
                          isMono: true,
                        ),
                        if (mobile.imei1.isNotEmpty)
                          _MetaChip(
                            icon: Icons.tag,
                            text: mobile.imei1,
                            isMono: true,
                          ),
                        if (!compact)
                          _MetaChip(
                            icon: Icons.event_outlined,
                            text: AppDateUtils.formatDate(
                              mobile.purchaseDate,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.money(mobile.sellingPrice),
                    style: TextStyle(
                      fontSize: compact ? 14 : 16,
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(height: 6),
                    trailing!,
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final Mobile mobile;
  final double size;

  const _Thumbnail({required this.mobile, required this.size});

  @override
  Widget build(BuildContext context) {
    final hasPhoto = (mobile.imagePath ?? '').trim().isNotEmpty;

    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: mobile.status.color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        Icons.smartphone,
        size: size * 0.5,
        color: mobile.status.color,
      ),
    );

    if (!hasPhoto) return placeholder;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.file(
        File(mobile.imagePath!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        // A photo whose file has been moved or deleted must not break
        // the row; fall back to the icon.
        errorBuilder: (_, _, _) => placeholder,
        cacheWidth: (size * 3).round(),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isMono;

  const _MetaChip({
    required this.icon,
    required this.text,
    this.isMono = false,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: .5);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 11,
            color: color,
            letterSpacing: isMono ? 0.3 : 0,
            fontFeatures:
                isMono ? const [FontFeature.tabularFigures()] : null,
          ),
        ),
      ],
    );
  }
}
