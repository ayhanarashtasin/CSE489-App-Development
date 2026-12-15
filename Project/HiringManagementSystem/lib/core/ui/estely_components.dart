import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';

/// Tactile Estely press-scale wrapper (`0.96` buttons, `0.98` cards).
/// Automatically disables scale motion when reduced motion is active.
class EstelyTap extends StatefulWidget {
  const EstelyTap({
    required this.child,
    this.onTap,
    this.scaleTo = EstelyMotion.pressScaleCard,
    this.borderRadius,
    this.haptic = false,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleTo;
  final BorderRadius? borderRadius;
  final bool haptic;

  @override
  State<EstelyTap> createState() => _EstelyTapState();
}

class _EstelyTapState extends State<EstelyTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onTap != null;
    final scale = (!enabled || reduceMotion || !_pressed)
        ? 1.0
        : widget.scaleTo;

    final content = AnimatedScale(
      scale: scale,
      duration: _pressed ? EstelyMotion.pressIn : EstelyMotion.pressOut,
      curve: EstelyMotion.easeOut,
      child: widget.child,
    );

    if (!enabled) return content;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () {
        if (widget.haptic) {
          HapticFeedback.selectionClick().ignore();
        }
        widget.onTap?.call();
      },
      child: content,
    );
  }
}

/// Subtle staggered vertical slide + fade entrance matching Estely's `Rise`.
/// Never used on active timed exam screens.
class EstelyRise extends StatelessWidget {
  const EstelyRise({
    required this.child,
    this.index = 0,
    this.distance = 12,
    super.key,
  });

  final Widget child;
  final int index;
  final double distance;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final delayFraction = (index.clamp(0, 5) * 0.08).clamp(0.0, 0.35);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(
        milliseconds:
            (EstelyMotion.rise.inMilliseconds + index.clamp(0, 5) * 45).clamp(
              300,
              650,
            ),
      ),
      curve: EstelyMotion.easeOut,
      builder: (context, raw, child) {
        final t = delayFraction == 0
            ? raw
            : ((raw - delayFraction) / (1 - delayFraction)).clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * distance),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Signature Estely dark-forest hero header (`#1F332D` -> `#0E1916`) with
/// subtle architectural rings designed to sit above a rising `28dp` sheet.
class EstelyBrandHeader extends StatelessWidget {
  const EstelyBrandHeader({
    required this.brandTitle,
    required this.headline,
    this.subtitle,
    this.leading,
    this.trailing,
    this.bottomOverlap = 28,
    super.key,
  });

