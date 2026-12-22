import 'dart:async';
import 'dart:math' as math;

import 'package:blyft/controller/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';

import '../common_widgets/auth_header.dart';
import 'auth_palette.dart';
import 'otp_input.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final void Function() goToLoginPage;
  const ForgotPasswordScreen({super.key, required this.goToLoginPage});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

/// The three steps of resetting a password.
enum _ResetStep { email, code, password }

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen>
    with TickerProviderStateMixin {
  AuthPalette get _p => AuthPalette.of(context);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  _ResetStep _step = _ResetStep.email;
  bool _isLoading = false;
  OtpStatus _otpStatus = OtpStatus.idle;
  String? _otpError;

  // Validation states
  bool _emailValid = false;
  bool _newPasswordValid = false;
  bool _confirmPasswordValid = false;
  String? _emailError;
  String? _newPasswordError;
  String? _confirmPasswordError;

  // Animations (matching login screen)
  late final AnimationController _fadeController;
  late final AnimationController _slideController;
  late final AnimationController _floatController;
  late final AnimationController _pulseController;
  late final AnimationController _shakeController;

  late final Animation<double> _floatAnim;
  late final Animation<double> _pulseAnim;
  late final Animation<double> _shakeAnim;

  Timer? _timer;
  int _timerDuration = 30;
  int _remainingSeconds = 0;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _pulseAnim = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _shakeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
    );
    _floatAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    _floatController.repeat(reverse: true);
    _pulseController.repeat(reverse: true);

    // Start entrance animations
    Future.delayed(
      const Duration(milliseconds: 160),
      () => _fadeController.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 300),
      () => _slideController.forward(),
    );

    // Add listeners for real-time validation
    _emailController.addListener(_validateEmail);
    _newPasswordController.addListener(_validateNewPassword);
    _confirmPasswordController.addListener(_validateConfirmPassword);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _floatController.dispose();
    _pulseController.dispose();
    _shakeController.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _validateEmail() {
    final email = _emailController.text;
    final isValid =
        email.isNotEmpty &&
        RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
    final error = email.isEmpty ? null : (isValid ? null : 'Please enter a valid email');
    if (_emailValid != isValid || _emailError != error) {
      setState(() {
        _emailValid = isValid;
        _emailError = error;
      });
    }
  }

  void _validateNewPassword() {
    final password = _newPasswordController.text;
    final isValid = password.length >= 8;
    final error = password.isEmpty ? null : (isValid ? null : 'Password must be at least 8 characters');
    if (_newPasswordValid != isValid || _newPasswordError != error) {
      setState(() {
        _newPasswordValid = isValid;
        _newPasswordError = error;
      });
    }
    // The confirmation must be re-checked when the password it mirrors changes.
    if (_confirmPasswordController.text.isNotEmpty) _validateConfirmPassword();
  }

  void _validateConfirmPassword() {
    final confirmPassword = _confirmPasswordController.text;
    final isValid =
        confirmPassword.isNotEmpty &&
        confirmPassword == _newPasswordController.text;
    final error = confirmPassword.isEmpty ? null : (isValid ? null : 'Passwords do not match');
    if (_confirmPasswordValid != isValid || _confirmPasswordError != error) {
      setState(() {
        _confirmPasswordValid = isValid;
        _confirmPasswordError = error;
      });
    }
  }

  bool get _canReset =>
      _step == _ResetStep.password &&
      _newPasswordValid &&
      _confirmPasswordValid &&
      !_isLoading;

  // ---- timer for "resend code" ------------------------------------------

  void _startResendTimer() {
    _timer?.cancel();
    _remainingSeconds = _timerDuration;
    // Each resend waits a little longer than the last (30s, 60s, 90s...).
    _timerDuration += 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      }
      if (_remainingSeconds <= 0) timer.cancel();
    });
  }

  String get _remainingLabel {
    final m = _remainingSeconds ~/ 60;
    final s = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _messageOf(Object error, String fallback) {
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    return text.isEmpty ? fallback : text;
  }

  void _toast(String message, {IconData? icon, Color? color}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1F2937),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  // ---- step 1: email -> send the code -----------------------------------

  Future<void> _sendCode({bool resend = false}) async {
    if (_isLoading || !_emailValid) return;
    if (resend && _remainingSeconds > 0) {
      HapticFeedback.heavyImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      await AuthService().forgotPassword(email: _emailController.text);
      if (!mounted) return;
      // Only now (the code is on its way) does the code section appear.
      _otpController.clear();
      setState(() {
        _isLoading = false;
        _step = _ResetStep.code;
        _otpStatus = OtpStatus.idle;
        _otpError = null;
      });
      _startResendTimer();
      if (resend) {
        _toast(
          AppLocalizations.of(context)!.newCodeSent,
          icon: Icons.check_circle_rounded,
          color: AuthPalette.success,
        );
      }
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _isLoading = false);
      _toast(
        _messageOf(e, AppLocalizations.of(context)!.couldNotSendCode),
        icon: Icons.error_rounded,
        color: AuthPalette.error,
      );
    }
  }

  void _useDifferentEmail() {
    _timer?.cancel();
    _otpController.clear();
    setState(() {
      _step = _ResetStep.email;
      _otpStatus = OtpStatus.idle;
      _otpError = null;
      _remainingSeconds = 0;
    });
  }

  // ---- step 2: the code is checked as soon as the 6th digit is typed ----

  Future<void> _verifyCode(String code) async {
    if (_otpStatus == OtpStatus.verifying) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _otpStatus = OtpStatus.verifying;
      _otpError = null;
    });
    try {
      await AuthService().verifyResetOtp(
        email: _emailController.text,
        otp: code,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _otpStatus = OtpStatus.success);
      // Let the green boxes register before moving on.
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      // The boxes stay green (and locked) while the password is chosen.
      setState(() => _step = _ResetStep.password);
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _shakeController.forward().then((_) => _shakeController.reset());
      final l10n = AppLocalizations.of(context)!;
      final raw = _messageOf(e, l10n.couldNotVerifyCode);
      // A wrong code gets our own wording; limits and expiry keep the server's.
      final wrong = raw.toLowerCase().startsWith('invalid');
      final network = RegExp(
        r'SocketException|TimeoutException|ClientException',
      ).hasMatch(e.toString());
      setState(() {
        _otpStatus = OtpStatus.error;
        _otpError =
            wrong
                ? l10n.incorrectCode
                : (network ? l10n.couldNotVerifyCode : raw);
      });
      // Show the error for a moment, then let the user try again.
      await Future.delayed(const Duration(milliseconds: 900));
      if (!mounted || _step != _ResetStep.code) return;
      _otpController.clear();
      setState(() {
        _otpStatus = OtpStatus.idle;
        _otpError = null;
      });
    }
  }

  // ---- step 3: new password ----------------------------------------------

  Future<void> _submitReset() async {
    HapticFeedback.lightImpact();

    if (!_formKey.currentState!.validate()) {
      _shakeController.forward().then((_) => _shakeController.reset());
      HapticFeedback.heavyImpact();
      return;
    }

    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      final success = await AuthService().resetPassword(
        email: _emailController.text,
        otp: _otpController.text,
        newPassword: _newPasswordController.text,
        context: context,
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      if (!success) return;
      HapticFeedback.mediumImpact();
      _timer?.cancel();
      _formKey.currentState?.reset();
      _emailController.clear();
      _otpController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      setState(() {
        _step = _ResetStep.email;
        _otpStatus = OtpStatus.idle;
        _remainingSeconds = 0;
      });
      widget.goToLoginPage();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      HapticFeedback.heavyImpact();
      _shakeController.forward().then((_) => _shakeController.reset());
      final message = _messageOf(e, 'Failed to reset password');
      _toast(message, icon: Icons.error_rounded, color: AuthPalette.error);
      // The code stopped working (expired, or too many tries): start over.
      if (message.toLowerCase().contains('token') ||
          message.toLowerCase().contains('code')) {
        _otpController.clear();
        setState(() {
          _step = _ResetStep.email;
          _otpStatus = OtpStatus.idle;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: _p.bgStart,
      body: Stack(
        children: [
          Positioned.fill(
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: _p.overlayStyle,
              child: _buildBackground(size),
            ),
          ),
          SafeArea(child: _buildPortraitLayout(size)),
          const SafeArea(
            child: Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: AuthThemeToggle(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _title {
    final l10n = AppLocalizations.of(context)!;
    switch (_step) {
      case _ResetStep.email:
        return l10n.resetPassword;
      case _ResetStep.code:
        return l10n.checkYourEmail;
      case _ResetStep.password:
        return l10n.createNewPassword;
    }
  }

  String get _subtitle {
    final l10n = AppLocalizations.of(context)!;
    switch (_step) {
      case _ResetStep.email:
        return l10n.forgotEmailSubtitle;
      case _ResetStep.code:
        return l10n.codeSentTo(_emailController.text.trim());
      case _ResetStep.password:
        return l10n.createNewPasswordSubtitle;
    }
  }

  Widget _buildPortraitLayout(Size size) {
    return Column(
      children: [
        AnimatedHeader(
          title: _title,
          subtitle: _subtitle,
          screenSize: size,
          isLandscape: false,
        ),
        _buildFormPanel(),
      ],
    );
  }

  Widget _buildBackground(Size size) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_p.bgStart, _p.bgEnd],
        ),
      ),
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _floatAnim,
            builder: (context, _) {
              final t = _floatAnim.value;
              final yOsc = math.sin(t * 2 * math.pi) * 20;
              final xOsc = math.cos(t * 2 * math.pi) * 12;
              return Positioned(
                left: -40 + xOsc,
                top: 80 + yOsc,
                child: Transform.rotate(
                  angle: 0.15 * math.sin(t * 2 * math.pi),
                  child: AuthBubble(
                    diameter: 200,
                    palette: _p,
                    center: const Alignment(-0.3, -0.4),
                    radius: 1.2,
                    start: _p.bubbleAStart,
                    end: _p.bubbleAEnd,
                    stops: const [0.0, 0.5, 1.0],
                    flip: false,
                  ),
                ),
              );
            },
          ),

          AnimatedBuilder(
            animation: Listenable.merge([_floatAnim, _pulseAnim]),
            builder: (context, _) {
              final f = _floatAnim.value;
              final p = _pulseAnim.value;
              final y = math.cos(f * 2 * math.pi + math.pi / 3) * 15;
              final x = math.sin(f * 2 * math.pi + math.pi / 3) * 10;
              return Positioned(
                right: -20 + x,
                top: 140 + y,
                child: Transform.scale(
                  scale: p,
                  child: AuthBubble(
                    diameter: 160,
                    palette: _p,
                    center: const Alignment(0.4, -0.2),
                    radius: 1.0,
                    start: _p.bubbleBStart,
                    end: _p.bubbleBEnd,
                    stops: const [0.0, 0.6, 1.0],
                    flip: true,
                  ),
                ),
              );
            },
          ),

          ...List.generate(6, (i) {
            return AnimatedBuilder(
              animation: _floatAnim,
              builder: (context, _) {
                final offset = (i * math.pi / 3);
                final x =
                    50 + math.cos(_floatAnim.value * 2 * math.pi + offset) * 30;
                final y =
                    200 +
                    math.sin(_floatAnim.value * 2 * math.pi + offset) * 20;
                final opacity =
                    (math.sin(_floatAnim.value * 2 * math.pi + offset) + 1) *
                    0.02;

                return Positioned(
                  left: x,
                  top: y,
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _p.particle.withAlpha((opacity * 255).toInt()),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildFormPanel() {
    return Expanded(
      child: AnimatedBuilder(
        animation: _shakeAnim,
        builder: (context, child) {
          final shakeOffset = math.sin(_shakeAnim.value * math.pi * 8) * 2;
          return Transform.translate(
            offset: Offset(shakeOffset, 0),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_p.panelTop, _p.panelBottom],
                ),
                boxShadow: _p.panelShadow,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 20, // Reduced from 24
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Progress indicator (one third per step)
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: _getProgressValue()),
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                        builder:
                            (context, value, _) => LinearProgressIndicator(
                              value: value,
                              backgroundColor: _p.divider,
                              valueColor: AlwaysStoppedAnimation(_p.accent),
                              minHeight: 2,
                            ),
                      ),

                      const SizedBox(height: 24),

                      _buildEmailSection(),
                      // The code boxes do not exist until the code was sent.
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        alignment: Alignment.topCenter,
                        child:
                            _step == _ResetStep.email
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  // Active while the code is typed, greyed
                                  // out like the other locked parts once
                                  // it was verified.
                                  child: _Lockable(
                                    key: const ValueKey('lock-code'),
                                    locked: _step == _ResetStep.password,
                                    child: _buildCodeSection(),
                                  ),
                                ),
                      ),
                      SizedBox(height: _step == _ResetStep.email ? 6 : 18),
                      _Lockable(
                        key: const ValueKey('lock-password'),
                        locked: _step != _ResetStep.password,
                        child: _buildPasswordSection(),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: EnhancedButton(
                          onPressed: _canReset ? _submitReset : null,
                          isLoading: _isLoading && _step == _ResetStep.password,
                          text: AppLocalizations.of(context)!.resetPasswordButton,
                          enabled: _canReset,
                        ),
                      ),

                      const SizedBox(height: 20), // Reduced from 24
                      // Back to login
                      Center(
                        child: AuthLink(
                          onTap: widget.goToLoginPage,
                          child: Text(
                            AppLocalizations.of(context)!.backToLogin,
                            style: TextStyle(
                              color: _p.mutedText,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20), // Reduced from 24
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double _getProgressValue() => (_step.index + 1) / 3;

  Widget _buildEmailSection() {
    final l10n = AppLocalizations.of(context)!;
    final editable = _step == _ResetStep.email && !_isLoading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Lockable(
          key: const ValueKey('lock-email'),
          locked: !editable,
          child: EnhancedTextField(
            controller: _emailController,
            label: l10n.emailAddress,
            hintText: l10n.enterYourEmail,
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            isValid: _emailValid,
            errorText: _emailError,
            validator: (v) {
              if (v == null || v.isEmpty) return l10n.emailIsRequired;
              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v)) {
                return l10n.pleaseEnterValidEmail;
              }
              return null;
            },
          ),
        ),
        const SizedBox(height: 4),
        _buildSendLine(),
      ],
    );
  }

  /// One line under the email: "Send code" first, then "Didn't get the code?
  /// Resend code" (with a countdown) once it has been sent.
  Widget _buildSendLine() {
    final l10n = AppLocalizations.of(context)!;
    final muted = TextStyle(color: _p.mutedText, fontSize: 13);
    final link = TextStyle(
      color: _p.accent,
      fontWeight: FontWeight.w700,
      fontSize: 13,
    );

    Widget left;
    if (_isLoading) {
      left = Text(l10n.sendingCode, style: muted);
    } else if (_step == _ResetStep.email) {
      left =
          _emailValid
              ? AuthLink(
                padding: const EdgeInsets.symmetric(vertical: 8),
                onTap: _sendCode,
                child: Text(l10n.sendCodeLink, style: link),
              )
              : Text(
                l10n.sendCodeLink,
                style: muted.copyWith(fontWeight: FontWeight.w700),
              );
    } else if (_remainingSeconds > 0) {
      left = Text(
        '${l10n.didntGetCode} ${l10n.resendCodeIn(_remainingLabel)}',
        style: muted,
      );
    } else {
      left = AuthLink(
        padding: const EdgeInsets.symmetric(vertical: 8),
        onTap: () => _sendCode(resend: true),
        child: Text.rich(
          TextSpan(
            text: '${l10n.didntGetCode} ',
            style: muted,
            children: [TextSpan(text: l10n.resendCode, style: link)],
          ),
        ),
      );
    }

    // The main action (Send code / Resend code) is always on the right;
    // "Use a different email" shows on the left once the code was sent.
    return Row(
      children: [
        if (_step == _ResetStep.code) ...[
          AuthLink(
            padding: const EdgeInsets.symmetric(vertical: 8),
            onTap: _useDifferentEmail,
            child: Text(
              l10n.useDifferentEmail,
              maxLines: 1,
              style: TextStyle(
                color: _p.mutedText,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: DefaultTextStyle.merge(
              maxLines: 2,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              child: left,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCodeSection() {
    final l10n = AppLocalizations.of(context)!;
    final status = _otpStatus;
    final hint =
        status == OtpStatus.verifying
            ? l10n.verifyingCode
            : status == OtpStatus.success
            ? l10n.codeVerified
            : _otpError;
    final hintColor =
        status == OtpStatus.error
            ? AuthPalette.error
            : status == OtpStatus.success
            ? AuthPalette.success
            : _p.mutedText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.verificationCode,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _p.text,
          ),
        ),
        const SizedBox(height: 8),
        OtpInput(
          controller: _otpController,
          status: status,
          // Mounted only once the code was sent: take the keyboard at once.
          autofocus: true,
          onCompleted: _verifyCode,
        ),
        // The status line only takes space while there is something to say.
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child:
              hint == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: SizedBox(
                      height: 20,
                      child: Row(
                        children: [
                          if (status == OtpStatus.verifying)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _p.accent,
                                ),
                              ),
                            ),
                          Expanded(
                            child: Text(
                              hint,
                              style: TextStyle(
                                color: hintColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
        ),
      ],
    );
  }

  Widget _buildPasswordSection() {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EnhancedTextField(
          controller: _newPasswordController,
          label: l10n.newPassword,
          hintText: l10n.enterNewPassword,
          icon: Icons.lock_outline_rounded,
          obscureText: _obscureNewPassword,
          isValid: _newPasswordValid,
          errorText: _newPasswordError,
          suffixIcon: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _obscureNewPassword = !_obscureNewPassword);
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                _obscureNewPassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                key: ValueKey(_obscureNewPassword),
                color: _p.iconIdle,
                size: 20,
              ),
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return l10n.newPasswordIsRequired;
            if (v.length < 8) return 'Password must be at least 8 characters';
            return null;
          },
        ),
        const SizedBox(height: 12),
        EnhancedTextField(
          controller: _confirmPasswordController,
          label: l10n.confirmPassword,
          hintText: l10n.confirmNewPassword,
          icon: Icons.lock_rounded,
          obscureText: _obscureConfirmPassword,
          isValid: _confirmPasswordValid,
          errorText: _confirmPasswordError,
          suffixIcon: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(
                () => _obscureConfirmPassword = !_obscureConfirmPassword,
              );
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
                key: ValueKey(_obscureConfirmPassword),
                color: _p.iconIdle,
                size: 20,
              ),
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return l10n.pleaseConfirmPassword;
            if (v != _newPasswordController.text) {
              return l10n.passwordsDoNotMatch;
            }
            return null;
          },
        ),
      ],
    );
  }
}

/// A part of the form that is shown but cannot be used yet: dimmed, ignores
/// taps and keeps keyboard focus out, until the step before it is done.
class _Lockable extends StatelessWidget {
  const _Lockable({super.key, required this.locked, required this.child});

  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: locked ? 0.55 : 1,
      child: IgnorePointer(
        ignoring: locked,
        child: ExcludeFocus(excluding: locked, child: child),
      ),
    );
  }
}

// -------------------- Enhanced Components (from login screen) --------------------

class EnhancedTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData icon;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool isValid;
  final String? errorText;

  const EnhancedTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hintText,
    required this.icon,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.keyboardType,
    this.isValid = false,
    this.errorText,
  });

  @override
  State<EnhancedTextField> createState() => _EnhancedTextFieldState();
}

