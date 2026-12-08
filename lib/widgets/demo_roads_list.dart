import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/demo_road_station.dart';
import '../models/road_flood.dart';
import '../services/demo_roads_service.dart';
import '../theme/app_tokens.dart';
import 'notice_ui.dart';
import 'road_flood_ui.dart';

// Lines shared by this list and the map pins, so both say the same thing.
extension DemoRoadFeedWords on BuildContext {
  String demoReplayLine(DateTime at) => tr(
    th: 'ข้อมูลย้อนหลัง ไม่ใช่ตอนนี้: ${stamp(at)}', // DRAFT
    en: 'Past readings, not now: ${stamp(at)}', // DRAFT
  );

  String get demoFailedLine => tr(
    th: 'เชื่อมต่อเซิร์ฟเวอร์ตัวอย่างไม่ได้ รายการอาจเก่า', // DRAFT
    en: 'Cannot reach the demo server. This list may be old.', // DRAFT
  );
}

// DEMO ONLY: the owner's simulated flooded roads, listed by name. Stations with a position are
// also pins on the map; the rest appear only here. Every row is icon + word + name, never
// colour alone, and the DEMO tag is always above the list.
class DemoRoadsList extends StatelessWidget {
  const DemoRoadsList({super.key, required this.service});

  final DemoRoadsService service;

  // Worst first. Clear rows are listed too: a station set to clear is a simulated answer.
  static int _rank(RoadFloodClass c) => switch (c) {
    RoadFloodClass.severe => 0,
    RoadFloodClass.mild => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final roads = [...service.roads]
          ..sort(
            (a, b) => _rank(
              service.shownLevel(a),
            ).compareTo(_rank(service.shownLevel(b))),
          );
        return Section(
          title: context.tr(
            th: 'ถนนที่จำลองน้ำท่วม (${roads.length})', // DRAFT
            en: 'Simulated flooded roads (${roads.length})', // DRAFT
          ),
          children: [
            const SizedBox(height: AppSpace.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Tag(context.roadDemoBanner, icon: Icons.science_outlined),
            ),
            if (service.replayAt case final at?) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                context.demoReplayLine(at),
                key: const ValueKey('demo-roads-replay'),
                style: theme.textTheme.titleSmall,
              ),
            ],
            if (service.failed) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                context.demoFailedLine,
                key: const ValueKey('demo-roads-failed'),
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpace.sm),
            if (roads.isEmpty && service.loaded)
              Text(
                context.tr(
                  th: 'ยังไม่ได้ตั้งถนนจำลอง', // DRAFT
                  en: 'No simulated roads set yet.', // DRAFT
                ),
                key: const ValueKey('demo-roads-empty'),
                style: theme.textTheme.bodyMedium,
              )
            else if (roads.isNotEmpty) ...[
              Container(height: AppStroke.rule, color: t.hairline),
              for (final r in roads) _Row(r, service.shownLevel(r)),
            ],
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.r, this.level);

  final DemoRoadStation r;
  final RoadFloodClass level;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final theme = Theme.of(context);
    final style = roadStyleOf(t, level);
    final word = context.roadWord(level);
    return Semantics(
      container: true,
      label: '$word, ${r.road}, ${r.station}',
      child: ExcludeSemantics(
        child: Container(
          key: ValueKey('demo-road-${r.road}-${r.station}'),
          constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: t.hairline, width: AppStroke.rule),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RoadDisc(
                style: style,
                size: AppIconSize.md,
                iconSize: AppIconSize.sm - AppSpace.xs,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(word, style: theme.textTheme.titleSmall),
                    Text(r.road, style: theme.textTheme.bodyMedium),
                    Text(r.station, style: theme.textTheme.bodySmall),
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
