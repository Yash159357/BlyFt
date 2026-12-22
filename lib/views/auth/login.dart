import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:blyft/l10n/app_localizations.dart';

import '../../controller/services/OAuth_service.dart';
import '../../controller/services/auth_service.dart';
import '../../utils/logger.dart';
import '../common_widgets/auth_header.dart';
import 'auth_palette.dart';
import 'forgot_password.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.goToSignupPage,
    required this.goToForgotPasswordPage,
  });

  final VoidCallback goToSignupPage;
  final VoidCallback goToForgotPasswordPage;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  AuthPalette get _p => AuthPalette.of(context);

  // Form state
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  // Validation states
  bool _emailValid = false;
  bool _passwordValid = false;
  String? _emailError;
  String? _passwordError;

  // Animations
  late final AnimationController _fadeController;
  late final AnimationController _slideController;
  late final AnimationController _floatController;
  late final AnimationController _pulseController;
  late final AnimationController _shakeController;

  late final Animation<double> _floatAnim;
  late final Animation<double> _pulseAnim;
  late final Animation<double> _shakeAnim;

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

    // Initialize the missing animations
    _floatAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _shakeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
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
    _passwordController.addListener(_validatePassword);
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _floatController.dispose();
    _pulseController.dispose();
    _shakeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _validateEmail() {
    final email = _emailController.text;
    final isValid =
        email.isNotEmpty &&
        RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
    if (_emailValid != isValid) {
      setState(() {
        _emailValid = isValid;
        _emailError =
            email.isEmpty
                ? null
                : (isValid
                    ? null
                    : AppLocalizations.of(context)!.pleaseEnterValidEmail);
      });
    }
  }

  void _validatePassword() {
    final password = _passwordController.text;
    final isValid = password.length >= 6;
    if (_passwordValid != isValid) {
      setState(() {
        _passwordValid = isValid;
        _passwordError =
            password.isEmpty
                ? null
                : (isValid ? null : 'Password must be at least 6 characters');
      });
    }
  }

  bool get _canLogin => _emailValid && _passwordValid && !_isLoading;

  // Updated login handler with old functionality
  Future<void> _handleLogin() async {
    HapticFeedback.lightImpact();

    if (!_formKey.currentState!.validate()) {
      _shakeController.forward().then((_) => _shakeController.reset());
      HapticFeedback.heavyImpact();
      return;
    }

    setState(() => _isLoading = true);
    FocusScope.of(context).unfocus();

    try {
      // Use the original AuthService functionality
      await AuthService().loginWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
        context: context,
      );

      if (!mounted) return;
      HapticFeedback.mediumImpact();

      // Show success state before navigation (only if login was successful)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle_rounded, color: AuthPalette.success, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Welcome back! Signing you in...',
                style: TextStyle(color: Colors.white),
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
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      _shakeController.forward().then((_) => _shakeController.reset());

      // Handle error - but don't show snackbar for email verification redirects
      String errorMessage = e.toString();
      if (errorMessage.contains('Exception: ')) {
        errorMessage = errorMessage.split('Exception: ').last;
      }

      // Don't show snackbar for email verification related errors as user is already redirected
      if (!errorMessage.contains('verify your email') &&
          !errorMessage.contains('Email not verified')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error_rounded, color: AuthPalette.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage,
                    style: TextStyle(color: Colors.white),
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
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  Widget _buildPortraitLayout(Size size) {
    return Column(
      children: [
        AnimatedHeader(
          title: AppLocalizations.of(context)!.welcomeBack,
          subtitle: AppLocalizations.of(context)!.signInToAccount,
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
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(100),
                      gradient: RadialGradient(
                        center: const Alignment(-0.3, -0.4),
                        radius: 1.2,
                        colors: [
                          AuthPalette.primaryA.withAlpha((0.08 * 255).toInt()),
                          AuthPalette.primaryB.withAlpha((0.02 * 255).toInt()),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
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
                  child: Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(80),
                      gradient: RadialGradient(
                        center: const Alignment(0.4, -0.2),
                        radius: 1.0,
                        colors: [
                          AuthPalette.primaryB.withAlpha((0.06 * 255).toInt()),
                          AuthPalette.primaryA.withAlpha((0.01 * 255).toInt()),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.6, 1.0],
                      ),
                    ),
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
                      color: AuthPalette.primaryB.withAlpha((opacity * 255).toInt()),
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
                  vertical: 24,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Progress indicator
                      LinearProgressIndicator(
                        value:
                            (_emailValid && _passwordValid)
                                ? 1.0
                                : (_emailValid || _passwordValid)
                                ? 0.5
                                : 0.0,
                        backgroundColor: _p.divider,
                        valueColor: AlwaysStoppedAnimation(AuthPalette.primaryB),
                        minHeight: 2,
                      ),

                      const SizedBox(height: 24),

                      EnhancedTextField(
                        controller: _emailController,
                        label: AppLocalizations.of(context)!.emailAddress,
                        hintText: AppLocalizations.of(context)!.enterYourEmail,
                        icon: Icons.mail_outline_rounded,
                        keyboardType: TextInputType.emailAddress,
                        isValid: _emailValid,
                        errorText: _emailError,
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return AppLocalizations.of(
                              context,
                            )!.emailIsRequired;
                          }
                          if (!RegExp(
                            r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                          ).hasMatch(v)) {
                            return AppLocalizations.of(
                              context,
                            )!.pleaseEnterValidEmail;
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      EnhancedTextField(
                        controller: _passwordController,
                        label: AppLocalizations.of(context)!.password,
                        hintText:
                            AppLocalizations.of(context)!.enterYourPassword,
                        icon: Icons.lock_outline_rounded,
                        obscureText: _obscurePassword,
                        isValid: _passwordValid,
                        errorText: _passwordError,
                        suffixIcon: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _obscurePassword = !_obscurePassword,
                            );
                          },
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              // Fixed visibility icon logic to match old code
                              _obscurePassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              key: ValueKey(_obscurePassword),
                              color: _passwordValid ? AuthPalette.success : AuthPalette.primaryA,
                              size: 20,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return AppLocalizations.of(
                              context,
                            )!.passwordIsRequired;
                          }
                          if (v.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 16),

                      // Forgot password aligned to right
                      Row(
                        children: [
                          const Spacer(),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              FocusScope.of(context).unfocus();
                              Future.delayed(Duration.zero, () {
                                widget.goToForgotPasswordPage();
                              });
                            },
                            child: Text(
                              'Forgot Password?',
                              style: TextStyle(
                                color: _p.accent,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Enhanced login button (centered and wider)
                      Center(
                        child: SizedBox(
                          width: double.infinity,
                          child: EnhancedButton(
                            onPressed: _canLogin ? _handleLogin : null,
                            isLoading: _isLoading,
                            text: AppLocalizations.of(context)!.loginButton,
                            enabled: _canLogin,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Divider with better styling
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 1,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    _p.divider.withAlpha(0),
                                    _p.divider,
                                    _p.divider.withAlpha(0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              AppLocalizations.of(context)!.orContinueWith,
                              style: TextStyle(
                                color: _p.mutedText,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: 1,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    _p.divider.withAlpha(0),
                                    _p.divider,
                                    _p.divider.withAlpha(0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Social login buttons
                      Row(
                        children: [
                          Expanded(
                            child: EnhancedSocialButton(
                              onPressed: () async {
                                HapticFeedback.lightImpact();
                                setState(() => _isLoading = true);

                                try {
                                  final success =
                                      await OAuthService.signInWithGoogle(
                                        context,
                                      );
                                  if (!success) {
                                    // User cancelled or other non-error condition
                                    Log.w(
                                      '<LOGIN_SCREEN> Google sign in was not completed',
                                    );
                                  }
                                } catch (e) {
                                  Log.e(
                                    '<LOGIN_SCREEN> Google sign in error: $e',
                                  );
                                  // Error handling is done in OAuthService
                                } finally {
                                  if (mounted) {
                                    setState(() => _isLoading = false);
                                  }
                                }
                              },
                              icon: Icons.g_mobiledata_rounded,
                              text: AppLocalizations.of(context)!.google,
                              iconColor: const Color(0xFFDB4437),
                              imagePath: 'assets/logos/google.png',
                              isLoading: _isLoading,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: EnhancedSocialButton(
                              onPressed: () async {
                                HapticFeedback.lightImpact();
                                setState(() => _isLoading = true);

                                try {
                                  final success =
                                      await OAuthService.signInWithApple(
                                        context,
                                      );
                                  if (!success) {
                                    // User cancelled or other non-error condition
                                    Log.w(
                                      '<LOGIN_SCREEN> Apple sign in was not completed',
                                    );
                                  }
                                } catch (e) {
                                  Log.e(
                                    '<LOGIN_SCREEN> Apple sign in error: $e',
                                  );
                                  // Error handling is done in OAuthService
                                } finally {
                                  if (mounted) {
                                    setState(() => _isLoading = false);
                                  }
                                }
                              },
                              icon: Icons.apple_rounded,
                              text: AppLocalizations.of(context)!.apple,
                              iconColor: _p.text,
                              isLoading: _isLoading,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // Create account section - inline
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            widget.goToSignupPage();
                          },
                          child: Text.rich(
                            TextSpan(
                              text: "Don't have an account? ",
                              style: TextStyle(
                                color: _p.mutedText,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              children: [
                                TextSpan(
                                  text:
                                      AppLocalizations.of(
                                        context,
                                      )!.createAccount2,
                                  style: TextStyle(
                                    color: _p.accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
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
}

// -------------------- Enhanced Components --------------------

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
    if (widget.isValid && _hasContent) return AuthPalette.success;
    if (_focused) return AuthPalette.primaryA;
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
              boxShadow:
                  _focused
                      ? [
                        BoxShadow(
                          color: AuthPalette.primaryA.withAlpha((0.1 * 255).toInt()),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                      : null,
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
                      color: Color.lerp(
                        _focused ? AuthPalette.primaryA : _p.iconIdle,
                        widget.isValid && _hasContent
                            ? AuthPalette.success
                            : (_focused ? AuthPalette.primaryA : _p.iconIdle),
                        _animation.value,
                      ),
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

class EnhancedSocialButton extends StatefulWidget {
  final Future<void> Function() onPressed; // Changed to Future<void>
  final IconData icon;
  final String text;
  final Color iconColor;
  final String? imagePath;
  final bool isLoading; // Add loading parameter

  const EnhancedSocialButton({
    super.key,
    required this.onPressed,
    required this.icon,
    required this.text,
    required this.iconColor,
    this.imagePath,
    this.isLoading = false, // Default to false
  });

  @override
  State<EnhancedSocialButton> createState() => _EnhancedSocialButtonState();
}

class _EnhancedSocialButtonState extends State<EnhancedSocialButton>
    with SingleTickerProviderStateMixin {
  AuthPalette get _p => AuthPalette.of(context);

  late AnimationController _hoverController;
  late Animation<double> _hoverAnim;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _hoverAnim = CurvedAnimation(
      parent: _hoverController,
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown:
          widget.isLoading
              ? null
              : (_) {
                setState(() => _isHovered = true);
                _hoverController.forward();
              },
      onTapUp:
          widget.isLoading
              ? null
              : (_) {
                setState(() => _isHovered = false);
                _hoverController.reverse();
              },
      onTapCancel: () {
        setState(() => _isHovered = false);
        _hoverController.reverse();
      },
      child: AnimatedBuilder(
        animation: _hoverAnim,
        builder: (context, child) {
          return Transform.scale(
            scale: 1.0 - (_hoverAnim.value * 0.02),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Color.lerp(
                  _p.buttonTop,
                  _p.buttonBottom,
                  _hoverAnim.value,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color:
                      Color.lerp(
                        _p.buttonBorder,
                        _p.buttonBorderStrong,
                        _hoverAnim.value,
                      )!,
                  width: 1,
                ),
                boxShadow:
                    _isHovered
                        ? [
                          BoxShadow(
                            color: widget.iconColor.withAlpha(
                              (0.1 * 255).toInt(),
                            ),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                        : null,
              ),
              child: ElevatedButton(
                onPressed: widget.isLoading ? null : widget.onPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child:
                    widget.isLoading
                        ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _p.text,
                            ),
                          ),
                        )
                        : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            widget.imagePath != null
                                ? Image.asset(
                                  widget.imagePath!,
                                  fit: BoxFit.contain,
                                  width: 24,
                                  height: 24,
                                  errorBuilder: (_, __, ___) {
                                    return Icon(
                                      widget.icon,
                                      color: widget.iconColor,
                                      size: 24,
                                    );
                                  },
                                )
                                : Icon(
                                  widget.icon,
                                  color: widget.iconColor,
                                  size: 24,
                                ),

                            const SizedBox(width: 12),
                            Text(
                              widget.text,
                              style: TextStyle(
                                color: _p.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
              ),
            ),
          );
        },
      ),
    );
  }
}