class _EnhancedTextFieldState extends State<EnhancedTextField>
    with SingleTickerProviderStateMixin {
  AuthPalette get _p => AuthPalette.of(context);

  bool _focused = false;
  bool _hasContent = false;
  late AnimationController _animController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOut,
    );
    widget.controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final hasContent = widget.controller.text.isNotEmpty;
    if (hasContent != _hasContent) {
      setState(() => _hasContent = hasContent);
      if (hasContent) {
        _animController.forward();
      } else {
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  Color get _getBorderColor {
    if (widget.errorText != null && _hasContent) return AuthPalette.error;
    if (_focused) return _p.accent;
    if (_hasContent) return _p.fieldBorderFilled;
    return _p.fieldBorder;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: _p.text,
          ),
        ),
        const SizedBox(height: 8),
        Focus(
          onFocusChange: (focused) {
            setState(() => _focused = focused);
            if (focused) {
              HapticFeedback.selectionClick();
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: _p.fieldFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _getBorderColor,
                width: _focused ? 2 : 1,
              ),
                          ),
            child: TextFormField(
              controller: widget.controller,
              obscureText: widget.obscureText,
              validator: widget.validator,
              keyboardType: widget.keyboardType,
              style: TextStyle(
                color: _p.text,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                filled: false,
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  color: _p.hint,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                prefixIcon: AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) {
                    return Icon(
                      widget.icon,
                      color: _focused ? _p.accent : _p.iconIdle,
                      size: 20,
                    );
                  },
                ),
                suffixIcon:
                    widget.suffixIcon ??
                    (_hasContent && widget.isValid
                        ? Icon(
                          Icons.check_circle_rounded,
                          color: AuthPalette.success,
                          size: 20,
                        )
                        : null),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ),
        if (widget.errorText != null && _hasContent)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              widget.errorText!,
              style: TextStyle(
                color: AuthPalette.error,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

class EnhancedButton extends StatefulWidget {
  final VoidCallback? onPressed;
  final bool isLoading;
  final String text;
  final bool enabled;

  const EnhancedButton({
    super.key,
    required this.onPressed,
    required this.isLoading,
    required this.text,
    this.enabled = true,
  });

  @override
  State<EnhancedButton> createState() => _EnhancedButtonState();
}

class _EnhancedButtonState extends State<EnhancedButton>
    with SingleTickerProviderStateMixin {
  AuthPalette get _p => AuthPalette.of(context);

  late AnimationController _animController;
  late Animation<double> _scaleAnim;
  late Animation<double> _glowAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnim = Tween<double>(
      begin: 1.0,
      end: 0.98,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _glowAnim = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown:
          widget.enabled && !widget.isLoading
              ? (_) => _animController.forward()
              : null,
      onTapUp:
          widget.enabled && !widget.isLoading
              ? (_) => _animController.reverse()
              : null,
      onTapCancel:
          widget.enabled && !widget.isLoading
              ? () => _animController.reverse()
              : null,
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnim.value,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                gradient:
                    widget.enabled && !widget.isLoading
                        ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [_p.ctaStart, _p.ctaEnd],
                        )
                        : LinearGradient(colors: [_p.disabledFill, _p.disabledFill]),
                borderRadius: BorderRadius.circular(16),
                boxShadow:
                    widget.enabled && !widget.isLoading
                        ? [
                          BoxShadow(
                            color: _p.ctaShadow.withAlpha(
                              ((_p.buttonGlow + (_glowAnim.value * 0.2)) * 255).toInt(),
                            ),
                            blurRadius: 12 + (_glowAnim.value * 8),
                            offset: const Offset(0, 6),
                          ),
                        ]
                        : null,
              ),
              child: ElevatedButton(
                onPressed:
                    widget.enabled && !widget.isLoading
                        ? widget.onPressed
                        : null,
                style: ElevatedButton.styleFrom(
                  enableFeedback: false,
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child:
                    widget.isLoading
                        ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: _p.ctaText,
                            strokeWidth: 2,
                          ),
                        )
                        : Text(
                          widget.text,
                          style: TextStyle(
                            color:
                                widget.enabled ? _p.ctaText : _p.disabledText,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            letterSpacing: -0.2,
                          ),
                        ),
              ),
            ),
          );
        },
      ),
    );
  }
}
