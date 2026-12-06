import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/alert_level.dart';
import '../theme/app_tokens.dart';

// Posted-notice widgets: flat, square and ruled. Colour is only ever state; every state also
// carries an icon and a word. All strings come in as parameters.

// Plain screen title on the ground, with an optional trailing action (kept at 48 dp).
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(
    this.title, {
    super.key,
    this.trailing,
    this.compact = false,
    this.maxTextScale,
  });

  final String title;
  final Widget? trailing;

  // Caps how far the user's text scale grows this title (22 sp x 1.5 wrapped to three lines in
  // Thai at 360 dp). Body text is never capped; null keeps the full scale.
  final double? maxTextScale;

  // Short screens and large text: a smaller title with less padding, so the content under it
  // keeps its room.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 0 : AppSpace.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  textScaler: switch (maxTextScale) {
                    final cap? => MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: cap),
                    null => null,
                  },
                  style: compact
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.sm),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

// A title over a hairline rule, then plain children. Space above, no box.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.children = const [],
    this.ruleColor,
    this.titleColor,
  });

  final String title;
  final List<Widget> children;

  // A thick rule above the title to mark a group (Guide's first aid); the word still carries
  // the meaning. titleColor is for text on the ground, so it must be an on-ground colour.
  final Color? ruleColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ruleColor != null)
            SizedBox(
              height: AppStroke.accent,
              child: ColoredBox(
                key: const ValueKey('section-rule'),
                color: ruleColor!,
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              top: ruleColor == null ? 0 : AppSpace.sm,
              bottom: AppSpace.sm,
            ),
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: titleColor),
              ),
            ),
          ),
          Container(height: AppStroke.rule, color: t.hairline),
          ...children,
        ],
      ),
    );
  }
}

// One list row: a bare icon, title, optional subtitle and trailing, a hairline under it.
class RuledRow extends StatelessWidget {
  const RuledRow({
    super.key,
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.semanticLabel,
    this.selected,
    this.titleStyle,
    this.subtitleStyle,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  final String title;
  final IconData? icon;

  // Replaces the icon (a step number, say). Use one or the other.
  final Widget? leading;

  // Override the default row title / subtitle styles (a big phone number, a sentence).
  final TextStyle? titleStyle;
  final TextStyle? subtitleStyle;

  // Start for rows of running text (numbered steps), so the number sits by the first line.
  final CrossAxisAlignment crossAxisAlignment;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  // Replaces the spoken text of the whole row when the visible words alone are not enough.
  final String? semanticLabel;

  // Set for a row that is one choice of a group (language, theme): spoken as chosen or not. The
  // row itself shows the choice with its own check icon, never colour alone.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final row = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: t.hairline, width: AppStroke.rule),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          // The trailing mark takes only the width it needs, up to half the row (a long tag
          // wraps there), so the title keeps the rest and Thai titles wrap late.
          child: LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: crossAxisAlignment,
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: AppSpace.md),
                ] else if (icon != null) ...[
                  Icon(icon, size: AppIconSize.md, color: t.mark),
                  const SizedBox(width: AppSpace.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: titleStyle ?? text.titleSmall),
                      if (subtitle != null)
                        Text(subtitle!, style: subtitleStyle ?? text.bodySmall),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: AppSpace.sm),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                    child: trailing!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    final tappable = onTap == null
        ? row
        : InkWell(onTap: onTap, hoverColor: t.pressed, child: row);
    return Semantics(
      container: true,
      button: onTap != null,
      selected: selected,
      inMutuallyExclusiveGroup: selected == null ? null : true,
      label: semanticLabel,
      // Own tap action where excludeSemantics hides the InkWell's, so a screen reader can still
      // activate the row. Unlabelled rows keep the InkWell's own node (it carries the words).
      onTap: semanticLabel != null ? onTap : null,
      excludeSemantics: semanticLabel != null,
      child: tappable,
    );
  }
}

// A square-cornered label: optional icon plus a word. Outlined by default; pass onColor to fill
// it with color. Wraps rather than shrinks.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.icon, this.color, this.onColor});

  final String label;
  final IconData? icon;
  final Color? color;
  final Color? onColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final edge = color ?? t.mark;
    final filled = onColor != null;
    final fg = onColor ?? t.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: filled ? edge : edge.withValues(alpha: 0.12),
        border: Border.all(color: edge, width: AppStroke.rule),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.sm,
          vertical: AppSpace.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, size: AppIconSize.sm, color: fg),
              const SizedBox(width: AppSpace.xs),
            ],
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Vertical level gauge: one continuous bar split into four equal zones by tick lines, danger at
// the top and the lowest tier at the bottom (water rises). Zones up to the current one are
// filled (the water has reached them), the current zone is solid with a thick ink frame, and a
// pointer beside the bar points at it. A null level (no data) leaves the bar empty and shows no
// pointer: never a level. The level word beside it carries the meaning, so screen readers skip
// this. It stretches to the height it is given.
class LevelGauge extends StatelessWidget {
  const LevelGauge({
    super.key,
    required this.level,
    this.outline,
    this.fill,
    this.stretch = false,
    this.minStep = AppSize.gaugeStep,
  });

