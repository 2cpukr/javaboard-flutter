import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'confirm.dart';
import 'error_bar.dart';
import 'faint_color.dart';
import 'required_mark.dart';

/// 투표·추첨 만들기처럼 위에 보내기 버튼이 있는 긴 입력 화면. 쓰던 것이 있으면 나갈 때 묻고,
/// 서버가 거부한 이유는 맨 위에 보입니다. 끝나면 [send]의 답을 돌려주며 닫힙니다.
class FormPage extends StatefulWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.action,
    required this.changed,
    required this.send,
    required this.children,
  });

  final String title;

  /// 보내기 버튼 글자.
  final String action;

  /// 나가면 사라지는 것이 있는지.
  final bool Function() changed;

  /// 서버로 보냅니다. 보내기 전에 막을 이유가 있으면 [FormProblem]을 던집니다.
  final Future<Object?> Function() send;

  final List<Widget> children;

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final answer = await widget.send();
      if (mounted) Navigator.of(context).pop(answer);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _leave() async {
    final leave =
        await confirm(context, '입력한 내용을 버릴까요?', action: '버리기', keep: '계속 쓰기');
    if (leave && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _busy) return;
          widget.changed() ? _leave() : Navigator.of(context).pop();
        },
        child: Scaffold(
          appBar: AppBar(title: Text(widget.title), actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(widget.action)),
            ),
          ]),
          body: Column(children: [
            if (_error != null) ErrorBar(_error!),
            Expanded(
              child: AbsorbPointer(
                absorbing: _busy,
                child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: widget.children),
              ),
            ),
          ]),
        ),
      );
}

/// 서버에 보내기 전에 앱이 알아챈 빠진 칸.
class FormProblem extends ApiException {
  FormProblem(String message) : super(0, message);
}

/// 글쓰기 화면의 제목 칸.
class TitleField extends StatelessWidget {
  const TitleField(this.controller, {super.key, this.trailing});

  final TextEditingController controller;

  /// 칸 오른쪽 끝에 둘 것(설명 단추).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        maxLength: 200,
        style: Theme.of(context).textTheme.titleMedium,
        decoration: InputDecoration(
            hint: Semantics(
                label: '제목 (필수)',
                excludeSemantics: true,
                child: Text('제목',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: faintTextColor(context)))),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            counterText: '',
            suffixIcon: trailing),
        textInputAction: TextInputAction.next,
      );
}

/// 칸 묶음의 이름(투표 항목, 결과 공개 …)과 안내.
class FormHeading extends StatelessWidget {
  const FormHeading(this.text, {super.key, this.required = false, this.help});

  final String text;
  final bool required;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DefaultTextStyle.merge(
          style: theme.textTheme.titleSmall,
          child: required ? RequiredLabel(text) : Text(text),
        ),
        if (help != null) FormHelp(help!),
      ]),
    );
  }
}

/// 칸 아래의 작은 안내.
class FormHelp extends StatelessWidget {
  const FormHelp(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(text,
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant));
  }
}

/// 날짜와 시각을 고르는 칸. 값은 서버가 받는 `2026-12-22T18:30` 모양(사이트 시간대 그대로).
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.controller,
    required this.label,
    this.required = false,
    this.help,
    this.onChanged,
    this.empty,
  });

  final TextEditingController controller;
  final String label;
  final bool required;
  final String? help;

  /// 이름이 칸 앞에 따로 있는 줄에서: 칸 안에는 이름이 없고, 비었을 때 이 말이 흐리게 보입니다.
  final String? empty;
  final VoidCallback? onChanged;

  static String _two(int n) => '$n'.padLeft(2, '0');

  /// 고른 때를 서버가 받는 글자로.
  static String format(DateTime at) =>
      '${at.year}-${_two(at.month)}-${_two(at.day)}T${_two(at.hour)}:${_two(at.minute)}';

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final old = DateTime.tryParse(controller.text);
    final day = await showDatePicker(
      context: context,
      initialDate: old ?? now,
      firstDate: old != null && old.isBefore(now)
          ? old
          : DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
        context: context,
        initialTime: old == null
            ? const TimeOfDay(hour: 23, minute: 59)
            : TimeOfDay.fromDateTime(old));
    if (time == null) return;
    controller.text =
        format(DateTime(day.year, day.month, day.day, time.hour, time.minute));
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) => InkWell(
          onTap: () => _pick(context),
          child: InputDecorator(
            isEmpty: value.text.isEmpty,
            decoration: InputDecoration(
              label: empty != null
                  ? null
                  : required
                      ? RequiredLabel(label)
                      : Text(label),
              hintText: empty,
              isDense: empty != null,
              border: empty != null ? const OutlineInputBorder() : null,
              helperText: help,
              helperMaxLines: 3,
              suffixIcon: required || value.text.isEmpty
                  ? const Icon(Icons.calendar_today)
                  : IconButton(
                      tooltip: '$label 비우기',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        onChanged?.call();
                      }),
            ),
            child: value.text.isEmpty
                ? null
                : Text(value.text.replaceFirst('T', ' ')),
          ),
        ),
      );
}

/// 이유를 함께 보이는 하나 고르기(값, 이름, 설명).
class ChoiceRows<T> extends StatelessWidget {
  const ChoiceRows(
      {super.key,
      required this.choices,
      required this.value,
      required this.onChanged});

  final List<(T, String, String?)> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => RadioGroup<T>(
        groupValue: value,
        onChanged: (picked) {
          if (picked != null) onChanged(picked);
        },
        child: Column(children: [
          for (final (choice, name, about) in choices)
            RadioListTile<T>(
              value: choice,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(name, style: Theme.of(context).textTheme.bodyLarge),
              subtitle: about == null ? null : Text(about),
            ),
        ]),
      );
}
