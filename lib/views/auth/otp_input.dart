import 'package:blyft/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_palette.dart';

enum OtpStatus { idle, verifying, success, error }

/// A row of one-digit boxes backed by a single hidden text field, so typing,
/// deleting, pasting and the keyboard's one-time-code suggestion all work like
/// a normal field. [onCompleted] fires once as soon as the last digit is
/// entered (and again only after the code was edited and completed again).
class OtpInput extends StatefulWidget {
  const OtpInput({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.status = OtpStatus.idle,
    this.length = 6,
    this.autofocus = true,
    this.enabled = true,
  });

  final TextEditingController controller;
  final ValueChanged<String> onCompleted;
  final OtpStatus status;
  final int length;
  final bool autofocus;

  /// false while the code cannot be entered yet (the email step).
  final bool enabled;

  @override
  State<OtpInput> createState() => _OtpInputState();
}

class _OtpInputState extends State<OtpInput> {
  final _focus = FocusNode();
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(OtpInput old) {
    super.didUpdateWidget(old);
    // After a wrong code the boxes are cleared: bring the keyboard back so the
    // user can type the next attempt straight away.
    // The code step just opened: start typing straight away.
    if (!old.enabled && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusField();
      });
    }
    if (old.status == OtpStatus.error && widget.status == OtpStatus.idle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusField();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    final text = widget.controller.text;
    if (text == _lastText) return;
    _lastText = text;
    setState(() {});
    if (text.length == widget.length) widget.onCompleted(text);
  }

  bool get _locked =>
      !widget.enabled ||
      widget.status == OtpStatus.verifying ||
      widget.status == OtpStatus.success;

  void _focusField() {
    if (_locked) return;
    _focus.requestFocus();
    SystemChannels.textInput.invokeMethod('TextInput.show');
  }

  Color _borderFor(AuthPalette p, int index, bool filled) {
    switch (widget.status) {
      case OtpStatus.success:
        return AuthPalette.success;
      case OtpStatus.error:
        return AuthPalette.error;
      case OtpStatus.verifying:
        return p.accent.withAlpha(120);
      case OtpStatus.idle:
        final text = widget.controller.text;
        final active =
            _focus.hasFocus && index == text.length.clamp(0, widget.length - 1);
        if (active) return p.accent;
        return filled ? p.fieldBorderFilled : p.fieldBorder;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final text = widget.controller.text;
    return Semantics(
      textField: true,
      label: AppLocalizations.of(context)!.otp,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _focusField,
        child: Stack(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < widget.length; i++)
                  _box(p, i, i < text.length ? text[i] : ''),
              ],
            ),
            // The real input: tiny, invisible, but focusable.
            Positioned(
              left: 0,
              top: 0,
              width: 1,
              height: 1,
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  enabled: !_locked,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.length),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                    filled: false,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(AuthPalette p, int index, String digit) {
    final filled = digit.isNotEmpty;
    final border = _borderFor(p, index, filled);
    final emphasised = border != p.fieldBorder && border != p.fieldBorderFilled;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 46,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border, width: emphasised ? 1.6 : 1),
      ),
      child: Text(
        digit,
        style: TextStyle(
          color: p.text,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
