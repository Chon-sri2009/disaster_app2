import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/report_categories.dart';
import '../l10n/l10n.dart';
import '../models/damage_report.dart';
import '../services/report_share.dart';
import '../services/storage_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/content_width.dart';
import '../widgets/notice_ui.dart';
import '../widgets/warning_banner.dart';

// Opens the phone's share sheet; swappable so tests need no platform.
typedef ShareReport = Future<void> Function(ShareParams params);

Future<void> _systemShare(ShareParams params) async {
  await SharePlus.instance.share(params);
}

// One saved report in full, so it can be read, copied out or removed later.
class ReportDetailScreen extends StatefulWidget {
  const ReportDetailScreen({
    super.key,
    required this.storage,
    required this.report,
    this.share = _systemShare,
  });

  final StorageService storage;
  final DamageReport report;
  final ShareReport share;

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  // One share or delete at a time.
  bool _busy = false;
  String? _problem;
  // Kept apart from _problem: a share that then fails must not hide that photos were left out.
  int _skipped = 0;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
      _skipped = 0;
    });
    // Built before any await, while the context is certainly alive.
    final text = reportShareText(
      widget.report,
      tr: context.tr,
      thai: context.isThai,
    );
    // iPad needs to know where the share sheet should point.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final copies = await widget.storage.shareCopies(widget.report);
      if (!mounted) return;
      setState(() => _skipped = copies.skipped);
      // Nothing is said afterwards: the app cannot know that anything arrived.
      await widget.share(
        ShareParams(
          text: text,
          files: copies.files.isEmpty
              ? null
              : [for (final f in copies.files) XFile(f.path)],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _problem = context.tr(
            th: 'แชร์ไม่สำเร็จ ลองอีกครั้ง', // DRAFT
            en: 'Could not share. Try again.', // DRAFT
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (_busy) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(
          context.tr(th: 'ลบรายงานนี้?', en: 'Delete this report?'), // DRAFT
        ),
        content: Text(
          context.tr(
            th: 'รายงานและรูปจะถูกลบจากเครื่องนี้ และกู้คืนไม่ได้', // DRAFT
            en:
                'The report and its photos will be removed from this phone. '
                'This cannot be undone.', // DRAFT
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr(th: 'ยกเลิก', en: 'Cancel')), // DRAFT
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: context.tokens.dangerInk,
            ),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline),
            label: Text(context.tr(th: 'ลบ', en: 'Delete')), // DRAFT
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.storage.deleteReport(widget.report.id);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = context.tr(
            th: 'ลบไม่สำเร็จ รายงานยังอยู่', // DRAFT
            en: 'Could not delete. The report is still here.', // DRAFT
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.tokens;
    final report = widget.report;
    final problem = _problem;
    final address = report.address;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.md,
            0,
            AppSpace.md,
            AppSpace.lg,
          ),
          child: ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RuledRow(
                  icon: reportCategories[report.category]?.icon ?? Icons.report,
                  title: reportCategoryName(report.category, context.tr),
                  titleStyle: theme.textTheme.titleLarge,
                ),
                RuledRow(
                  icon: Icons.schedule,
                  title: thaiDateTime(report.createdAt, thai: context.isThai),
                  titleStyle: theme.textTheme.bodyMedium,
                ),
                if (address != null)
                  RuledRow(
                    icon: Icons.home_outlined,
                    title: address,
                    titleStyle: theme.textTheme.bodyMedium,
                  ),
                if (report.note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: Text(report.note, style: theme.textTheme.bodyMedium),
                  ),
                for (final path in report.photoPaths)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: _Photo(storage: widget.storage, path: path),
                  ),
                const SizedBox(height: AppSpace.lg),
                WarningBanner(
                  message: context.tr(
                    th: 'บันทึกในเครื่องนี้เท่านั้น ไม่มีใครได้รับแจ้ง', // DRAFT
                    en: 'Saved on this phone only. No one is told.', // DRAFT
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  context.tr(
                    th: 'ถ้าลบแอปหรือโทรศัพท์หาย รายงานจะหายด้วย กดแชร์เพื่อเก็บสำเนาไว้', // DRAFT
                    en:
                        'Removing the app or losing the phone loses your reports. '
                        'Share a copy to keep.', // DRAFT
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
                if (_skipped > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: WarningBanner(
                      kind: BannerKind.error,
                      message: context.tr(
                        th: 'มี $_skipped รูปที่เตรียมไม่ได้ จึงไม่ได้แชร์', // DRAFT
                        en: _skipped == 1
                            ? '1 photo could not be prepared and was not shared.' // DRAFT
                            : '$_skipped photos could not be prepared and were not shared.', // DRAFT
                      ),
                    ),
                  ),
                if (problem != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.md),
                    child: WarningBanner(
                      kind: BannerKind.error,
                      message: problem,
                    ),
                  ),
                const SizedBox(height: AppSpace.md),
                FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.share),
                  label: Text(context.tr(th: 'แชร์', en: 'Share')), // DRAFT
                ),
                const SizedBox(height: AppSpace.md),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: t.dangerInk,
                    side: BorderSide(color: t.dangerInk),
                  ),
                  onPressed: _busy ? null : _delete,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(
                    context.tr(th: 'ลบรายงาน', en: 'Delete report'), // DRAFT
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// One photo at full width; a lost file says so in words.
class _Photo extends StatelessWidget {
  const _Photo({required this.storage, required this.path});

  final StorageService storage;
  final String path;

  @override
  Widget build(BuildContext context) {
    final missing = Row(
      children: [
        const Icon(Icons.broken_image, size: AppIconSize.lg),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Text(
            context.tr(
              th: 'เปิดรูปนี้ไม่ได้',
              en: 'This photo cannot be opened',
            ), // DRAFT
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
    final file = storage.photoFile(path);
    if (file == null) return missing;
    return Semantics(
      image: true,
      label: context.tr(
        th: 'รูปที่แนบกับรายงานนี้',
        en: 'Photo attached to this report',
      ),
      child: Image.file(
        file,
        cacheWidth:
            (math.min(
                      MediaQuery.sizeOf(context).width,
                      AppSize.contentMaxWidth,
                    ) *
                    MediaQuery.devicePixelRatioOf(context))
                .round(),
        fit: BoxFit.fitWidth,
        errorBuilder: (context, error, stack) => missing,
      ),
    );
  }
}
