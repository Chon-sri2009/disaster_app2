import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../data/report_categories.dart';
import '../l10n/l10n.dart';
import '../models/damage_report.dart';
import '../services/location_service.dart';
import '../services/place_lookup.dart';
import '../services/storage_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/content_width.dart';
import '../widgets/notice_ui.dart';
import '../widgets/warning_banner.dart';
import 'report_detail_screen.dart';
import 'settings_screen.dart';

// Screen pixels for a size in dp: photos are decoded no bigger than they are shown.
int _pixels(BuildContext context, double dp) =>
    (dp * MediaQuery.devicePixelRatioOf(context)).round();

// Report screen: a ruled damage-report form (category, note, photo, GPS) and the saved reports.
class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    required this.storage,
    required this.location,
    this.pickPhoto,
  });

  final StorageService storage;
  final LocationService location;

  // Returns the picked file's path; null uses the camera or gallery. Swappable for tests.
  final Future<String?> Function(ImageSource source)? pickPhoto;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

// Holds the form fields: category, note, photo paths and GPS position.
class _ReportScreenState extends State<ReportScreen> {
  static const _maxPhotos = 5;

  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  final _addressController = TextEditingController();
  final _picker = ImagePicker();

  String? _category;
  final List<String> _photos = [];
  bool _saving = false;
  bool _saveFailed = false;
  bool _opening = false;
  LatLng? _point;
  String? _locationMessage;
  bool _locationIsError = false;
  bool _locating = false;

  @override
  void dispose() {
    _noteController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // Shows a short message at the bottom of the screen.
  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<String?> _pickFromDevice(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 1280,
      imageQuality: 80,
    );
    return file?.path;
  }

