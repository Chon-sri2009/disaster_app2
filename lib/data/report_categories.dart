import 'package:flutter/material.dart';

// Reports store the key, so a report keeps its meaning if the language is switched later.
const reportCategories = {
  'flooded_road': (th: 'ถนนน้ำท่วม', en: 'Flooded road', icon: Icons.flood),
  'damaged_building': (
    th: 'อาคารเสียหาย',
    en: 'Damaged building',
    icon: Icons.domain_disabled,
  ),
  'no_power': (th: 'ไฟฟ้าดับ', en: 'No power', icon: Icons.power_off),
  'no_water': (
    th: 'น้ำประปาไม่ไหล',
    en: 'No water',
    icon: Icons.format_color_reset,
  ),
};

// Older reports saved the English name itself; those are shown as they are. `tr` is
// context.tr, passed in so the share text can stay a pure function.
String reportCategoryName(
  String category,
  String Function({required String th, required String en}) tr,
) {
  final c = reportCategories[category];
  return c == null ? category : tr(th: c.th, en: c.en);
}
