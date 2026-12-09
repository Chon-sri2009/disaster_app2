import 'package:flutter/material.dart';

import '../l10n/app_lang.dart';
import '../l10n/l10n.dart';
import '../services/storage_service.dart';
import '../theme/app_tokens.dart';
import '../widgets/content_width.dart';
import '../widgets/notice_ui.dart';

// MH-37: shown once before the app opens. One question per screen, one big Next, a Skip link and a
// step indicator. Two steps only: language, then what the app is and is not. No location or
// permission step (owner decision 15, MH-20). The map pack keeps loading behind it.
class FirstRunFlow extends StatefulWidget {
  const FirstRunFlow({super.key, required this.storage, required this.onDone});

  final StorageService storage;

  // Called after the flag is saved, by Skip and by finishing alike.
  final VoidCallback onDone;

  @override
  State<FirstRunFlow> createState() => _FirstRunFlowState();
}

class _FirstRunFlowState extends State<FirstRunFlow> {
  static const _steps = 2;
  int _step = 0;

  void _finish() {
    widget.storage.setFirstRunDone(true);
    widget.onDone();
  }

  void _go(int to) => setState(() => _step = to);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final last = _step == _steps - 1;
    return Scaffold(
      body: SafeArea(
        child: ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.md,
                  AppSpace.sm,
                  AppSpace.sm,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _StepIndicator(step: _step, steps: _steps),
                    ),
                    TextButton(
                      key: const ValueKey('first-run-skip'),
                      onPressed: _finish,
                      child: Text(context.tr(th: 'ข้าม', en: 'Skip')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: context.motion(AppMotion.base),
                  // Top-aligned: the default centres a short step, leaving an empty band above it.
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: _ScrollBody(
                    key: ValueKey('first-run-body-$_step'),
                    child: _step == 0
                        ? _LanguageStep(storage: widget.storage)
                        : const _AboutStep(),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: t.ground,
                  border: Border(
                    top: BorderSide(color: t.hairline, width: AppStroke.rule),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Row(
                    children: [
                      if (_step > 0) ...[
                        OutlinedButton(
                          key: const ValueKey('first-run-back'),
                          onPressed: () => _go(_step - 1),
                          child: Text(context.tr(th: 'ย้อนกลับ', en: 'Back')),
                        ),
                        const SizedBox(width: AppSpace.md),
                      ],
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('first-run-next'),
                          onPressed: last ? _finish : () => _go(_step + 1),
                          child: Text(
                            last
                                ? context.tr(th: 'เริ่มใช้งาน', en: 'Start')
                                : context.tr(th: 'ถัดไป', en: 'Next'),
                          ),
                        ),
                      ),
                    ],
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

// A scroll area whose bar is always drawn, so a line pushed under the button bar at large text
// or on a short phone is seen to be there (MH-47). Each body owns its controller.
class _ScrollBody extends StatefulWidget {
  const _ScrollBody({super.key, required this.child});

  final Widget child;

  @override
  State<_ScrollBody> createState() => _ScrollBodyState();
}

class _ScrollBodyState extends State<_ScrollBody> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A solid, thick thumb: the default is a faint sliver that is easy to miss.
    return ScrollbarTheme(
      data: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(AppSpace.xs),
        radius: const Radius.circular(AppSpace.xs),
        thumbColor: WidgetStatePropertyAll(context.tokens.inkMuted),
      ),
      child: Scrollbar(
        controller: _controller,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _controller,
          padding: const EdgeInsets.fromLTRB(
            AppSpace.md,
            AppSpace.md,
            AppSpace.md,
            AppSpace.lg,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

// "1 / 2" and one rule segment per step. The words are the meaning; the segments only echo them.
// DRAFT (MH-37, owner to approve Thai)
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step, required this.steps});

  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = step + 1;
    return Semantics(
      container: true,
      // DRAFT (MH-37, owner to approve Thai)
      label: context.tr(th: 'ขั้นที่ $n จาก $steps', en: 'Step $n of $steps'),
      excludeSemantics: true,
      child: Row(
        children: [
          Text('$n / $steps', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(width: AppSpace.md),
          for (var i = 0; i < steps; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            SizedBox(
              width: AppSpace.xl,
              height: AppStroke.accent,
              child: ColoredBox(color: i <= step ? t.brand : t.hairline),
            ),
          ],
        ],
      ),
    );
  }
}

// Step 1: the language, each option written in its own language. Choosing applies at once.
class _LanguageStep extends StatelessWidget {
  const _LanguageStep({required this.storage});

  final StorageService storage;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: storage,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              // DRAFT (MH-37, owner to approve Thai)
              context.tr(th: 'เลือกภาษา', en: 'Choose a language'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Container(height: AppStroke.rule, color: context.tokens.hairline),
          _LangRow(
            title: 'ภาษาไทย',
            selected: storage.language == AppLang.th,
            onTap: () => storage.setLanguage(AppLang.th),
          ),
          _LangRow(
            title: 'English',
            selected: storage.language == AppLang.en,
            onTap: () => storage.setLanguage(AppLang.en),
          ),
        ],
      ),
    );
  }
}

// One language: the check shows the one in use; the space stays so words line up.
class _LangRow extends StatelessWidget {
  const _LangRow({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return RuledRow(
      title: title,
      selected: selected,
      trailing: selected
          ? Icon(Icons.check, color: context.tokens.brand)
          : const SizedBox(width: AppIconSize.md, height: AppIconSize.md),
      onTap: onTap,
    );
  }
}

// Step 2: what the app is and is not. Short, neutral lines; new wording, all DRAFT.
class _AboutStep extends StatelessWidget {
  const _AboutStep();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            // DRAFT (MH-37, owner to approve Thai)
            context.tr(
              th: 'แอปนี้คืออะไร และไม่ใช่อะไร',
              en: 'What this app is and is not',
            ),
            style: text.headlineMedium,
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Container(height: AppStroke.rule, color: t.hairline),
        RuledRow(
          icon: Icons.sensors,
          crossAxisAlignment: CrossAxisAlignment.start,
          // DRAFT (MH-37, owner to approve Thai)
          title: context.tr(
            th: 'แสดงค่าจากเซนเซอร์ชุมชน และประกาศทางการเมื่อมี',
            en: 'Shows community sensor readings and official notices where available.',
          ),
          titleStyle: text.bodyLarge,
        ),
        RuledRow(
          icon: Icons.info_outline,
          crossAxisAlignment: CrossAxisAlignment.start,
          // DRAFT (MH-37, owner to approve Thai)
          title: context.tr(
            th: 'ไม่ใช่ประกาศเตือนภัยหรือคำสั่งอพยพอย่างเป็นทางการ',
            en: 'It is not an official warning or evacuation order.',
          ),
          titleStyle: text.bodyLarge,
        ),
        RuledRow(
          icon: Icons.sensors_off,
          crossAxisAlignment: CrossAxisAlignment.start,
          // DRAFT (MH-37, owner to approve Thai)
          title: context.tr(
            th: 'ถ้าไม่มีข้อมูล จะแสดงว่า "ไม่มีข้อมูล" ไม่ใช่ "ปลอดภัย"',
            en: 'No data is shown as "No data", never as safe.',
          ),
          titleStyle: text.bodyLarge,
        ),
      ],
    );
  }
}
