import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../data/report_categories.dart';
import '../l10n/l10n.dart';
import '../models/damage_report.dart';

// What leaves the phone when a person shares a saved report. Coordinates never do: they are not
// in the text, and photos are redrawn so their EXIF (which can hold GPS) is dropped.

// `tr` is context.tr and `thai` picks the date's calendar; passed in so this stays pure.
String reportShareText(
  DamageReport report, {
  required String Function({required String th, required String en}) tr,
  required bool thai,
}) => [
  reportCategoryName(report.category, tr),
  thaiDateTime(report.createdAt, thai: thai),
  ?report.address,
  if (report.note.isNotEmpty) report.note,
  tr(
    th: 'บันทึกของผู้ใช้เอง ไม่ใช่เอกสารทางราชการ', // DRAFT
    en: 'My own record, not an official document.', // DRAFT
  ),
].join('\n');

// Decodes the picture (which applies its EXIF orientation) and writes only the pixels back as a
// PNG. A very large one is shrunk to `maxSide` so it cannot run the phone out of memory. Throws
// if it is not a picture that can be decoded.
Future<Uint8List> stripMetadata(Uint8List bytes, {int maxSide = 2560}) async {
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    // Giving one side only keeps the shape.
    getTargetSize: (width, height) => math.max(width, height) <= maxSide
        ? const ui.TargetImageSize()
        : width >= height
        ? ui.TargetImageSize(width: maxSide)
        : ui.TargetImageSize(height: maxSide),
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
