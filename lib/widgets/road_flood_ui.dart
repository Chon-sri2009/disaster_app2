import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/road_flood.dart';
import '../theme/app_tokens.dart';

// DEMO road-flood layer: how each class looks and is worded. Every class is icon + word +
// colour + line style, never colour alone. No data is neutral grey, never green (hard rule 1).
class RoadStyle {
  const RoadStyle({
    required this.cls,
    required this.icon,
    required this.color,
    required this.onColor,
    required this.width,
    required this.dashed,
    required this.dotted,
  });

  final RoadFloodClass cls;
  final IconData icon;
  final Color color;
  // Icon colour on the marker disc.
  final Color onColor;
  final double width;
  // Mild is dashed, no data is dotted, clear and severe are solid (severe is the thickest).
  final bool dashed;
  final bool dotted;
}

RoadStyle roadStyleOf(AppTokens t, RoadFloodClass c) => switch (c) {
  RoadFloodClass.noData => RoadStyle(
    cls: c,
    icon: Icons.help_outline,
    color: t.mark,
    onColor: t.surface,
    width: AppRoadLine.noData,
    dashed: false,
    dotted: true,
  ),
  RoadFloodClass.clear => RoadStyle(
    cls: c,
    icon: Icons.check_circle,
    color: t.tier(AlertTier.safe).rule,
    onColor: t.tier(AlertTier.safe).onColor,
    width: AppRoadLine.clear,
    dashed: false,
    dotted: false,
  ),
  RoadFloodClass.mild => RoadStyle(
    cls: c,
    icon: Icons.warning,
    color: t.tier(AlertTier.warning).rule,
    onColor: t.tier(AlertTier.warning).onColor,
    width: AppRoadLine.mild,
    dashed: true,
    dotted: false,
  ),
  RoadFloodClass.severe => RoadStyle(
    cls: c,
    icon: Icons.block,
    color: t.tier(AlertTier.danger).rule,
    onColor: t.tier(AlertTier.danger).onColor,
    width: AppRoadLine.severe,
    dashed: false,
    dotted: false,
  ),
};

extension RoadFloodWords on BuildContext {
  // DRAFT: Thai and English class words, owner to approve.
  String roadWord(RoadFloodClass c) => switch (c) {
    RoadFloodClass.noData => tr(th: 'ไม่มีข้อมูล', en: 'No data'),
    RoadFloodClass.clear => tr(th: 'ปลอดน้ำท่วม', en: 'Clear'),
    RoadFloodClass.mild => tr(th: 'น้ำท่วมเล็กน้อย', en: 'Mild flooding'),
    RoadFloodClass.severe => tr(th: 'น้ำท่วมหนัก', en: 'Severe flooding'),
  };

  // DRAFT: the owner's own words, "Flooding nearby: stock up on food and avoid the area."
  // Shown only for a clear road with a flooded road within the radius. No other advice text.
  String get roadNearFloodNotice => tr(
    th: 'มีน้ำท่วมใกล้เคียง: ควรเตรียมอาหารไว้และเลี่ยงพื้นที่นั้น', // DRAFT
    en: 'Flooding nearby: stock up on food and avoid the area.', // DRAFT
  );

  // DRAFT: banner while the demo layer is shown.
  String get roadDemoBanner => tr(
    th: 'ตัวอย่าง: ข้อมูลถนนจำลอง ไม่ใช่ข้อมูลจริง', // DRAFT
    en: 'DEMO: sample road data, not real', // DRAFT
  );

  String get roadLegendTitle => tr(
    th: 'สถานะถนน (ตัวอย่าง)', // DRAFT
    en: 'Road status (demo)', // DRAFT
  );
}

// DRAFT: legend toggle words (screen reader and tooltip).
extension RoadLegendWords on BuildContext {
  String get roadLegendShow =>
      tr(th: 'แสดงคำอธิบาย', en: 'Show legend'); // DRAFT
  String get roadLegendHide =>
      tr(th: 'ซ่อนคำอธิบาย', en: 'Hide legend'); // DRAFT
}

// The legend: a title row that is also a >= 48 dp toggle, and when open a 2x2 grid of cells.
// Every cell has the same three columns (icon disc, fixed-width line swatch, word), so the
// words start at the same x in both columns of the grid.
class RoadLegend extends StatefulWidget {
  const RoadLegend({super.key, this.initiallyExpanded = true});

  // Short maps start collapsed to the title row so the legend does not hide the map.
  final bool initiallyExpanded;

  @override
  State<RoadLegend> createState() => _RoadLegendState();
}