  // Opens the camera or gallery; a missing permission or camera shows a message.
  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final pick = widget.pickPhoto ?? _pickFromDevice;
      final path = await pick(source);
      if (!mounted || path == null || _photos.length >= _maxPhotos) return;
      setState(() => _photos.add(path));
    } catch (_) {
      if (mounted) {
        _toast(
          context.tr(
            th: 'เปิดกล้องหรือคลังภาพไม่ได้',
            en: 'Could not open the camera or photo library.',
          ),
        );
      }
    }
  }

  // Reads GPS and stores the point (or the error) for the form. Save waits for this, so a late
  // answer can never land on a different report; it always ends, so Save cannot stay blocked.
  Future<void> _useLocation() async {
    if (_locating || _saving) return;
    setState(() => _locating = true);
    LocationResult result;
    Place? place;
    try {
      // Long enough to read a permission question; GPS and the address have shorter limits.
      result = await widget.location.getCurrent().timeout(
        const Duration(seconds: 60),
      );
      final point = result.point;
      // The address is only a suggestion: the person can correct it or type their own below.
      if (point != null) place = await widget.location.describe(point);
    } on TimeoutException {
      result = const LocationResult(issue: LocationIssue.timeout);
    } catch (_) {
      result = const LocationResult(issue: LocationIssue.unknown);
    }
    if (!mounted) return;
    if (place != null && !place.isEmpty) {
      _addressController.text = context.placeText(place);
    }
    setState(() {
      _locating = false;
      _point = result.point;
      _locationIsError = result.point == null;
      if (result.point == null) {
        _locationMessage = context.locationError(result.issue!);
      } else if (result.fromCache) {
        _locationMessage = context.tr(
          th: 'อ่าน GPS ไม่สำเร็จ ใช้ตำแหน่งที่บันทึกไว้ล่าสุดแทน',
          en: 'GPS failed, using last saved position.',
        );
      } else {
        _locationMessage = null;
      }
    });
  }

  Future<void> _open(DamageReport report) async {
    if (_opening) return;
    _opening = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReportDetailScreen(storage: widget.storage, report: report),
      ),
    );
    _opening = false;
  }

  // Validates the form, saves the report locally and clears the form.
  Future<void> _save() async {
    if (_saving || _locating || !_formKey.currentState!.validate()) return;
    // An earlier "saved" message must not be read as the answer to this save.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final report = DamageReport(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      category: _category!,
      note: _noteController.text.trim(),
      createdAt: DateTime.now(),
      lat: _point?.latitude,
      lng: _point?.longitude,
      address: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
      photoPaths: List.of(_photos),
    );
    try {
      await widget.storage.addReport(report);
    } catch (_) {
      // The form stays as it was, so nothing has to be typed or photographed again.
      if (mounted) {
        setState(() {
          _saving = false;
          _saveFailed = true;
        });
      }
      return;
    }
    // A future official reporting channel would send the DamageReport now stored from here:
    // saved first, and never called "sent" without a real confirmation from the receiver.
    if (!mounted) return;
    _formKey.currentState!.reset();
    _noteController.clear();
    _addressController.clear();
    setState(() {
      _category = null;
      _photos.clear();
      _saving = false;
      _point = null;
      _locationMessage = null;
    });
    _toast(
      context.tr(
        th: 'บันทึกรายงานในเครื่องแล้ว (ยังไม่ได้ส่งให้ใคร)',
        en: 'Report saved on this phone (not sent to anyone yet).',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: t.brightness == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      // The title sits on the ground, so the status bar is inset; the nav bar is the Scaffold's.
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: widget.storage,
          builder: (context, _) {
            final reports = widget.storage.reports;
            return SingleChildScrollView(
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
                    ScreenTitle(
                      context.tr(th: 'แจ้งความเสียหาย', en: 'Report damage'),
                      trailing: SettingsButton(storage: widget.storage),
                      // Big text: a smaller title keeps the form in view.
                      compact: context.textScale > AppSize.compactTextScale,
                    ),
                    // No edits while saving: they would be cleared with the form.
                    AbsorbPointer(
                      absorbing: _saving,
                      child: Form(key: _formKey, child: _buildForm()),
                    ),
                    Section(
                      title: context.tr(
                        th: 'รายงานที่บันทึกไว้ (${reports.length})',
                        en: 'Saved reports (${reports.length})',
                      ),
                      children: [
                        if (reports.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.md),
                            child: WarningBanner(
                              kind: BannerKind.offline,
                              message: context.tr(
                                th:
                                    'ยังไม่มีรายงาน รายงานที่บันทึกจะเก็บไว้ในเครื่องนี้เท่านั้น '
                                    'ใช้ได้โดยไม่ต้องมีอินเทอร์เน็ต และยังไม่ได้ส่งให้ใคร',
                                en:
                                    'No reports yet. Reports you save stay on this phone only, '
                                    'work without internet, and are not sent to anyone yet.',
                              ),
                            ),
                          ),
                        for (final r in reports)
                          _ReportRow(
                            storage: widget.storage,
                            report: r,
                            onTap: () => _open(r),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // Builds the form: category rows, note, attachments, address, the "not sent" line, save.
  Widget _buildForm() {
    final theme = Theme.of(context);
    final t = context.tokens;
    final point = _point;
    final message = _locationMessage;
    final full = _photos.length >= _maxPhotos;
    final fullNote = full
        ? context.tr(
            th: 'ครบ $_maxPhotos รูปแล้ว', // DRAFT
            en: '$_maxPhotos photos added, the most allowed', // DRAFT
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormField<String>(
          validator: (value) => value == null
              ? context.tr(
                  th: 'กรุณาเลือกประเภท',
                  en: 'Please choose a category',
                )
              : null,
          builder: (field) => Section(
            title: context.tr(th: 'ประเภท', en: 'Category'),
            children: [
              for (final c in reportCategories.entries)
                _ChoiceRow(
                  icon: c.value.icon,
                  label: context.tr(th: c.value.th, en: c.value.en),
                  selected: field.value == c.key,
                  onTap: () {
                    field.didChange(c.key);
                    setState(() => _category = c.key);
                  },
                ),
              if (field.errorText != null)
                Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: t.dangerInk,
                      size: AppIconSize.sm,
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: Text(
                        field.errorText!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: t.dangerInk,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Section(
          title: context.tr(th: 'รายละเอียด', en: 'Details'),
          children: [
            const SizedBox(height: AppSpace.md),
            _LabeledField(
              label: context.tr(
                th: 'หมายเหตุ (ไม่บังคับ)',
                en: 'Note (optional)',
              ),
              child: TextFormField(
                controller: _noteController,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Container(height: AppStroke.rule, color: t.hairline),
            RuledRow(
              icon: Icons.photo_camera,
              title: context.tr(th: 'ถ่ายรูป', en: 'Camera'),
              subtitle: fullNote,
              onTap: full ? null : () => _pickPhoto(ImageSource.camera),
            ),
            RuledRow(
              icon: Icons.photo_library,
              title: context.tr(th: 'คลังภาพ', en: 'Gallery'),
              subtitle: fullNote,
              onTap: full ? null : () => _pickPhoto(ImageSource.gallery),
            ),
            RuledRow(
              icon: point != null ? Icons.check : Icons.my_location,
              // While reading GPS the row shows a spinner instead of the icon.
              leading: _locating
                  ? const SizedBox(
                      width: AppIconSize.md,
                      height: AppIconSize.md,
                      child: CircularProgressIndicator(
                        strokeWidth: AppStroke.frame,
                      ),
                    )
                  : null,
              title: _locating
                  ? context.tr(th: 'กำลังหา…', en: 'Finding…')
                  : point != null
                  ? context.tr(th: 'มีตำแหน่งแล้ว', en: 'Location added')
                  : context.tr(th: 'เพิ่มตำแหน่ง', en: 'Add location'),
              onTap: _locating ? null : _useLocation,
            ),
            for (final (i, photo) in _photos.indexed)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: t.hairline,
                      width: AppStroke.rule,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  child: Row(
                    children: [
                      Semantics(
                        image: true,
                        label: context.tr(
                          th: 'รูปที่แนบกับรายงานนี้',
                          en: 'Photo attached to this report',
                        ),
                        child: Image.file(
                          File(photo),
                          // Cropped to the box, so a wide photo needs a little more.
                          cacheWidth: _pixels(
                            context,
                            AppSize.photoPreview * 2,
                          ),
                          width: AppSize.photoPreview,
                          height: AppSize.photoPreview * 0.75,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) =>
                              const SizedBox(
                                width: AppSize.photoPreview,
                                child: Icon(
                                  Icons.broken_image,
                                  size: AppIconSize.xl,
                                ),
                              ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.sm),
                          child: Text(
                            '${context.tr(th: 'แนบรูปแล้ว', en: 'Photo attached')} '
                            '(${i + 1}/$_maxPhotos)',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr(
                          th: 'เอารูปออก',
                          en: 'Remove photo',
                        ),
                        onPressed: () => setState(() => _photos.removeAt(i)),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppSpace.md),
            _LabeledField(
              label: context.tr(
                th: 'ที่อยู่ (แก้ไขได้ หรือพิมพ์เอง)',
                en: 'Address (edit it or type your own)',
              ),
              child: TextFormField(
                controller: _addressController,
                textInputAction: TextInputAction.done,
                maxLines: 2,
                minLines: 1,
                maxLength: 200,
                decoration: InputDecoration(
                  counterText: '',
                  helperText: point == null
                      ? null
                      : context.tr(
                          th: 'ที่อยู่ใกล้ที่สุดจาก GPS ถ้าไม่ตรง กรุณาแก้ไข',
                          en: 'Closest address from GPS. Correct it if it is wrong.',
                        ),
                  prefixIcon: const Icon(Icons.home_outlined),
                ),
              ),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: WarningBanner(
                  kind: _locationIsError
                      ? BannerKind.error
                      : BannerKind.offline,
                  message: message,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        // Said before saving, not only in the toast after: nobody receives a report.
        WarningBanner(
          message: context.tr(
            th: 'บันทึกในเครื่องนี้เท่านั้น ไม่มีใครได้รับแจ้ง', // DRAFT
            en: 'Saved on this phone only. No one is told.', // DRAFT
          ),
        ),
        if (_saveFailed) ...[
          const SizedBox(height: AppSpace.sm),
          WarningBanner(
            kind: BannerKind.error,
            message: context.tr(
              th: 'บันทึกไม่สำเร็จ สิ่งที่กรอกไว้ยังอยู่ ลองอีกครั้ง หรือเอารูปออก', // DRAFT
              en:
                  'Could not save. What you entered is still here. '
                  'Try again, or remove a photo.', // DRAFT
            ),
          ),
        ],
        const SizedBox(height: AppSpace.md),
        FilledButton.icon(
          onPressed: _saving || _locating ? null : _save,
          icon: const Icon(Icons.save),
          label: Text(context.tr(th: 'บันทึกรายงาน', en: 'Save report')),
        ),
      ],
    );
  }
}

// An outlined input with its label written above it, so a long Thai label wraps in full at large
// text instead of being cut inside the field. The field is spoken with the same label.
class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(label, style: Theme.of(context).textTheme.titleSmall),
        ),
        const SizedBox(height: AppSpace.xs),
        Semantics(label: label, child: child),
      ],
    );
  }
}

// One category: a ruled row like the Settings choices, with its icon and word. The chosen row
// shows a check icon and a bolder word and is spoken as selected, so it never rests on colour.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.selected,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return RuledRow(
      icon: icon,
      title: label,
      selected: selected,
      titleStyle: Theme.of(context).textTheme.titleSmall
          ?.copyWith(fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
      // The space stays when unchosen so the words line up.
      trailing: selected
          ? Icon(Icons.check, color: t.brand)
          : const SizedBox(width: AppIconSize.md, height: AppIconSize.md),
      onTap: onTap,
    );
  }
}

// One saved report in the list, with a thumbnail of its first photo; a tap opens it.
class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.storage,
    required this.report,
    required this.onTap,
  });

  final StorageService storage;
  final DamageReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = context.tokens;
    final first = report.photoPaths.firstOrNull;
    final photo = first == null ? null : storage.photoFile(first);
    final category = reportCategories[report.category];
    final row = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: t.hairline, width: AppStroke.rule),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: AppSize.thumb,
              height: AppSize.thumb,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                border: Border.all(color: t.hairline, width: AppStroke.rule),
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: photo == null
                  ? Icon(
                      first == null
                          ? category?.icon ?? Icons.report
                          : Icons.broken_image,
                      size: AppIconSize.lg,
                      color: t.mark,
                    )
                  : Image.file(
                      photo,
                      cacheWidth: _pixels(context, AppSize.thumb * 2),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          const Icon(Icons.broken_image, size: AppIconSize.lg),
                    ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reportCategoryName(report.category, context.tr),
                    style: theme.textTheme.titleSmall,
                  ),
                  if (report.note.isNotEmpty)
                    Text(report.note, style: theme.textTheme.bodyMedium),
                  Text(
                    [
                      context.stamp(report.createdAt),
                      ?report.address,
                    ].join(' · '),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: t.mark),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: true,
      child: InkWell(onTap: onTap, hoverColor: t.pressed, child: row),
    );
  }
}