  final AlertLevel? level;

  // Overrides for use on a filled slab, where the tier colour would vanish.
  final Color? outline;
  final Color? fill;

  // True where the parent gives a finite height (the slab does): the zones share it. False
  // keeps each zone at its minimum height.
  final bool stretch;

  // Smallest height of one zone.
  final double minStep;

  // Width of the pointer and its gap to the bar.
  static const double _pointer = 10;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final edge = outline ?? t.ink;
    final steps = AlertLevel.values.reversed.toList();
    Widget slot(Widget child) => stretch
        ? Expanded(child: child)
        : SizedBox(height: minStep, child: child);
    return ExcludeSemantics(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minStep * 4),
        child: SizedBox(
          width: AppSize.gaugeWidth + _pointer,
          height: stretch ? null : minStep * 4,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: AppSize.gaugeWidth,
                child: DecoratedBox(
                  key: const ValueKey('gauge-bar'),
                  decoration: BoxDecoration(
                    border: Border.all(color: edge, width: AppStroke.frame),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final step in steps)
                        slot(_zone(t, step, edge, first: step == steps.first)),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: _pointer,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final step in steps)
                      slot(
                        step == level
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: CustomPaint(
                                  key: const ValueKey('gauge-pointer'),
                                  size: const Size(_pointer, _pointer * 1.6),
                                  painter: _PointerPainter(edge),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _zone(
    AppTokens t,
    AlertLevel step,
    Color edge, {
    required bool first,
  }) {
    final current = step == level;
    final reached = level != null && step.index <= level!.index;
    final solid = fill ?? t.styleFor(step).rule;
    return Container(
      key: ValueKey('gauge-${step.name}${current ? '-filled' : ''}'),
      decoration: BoxDecoration(
        color: current
            ? solid
            : (reached ? solid.withValues(alpha: 0.35) : null),
        border: current
            ? Border.all(color: edge, width: AppStroke.accent)
            : (first
                  ? null
                  : Border(
                      top: BorderSide(color: edge, width: AppStroke.rule),
                    )),
      ),
    );
  }
}

// A small left-pointing triangle: it touches the bar and points at the current zone.
class _PointerPainter extends CustomPainter {
  const _PointerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height / 2)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.color != color;
}

// At large text the big display words (level word, SOS) use 0.8 x their 40 sp base: 32 sp.
const double _largeTextWordScale = 0.8;

// The Home level slab, edge to edge. Quiet tiers (safe, watch, no data) sit on the ground under a
// thick rule; warning and danger fill with the tier colour. No data is neutral: never green,
// never red.
class LevelSlab extends StatelessWidget {
  const LevelSlab({
    super.key,
    required this.level,
    required this.label,
    required this.advice,
    required this.sources,
    required this.posted,
    this.step,
    this.area,
    this.compact = false,
  });

  final AlertLevel? level;
  final String label;
  final String? step;
  final String advice;
  final List<String> sources;
  final String posted;

  // Spoken only; part of the one screen-reader sentence.
  final String? area;

  // Short screens and large text: less padding above and below, so the advice stays in view.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final style = level == null ? null : t.styleFor(level!);
    final loud = level == AlertLevel.warning || level == AlertLevel.danger;
    final watch = level == AlertLevel.watch;
    final ink = loud ? style!.onColor : t.ink;
    final muted = loud ? style!.onColor : t.inkMuted;
    final wordColor = loud ? style!.onColor : (style?.onGround ?? t.ink);
    final ruleColor = style?.rule ?? t.mark;
    final icon = style?.icon ?? Icons.sensors_off;
    final iconColor = loud || watch
        ? style!.onColor
        : (style?.onGround ?? t.mark);
    final glyph = Icon(icon, size: AppIconSize.lg, color: iconColor);
    return Semantics(
      container: true,
      liveRegion: true,
      // DRAFT (Phase R, owner to approve): the spoken sentence is now area, tier word, step, advice,
      // sources (one per sentence); the posted time was dropped from it, see below.
      // The posted time is not in this label: a live region re-reads on every change, and the
      // time moves on each refresh. It is its own node below, read on focus.
      label:
          '${area == null ? '' : '$area, '}$label. ${step ?? ''} '
          '$advice. ${sources.join('. ')}',
      child: AnimatedContainer(
        duration: context.motion(AppMotion.base),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: compact ? AppSpace.sm : AppSpace.md,
        ),
        decoration: BoxDecoration(
          color: loud ? style!.color : t.ground,
          border: loud
              ? null
              : Border(
                  top: BorderSide(color: ruleColor, width: AppStroke.slab),
                ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: LevelGauge(
                  level: level,
                  stretch: true,
                  minStep: compact
                      ? AppSize.gaugeStepCompact
                      : AppSize.gaugeStep,
                  outline: loud ? style!.onColor : null,
                  fill: loud ? style!.onColor : null,
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (watch)
                                Container(
                                  key: const ValueKey('watch-icon-block'),
                                  padding: const EdgeInsets.all(AppSpace.xs),
                                  color: style!.color,
                                  child: glyph,
                                )
                              else
                                glyph,
                              const SizedBox(width: AppSpace.sm),
                              Expanded(
                                child: Text(
                                  label,
                                  // Large text: a fixed 32 sp word, not 60, so it does not
                                  // fill half the screen (still well over 16 sp).
                                  textScaler: context.textScale >=
                                          AppSize.compactTextScale
                                      ? const TextScaler.linear(
                                          _largeTextWordScale,
                                        )
                                      : null,
                                  style: text.displayMedium?.copyWith(
                                    color: wordColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (step != null)
                            Text(
                              step!,
                              style: text.bodySmall?.copyWith(color: muted),
                            ),
                          SizedBox(height: compact ? AppSpace.xs : AppSpace.sm),
                          Text(
                            advice,
                            style: text.bodyLarge?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: compact ? AppSpace.xs : AppSpace.sm),
                          for (final line in sources)
                            Text(
                              line,
                              style: text.bodySmall?.copyWith(color: muted),
                            ),
                        ],
                      ),
                    ),
                    Semantics(
                      container: true,
                      label: posted,
                      child: ExcludeSemantics(
                        child: Text(
                          posted,
                          style: text.bodySmall?.copyWith(color: muted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// The SOS bar: a full-width square red bar. Hold about 1.5 s while a bar fills along its base,
// with haptics, to confirm. A short tap does nothing. Screen readers confirm with long-press.
// Logic follows SosHoldButton.
class SosBar extends StatefulWidget {
  const SosBar({
    super.key,
    required this.onConfirmed,
    required this.busy,
    required this.height,
    required this.hint,
    this.semanticLabel,
    this.semanticHint,
  });

  final VoidCallback onConfirmed;
  final bool busy;

  // Minimum height; it grows if the hint needs more room at large text.
  final double height;
  final String hint;
  final String? semanticLabel;
  final String? semanticHint;

  @override
  State<SosBar> createState() => _SosBarState();
}

class _SosBarState extends State<SosBar> with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: AppMotion.sosHold,
    reverseDuration: AppMotion.base,
  )..addStatusListener(_onStatus);

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    HapticFeedback.heavyImpact();
    widget.onConfirmed();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hold.value = 0;
    });
  }

  // Where the finger went down. The bar is pinned in a scrolling page, so a drag that starts
  // here is a scroll, not a hold: past the touch slop the hold is cancelled.
  Offset? _downAt;

  void _down(Offset at) {
    if (widget.busy) return;
    _downAt = at;
    HapticFeedback.mediumImpact();
    _hold.forward();
  }

  void _move(Offset at) {
    final start = _downAt;
    if (start == null) return;
    if ((at - start).distance > kTouchSlop) {
      _downAt = null;
      _release();
    }
  }

  void _release() {
    if (_hold.isCompleted || _hold.isDismissed) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _hold.value = 0;
    } else {
      _hold.reverse();
    }
  }

  void _confirmFromScreenReader() {
    if (widget.busy) return;
    HapticFeedback.heavyImpact();
    widget.onConfirmed();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final track = t.onDanger.withValues(alpha: 0.3);
    // Large text: a 32 sp SOS word, a hint capped at 1.2 x (about 20 sp) and less padding, so the
    // pinned bar stays near its normal height. The hold target is the whole bar, so it stays big.
    final large = context.textScale >= AppSize.compactTextScale;
    return Semantics(
      button: true,
      enabled: !widget.busy,
      label: widget.semanticLabel ?? 'SOS',
      hint: widget.semanticHint,
      onLongPress: widget.busy ? null : _confirmFromScreenReader,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (e) => _down(e.position),
        onPointerMove: (e) => _move(e.position),
        onPointerUp: (_) {
          _downAt = null;
          _release();
        },
        onPointerCancel: (_) {
          _downAt = null;
          _release();
        },
        child: Container(
          constraints: BoxConstraints(minHeight: widget.height),
          color: t.danger,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.all(large ? AppSpace.sm : AppSpace.md),
                child: Row(
                  children: [
                    Text(
                      'SOS',
                      textScaler: large
                          ? const TextScaler.linear(_largeTextWordScale)
                          : null,
                      style: text.displayMedium?.copyWith(color: t.onDanger),
                    ),
                    SizedBox(width: large ? AppSpace.sm : AppSpace.md),
                    Expanded(
                      child: Text(
                        widget.hint,
                        textScaler: large
                            ? MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.2)
                            : null,
                        style: text.titleSmall?.copyWith(color: t.onDanger),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: AppSize.sosBar,
                child: widget.busy
                    ? LinearProgressIndicator(
                        minHeight: AppSize.sosBar,
                        color: t.onDanger,
                        backgroundColor: track,
                      )
                    : AnimatedBuilder(
                        animation: _hold,
                        builder: (context, _) => LinearProgressIndicator(
                          value: _hold.value,
                          minHeight: AppSize.sosBar,
                          color: t.onDanger,
                          backgroundColor: track,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
