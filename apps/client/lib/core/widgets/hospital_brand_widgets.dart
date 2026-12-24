import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../domain/models/staff_user.dart';
import '../../features/profile/providers/avatar_providers.dart';
import '../theme/app_theme.dart';

/// Official BVDKKH Message rounded-square app logo derived from the
/// Khanh Hoa General Hospital emblem.
class HospitalAppLogo extends StatelessWidget {
  const HospitalAppLogo({
    super.key,
    this.size = 40,
    this.radius = 10,
  });

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        'assets/images/app_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'BVDKKH-Message logo',
      ),
    );
  }
}

/// Official circular seal of Khanh Hoa General Hospital used on the login
/// brand header and institutional surfaces.
class HospitalOfficialSeal extends StatelessWidget {
  const HospitalOfficialSeal({
    super.key,
    this.size = 84,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/hospital_emblem.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          semanticLabel: 'Huy hiệu Bệnh viện Đa khoa Khánh Hòa',
        ),
      ),
    );
  }
}

/// Quiet 3-segment horizontal brand bar matching the three emblem colors:
/// Ocean Royal Blue, Healing Leaf Green, and Medical Crimson.
class HospitalTricolorBar extends StatelessWidget {
  const HospitalTricolorBar({
    super.key,
    this.width = 96,
    this.height = 3,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: const Row(
          children: [
            Expanded(flex: 5, child: ColoredBox(color: AppTheme.primaryBlue)),
            Expanded(flex: 3, child: ColoredBox(color: AppTheme.leafGreen)),
            Expanded(flex: 2, child: ColoredBox(color: AppTheme.crimsonUrgent)),
          ],
        ),
      ),
    );
  }
}

/// Desktop keyboard shortcut keycap tag (signature detail from DESIGN.md).
class KeycapBadge extends StatelessWidget {
  const KeycapBadge(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: p.border),
      ),
      child: Text(
        label,
        style: AppTheme.tabular(
          TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: p.inkMuted,
          ),
        ),
      ),
    );
  }
}

/// Quiet shift presence indicator dot + Vietnamese label.
class ShiftPresenceBadge extends StatelessWidget {
  const ShiftPresenceBadge(this.status, {super.key});

  final PresenceStatus status;

  static Color colorOf(PresenceStatus status, [HospitalPalette? palette]) {
    final p = palette ?? HospitalPalette.light;
    return switch (status) {
      PresenceStatus.online => p.leafGreenDot,
      PresenceStatus.onDuty => p.amberDot,
      PresenceStatus.busy => p.crimsonDot,
      PresenceStatus.offline => p.inkMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (dotColor, textColor, label) = switch (status) {
      PresenceStatus.online => (p.leafGreenDot, p.leafGreenInk, 'Trực tuyến'),
      PresenceStatus.onDuty => (p.amberDot, p.amberInk, 'Đang trực ca'),
      PresenceStatus.busy => (p.crimsonDot, p.crimsonInk, 'Bận'),
      PresenceStatus.offline => (p.inkMuted, p.inkMuted, 'Ngoại tuyến'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

/// Shared 8px-radius filter chip used consistently across Chat, Org, Admin, and Settings.
class HospitalFilterChip extends StatelessWidget {
  const HospitalFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.urgentTone = false,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool urgentTone;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = selected
        ? (urgentTone ? p.crimsonSoft : p.primarySoft)
        : p.surface;
    final borderColor = selected
        ? (urgentTone ? p.crimsonBorder : p.primary)
        : p.border;
    final fg = selected
        ? (urgentTone ? p.crimsonInk : p.primary)
        : p.inkSecondary;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Quiet 6px-radius metadata/status/permission tag for cards and rows.
class HospitalMetaTag extends StatelessWidget {
  const HospitalMetaTag({
    super.key,
    required this.label,
    this.dotColor,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.tabular = false,
  });

  final String label;
  final Color? dotColor;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textStyle = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: foregroundColor ?? p.inkSecondary,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? p.surfaceSubtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor ?? p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: tabular ? AppTheme.tabular(textStyle) : textStyle,
          ),
        ],
      ),
    );
  }
}

/// Shared 64px top page header bar across Directory, Calls, and Admin modules.
class HospitalPageHeader extends StatelessWidget {
  const HospitalPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      color: p.surface,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: p.inkPrimary,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: AppTheme.tabular(
                      TextStyle(
                        fontSize: 13,
                        color: p.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 16),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Reusable hospital staff avatar that loads versioned bytes from
/// [avatarCacheProvider], falls back to clean initials, and optionally
/// renders an 8–12px presence status dot.
class StaffAvatarWidget extends ConsumerWidget {
  const StaffAvatarWidget({
    super.key,
    required this.userId,
    required this.fullName,
    this.avatarVersion = 0,
    this.size = 40,
    this.presence,
    this.dotBorderColor,
    this.borderRadius,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String userId;
  final String fullName;
  final int avatarVersion;
  final double size;
  final PresenceStatus? presence;
  final Color? dotBorderColor;
  final double? borderRadius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(avatarCacheProvider);
    final bytes = avatarVersion > 0
        ? cache[AvatarCacheController.cacheKey(userId, avatarVersion)]
        : null;

    if (avatarVersion > 0 && bytes == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(avatarCacheProvider.notifier)
            .ensureLoaded(userId, avatarVersion);
      });
    }

    final p = context.palette;
    final initial = fullName.trim().isNotEmpty
        ? fullName.trim().characters.first.toUpperCase()
        : 'B';
    final bg = backgroundColor ?? p.primarySoft;
    final fg = foregroundColor ?? p.primary;

    final avatarContent = bytes != null
        ? Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _InitialsBox(
              initial: initial,
              size: size,
              bg: bg,
              fg: fg,
            ),
          )
        : _InitialsBox(initial: initial, size: size, bg: bg, fg: fg);

    final clipped = borderRadius != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius!),
            child: avatarContent,
          )
        : ClipOval(child: avatarContent);

    if (presence == null) {
      return SizedBox(width: size, height: size, child: clipped);
    }

    final dotSize = (size * 0.28).clamp(8.0, 12.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          clipped,
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: ShiftPresenceBadge.colorOf(presence!, p),
                shape: BoxShape.circle,
                border: Border.all(
                  color: dotBorderColor ?? p.surface,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InitialsBox extends StatelessWidget {
  const _InitialsBox({
    required this.initial,
    required this.size,
    required this.bg,
    required this.fg,
  });

  final String initial;
  final double size;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: bg,
      child: Text(
        initial,
        style: TextStyle(
          color: fg,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
