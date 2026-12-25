import 'package:flutter/material.dart';

/// 비밀번호 칸. 눈 단추로 글자를 보이거나 가립니다.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.decoration,
    required this.eye,
    this.shown = false,
    this.focusNode,
    this.autofillHints = const [AutofillHints.password],
    this.textInputAction,
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final InputDecoration decoration;

  /// 눈 단추를 둘지(관리자 설정). 없으면 글자는 늘 가립니다.
  final bool eye;

  /// 처음에 글자를 보일지(새로 정하는 비밀번호).
  final bool shown;
  final FocusNode? focusNode;
  final List<String> autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  late bool _shown = widget.shown;

  @override
  Widget build(BuildContext context) {
    final shown = _shown && widget.eye;
    return TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      decoration: widget.decoration.copyWith(
        suffixIcon: widget.eye
            ? IconButton(
                tooltip: shown ? '비밀번호 숨기기' : '비밀번호 보기',
                icon: Icon(
                  shown ? Icons.visibility_off : Icons.visibility,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                onPressed: () => setState(() => _shown = !_shown),
              )
            : null,
      ),
      obscureText: !shown,
      // 글자가 보여도 비밀번호: 영문 자판으로, 자판이 고치거나 외우지 않게.
      keyboardType: shown ? TextInputType.visiblePassword : TextInputType.text,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      onChanged: widget.onChanged,
      onEditingComplete: widget.onEditingComplete,
      onSubmitted: widget.onSubmitted,
    );
  }
}