class _RoadLegendState extends State<RoadLegend> {
  late bool _open = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    const classes = RoadFloodClass.values;
    Widget cell(RoadFloodClass c) => Expanded(
      child: _LegendRow(
        key: ValueKey('road-legend-${c.name}'),
        style: roadStyleOf(t, c),
        word: context.roadWord(c),
      ),
    );
    return Semantics(
      container: true,
      label: context.roadLegendTitle,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.mark, width: AppStroke.frame),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                expanded: _open,
                label: _open ? context.roadLegendHide : context.roadLegendShow,
                excludeSemantics: true,
                child: InkWell(
                  key: const ValueKey('road-legend-toggle'),
                  onTap: () => setState(() => _open = !_open),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSize.tapTarget,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.roadLegendTitle,
                            style: theme.textTheme.labelMedium,
                          ),
                        ),
                        Icon(_open ? Icons.expand_more : Icons.expand_less),
                      ],
                    ),
                  ),
                ),
              ),
              if (_open) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    cell(classes[0]),
                    const SizedBox(width: AppSpace.sm),
                    cell(classes[1]),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    cell(classes[2]),
                    const SizedBox(width: AppSpace.sm),
                    cell(classes[3]),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({super.key, required this.style, required this.word});

  final RoadStyle style;
  final String word;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: RoadDisc(
            style: style,
            size: AppIconSize.md,
            iconSize: AppIconSize.sm - AppSpace.xs,
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        // Same fixed width for every class, so the word column lines up.
        ExcludeSemantics(
          child: SizedBox(
            width: AppSize.legendSwatch,
            height: AppIconSize.md,
            child: CustomPaint(
              key: ValueKey('road-legend-swatch-${style.cls.name}'),
              painter: _LineSwatch(style),
            ),
          ),
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Text(word, style: Theme.of(context).textTheme.labelMedium),
        ),
      ],
    );
  }
}

// A short horizontal line in the class's own style: solid, dashed, dotted, or thick.
class _LineSwatch extends CustomPainter {
  _LineSwatch(this.style);

  final RoadStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = style.color
      ..strokeWidth = style.width
      ..strokeCap = style.dotted ? StrokeCap.round : StrokeCap.butt;
    if (!style.dashed && !style.dotted) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    final on = style.dashed ? AppRoadLine.mildDashPx[0] : 0.1;
    final gap = style.dashed ? AppRoadLine.mildDashPx[1] : style.width * 2;
    for (var x = 0.0; x < size.width; x += on + gap) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + on).clamp(0, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LineSwatch old) =>
      old.style.color != style.color || old.style.cls != style.cls;
}

// The round icon marker: coloured disc (grey ring for no data) with the class icon.
class RoadDisc extends StatelessWidget {
  const RoadDisc({
    super.key,
    required this.style,
    required this.size,
    required this.iconSize,
  });

  final RoadStyle style;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final noData = style.cls == RoadFloodClass.noData;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: noData ? t.surface : style.color,
        border: Border.all(
          color: noData ? t.mark : t.surface,
          width: AppStroke.frame,
        ),
      ),
      child: Icon(
        style.icon,
        size: iconSize,
        color: noData ? t.inkMuted : style.onColor,
      ),
    );
  }
}

// Compact map notices: a smaller icon and tighter padding and lines. Owner asked for very small
// notices under the map (2026-12-06), so text is 12 sp here, below the 16 sp rule.
const double _bannerIcon = 14;
const double _bannerPadV = 1;
TextStyle? _bannerText(BuildContext context) =>
    Theme.of(context).textTheme.labelMedium?.copyWith(fontSize: 12, height: 1.15);

// The banner shown whenever the demo layer is on the map. Its own widget, not a WarningBanner,
// so it is never mistaken for the map's offline or error notice.
class RoadDemoBanner extends StatelessWidget {
  const RoadDemoBanner({super.key});

  @override
  Widget build(BuildContext context) =>
      RoadMapNote(icon: Icons.science_outlined, text: context.roadDemoBanner);
}

// One neutral icon + words strip over the map, in the DEMO banner's style (never red).
class RoadMapNote extends StatelessWidget {
  const RoadMapNote({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: t.ink, width: AppStroke.frame),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm,
            vertical: _bannerPadV,
          ),
          child: Row(
            children: [
              ExcludeSemantics(child: Icon(icon, size: _bannerIcon)),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(text, style: _bannerText(context))),
            ],
          ),
        ),
      ),
    );
  }
}

// The near-flood notice, shown under the DEMO banner whenever a clear road is near flooding.
// Icon + word + warning colour. Uses the DRAFT owner text unchanged, no extra advice words.
class RoadNearFloodNotice extends StatelessWidget {
  const RoadNearFloodNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final warn = t.tier(AlertTier.warning);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.surface,
          border: Border.all(color: warn.rule, width: AppStroke.frame),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.sm,
            vertical: AppSpace.xs,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(Icons.warning, size: _bannerIcon, color: warn.rule),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  context.roadNearFloodNotice,
                  style: _bannerText(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