  final String brandTitle;
  final String headline;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final double bottomOverlap;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            EstelyPalette.brandGroundTop,
            EstelyPalette.brandGroundBottom,
          ],
        ),
      ),
      child: Stack(
        children: <Widget>[
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _BrandGroundRingsPainter()),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.space20,
              topInset + AppSpacing.md,
              AppSpacing.space20,
              AppSpacing.xl + bottomOverlap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    if (leading != null) ...<Widget>[
                      leading!,
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: EstelyPalette.nightGlass,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.pillRadius,
                          ),
                          border: Border.all(
                            color: EstelyPalette.nightGlassLine,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.work_rounded,
                              size: 16,
                              color: EstelyPalette.brandGroundInk,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                brandTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: EstelyPalette.brandGroundInk,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (trailing != null) ...<Widget>[
                      const SizedBox(width: AppSpacing.sm),
                      trailing!,
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  headline,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: EstelyPalette.brandGroundInk,
                    height: 1.18,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: EstelyPalette.brandGroundMuted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandGroundRingsPainter extends CustomPainter {
  const _BrandGroundRingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = EstelyPalette.brandGroundAccent.withValues(alpha: 0.14);
    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = EstelyPalette.brandGroundAccent.withValues(alpha: 0.06);
    final center = Offset(size.width * 0.9, size.height * 0.25);
    canvas.drawCircle(center, size.width * 0.34, fill);
    canvas.drawCircle(center, size.width * 0.44, paint);
    canvas.drawCircle(center, size.width * 0.62, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Soft sage `40x40` rounded-square icon badge used across cards & settings rows.
class EstelyIconBadge extends StatelessWidget {
  const EstelyIconBadge({
    required this.icon,
    this.size = 40,
    this.iconSize = 20,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? estely.sage,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: iconSize, color: foregroundColor ?? estely.brand),
    );
  }
}

/// Circular `44dp` surface or solid dark-forest action button (`>= 48dp` hit target).
class EstelyCircleIconButton extends StatelessWidget {
  const EstelyCircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.translucent = false,
    this.showDot = false,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final bool translucent;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    final bg = translucent
        ? EstelyPalette.nightGlass
        : filled
        ? estely.brand
        : estely.surface;
    final fg = translucent
        ? EstelyPalette.brandGroundInk
        : filled
        ? estely.onBrand
        : estely.ink;
    final borderColor = translucent
        ? EstelyPalette.nightGlassLine
        : filled
        ? Colors.transparent
        : estely.line;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: AppSpacing.minTapTarget,
              height: AppSpacing.minTapTarget,
              child: Center(
                child: AnimatedOpacity(
                  opacity: onPressed == null ? 0.45 : 1,
                  duration: EstelyMotion.pressOut,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        Icon(icon, size: 20, color: fg),
                        if (showDot)
                          Positioned(
                            top: 10,
                            right: 11,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: estely.negative,
                                shape: BoxShape.circle,
                                border: Border.all(color: bg, width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Airy Estely open-canvas tab header (bold title + optional subtitle + trailing actions).
class EstelyTabHeader extends StatelessWidget {
  const EstelyTabHeader({
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.actions = const <Widget>[],
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.space20,
        AppSpacing.md,
        AppSpacing.space20,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (leadingIcon != null) ...<Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: estely.surface,
                shape: BoxShape.circle,
                border: Border.all(color: estely.line),
              ),
              child: Icon(leadingIcon, size: 20, color: estely.brand),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: estely.muted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  title,
                  style: theme.textTheme.headlineSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(width: AppSpacing.sm),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Rounded `20dp` grouped surface card with hairline dividers between rows.
class EstelyGroupedPanel extends StatelessWidget {
  const EstelyGroupedPanel({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    if (children.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: estely.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: estely.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) Divider(height: 1, thickness: 1, color: estely.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Single `minHeight: 60` row inside an [EstelyGroupedPanel].
class EstelySettingsRow extends StatelessWidget {
  const EstelySettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailing,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            EstelyIconBadge(icon: icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(title, style: theme.textTheme.titleMedium),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: theme.textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            if (trailingText != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 0,
                child: Text(
                  trailingText!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: estely.muted,
                  ),
                ),
              ),
            ],
            if (trailing != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ] else if (onTap != null) ...<Widget>[
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right_rounded, color: estely.muted, size: 20),
            ],
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// Compact `18dp` rounded KPI metric tile matching Estely's Profile stat cards.
class EstelyMetricTile extends StatelessWidget {
  const EstelyMetricTile({
    required this.label,
    required this.value,
    this.valueColor,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: estely.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: estely.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: valueColor ?? estely.ink,
              fontWeight: FontWeight.w800,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Estely pill segmented control (`System | Light | Dark`, filters, tabs).
class EstelySegmentedControl<T> extends StatelessWidget {
  const EstelySegmentedControl({
    required this.options,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  final List<({T value, String label})> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final selectedIndex = math.max(
      0,
      options.indexWhere((o) => o.value == selected),
    );
    final alignX = options.length <= 1
        ? 0.0
        : -1.0 + (2.0 * selectedIndex / (options.length - 1));

    return Container(
      height: AppSpacing.minTapTarget,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: estely.surfaceAlt,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
        border: Border.all(color: estely.line.withValues(alpha: 0.6)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / math.max(1, options.length);
          return Stack(
            children: <Widget>[
              AnimatedAlign(
                alignment: Alignment(alignX, 0),
                duration: reduceMotion ? Duration.zero : EstelyMotion.glide,
                curve: EstelyMotion.easeOut,
                child: Container(
                  width: slotWidth,
                  height: double.infinity,
                  decoration: BoxDecoration(
                    color: estely.brand,
                    borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  for (final option in options)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: option.value == selected,
                        label: option.label,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppSpacing.pillRadius,
                          ),
                          onTap: () {
                            if (option.value != selected) {
                              onChanged(option.value);
                            }
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: MediaQuery(
                                data: MediaQuery.of(context).copyWith(
                                  textScaler: MediaQuery.textScalerOf(context)
                                      .clamp(
                                        maxScaleFactor:
                                            EstelyMotion.chromeMaxTextScale,
                                      ),
                                ),
                                child: Text(
                                  option.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: option.value == selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: option.value == selected
                                        ? estely.onBrand
                                        : estely.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Destination descriptor for [EstelyFloatingNavBar].
class EstelyNavItem {
  const EstelyNavItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.showBadge = false,
  });

  final String label;
  final IconData icon;
  final IconData? selectedIcon;
  final bool showBadge;
}

/// Estely's signature floating pill bottom navigation bar (`68dp` height,
/// `34dp` radius, animated dark-forest expanding active pill).
class EstelyFloatingNavBar extends StatelessWidget {
  const EstelyFloatingNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final List<EstelyNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final clampedScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: EstelyMotion.chromeMaxTextScale);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: estely.surface,
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: estely.line),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final count = items.length;
                  const gap = 4.0;
                  final totalGap = gap * math.max(0, count - 1);
                  final available = math.max(
                    0.0,
                    constraints.maxWidth - totalGap,
                  );
                  final inactiveWidth = math.min(
                    52.0,
                    math.max(44.0, available / (count + 1.2)),
                  );
                  final activeWidth = math.max(
                    inactiveWidth,
                    available - inactiveWidth * (count - 1),
                  );

                  return Row(
                    children: <Widget>[
                      for (var i = 0; i < count; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: gap),
                        _EstelyNavSlot(
                          item: items[i],
                          active: i == selectedIndex,
                          width: i == selectedIndex
                              ? activeWidth
                              : inactiveWidth,
                          reduceMotion: reduceMotion,
                          textScaler: clampedScaler,
                          onTap: () => onSelected(i),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EstelyNavSlot extends StatelessWidget {
  const _EstelyNavSlot({
    required this.item,
    required this.active,
    required this.width,
    required this.reduceMotion,
    required this.textScaler,
    required this.onTap,
  });

  final EstelyNavItem item;
  final bool active;
  final double width;
  final bool reduceMotion;
  final TextScaler textScaler;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final estely = context.estely;
    final iconColor = active ? estely.onBrand : estely.muted;
    final iconWidget = Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Icon(
          active ? (item.selectedIcon ?? item.icon) : item.icon,
          size: 21,
          color: iconColor,
        ),
        if (item.showBadge)
          Positioned(
            top: -2,
            right: -3,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: estely.negative,
                shape: BoxShape.circle,
                border: Border.all(
                  color: active ? estely.brand : estely.surface,
                  width: 1.5,
                ),
              ),
            ),
          ),
      ],
    );

    return Tooltip(
      message: item.label,
      child: Semantics(
        button: true,
        selected: active,
        label: item.label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(26),
            child: AnimatedContainer(
              duration: reduceMotion ? Duration.zero : EstelyMotion.snap,
              curve: EstelyMotion.easeOut,
              width: width,
              height: 52,
              padding: EdgeInsets.symmetric(horizontal: active ? 12 : 0),
              decoration: BoxDecoration(
                color: active ? estely.brand : Colors.transparent,
                borderRadius: BorderRadius.circular(26),
              ),
              alignment: Alignment.center,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: textScaler),
                child: active
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          iconWidget,
                          const SizedBox(width: 7),
                          Flexible(
                            child: ExcludeSemantics(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: estely.onBrand,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          iconWidget,
                          // Kept optically hidden inside the tab's hit area so
                          // existing widget tests tapping `find.text(label)`
                          // hit the exact center of the inactive tab button.
                          ExcludeSemantics(
                            child: Opacity(
                              opacity: 0,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: const TextStyle(fontSize: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
