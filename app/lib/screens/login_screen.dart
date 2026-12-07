import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/validators.dart';
import '../providers/auth_provider.dart';
import '../widgets/buttons.dart';
import '../widgets/feedback.dart';
import '../widgets/segmented_toggle.dart';

enum _AuthMode { signIn, signUp }

/// Sign-in and account-creation screen styled with NOURU's plum/blush theme.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _infoMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool get _isSignUp => _mode == _AuthMode.signUp;

  void _switchMode(_AuthMode next) {
    if (_mode == next) return;
    context.read<AuthProvider>().clearError();
    _formKey.currentState?.reset();
    setState(() {
      _mode = next;
      _infoMessage = null;
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _infoMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>();
    if (_isSignUp) {
      await auth.signUpWithEmail(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      await auth.signInWithEmail(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }

  Future<void> _forgotPassword() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    if (Validators.email(email) != null) {
      showAppSnackBar(
        context,
        'Enter your email address first to reset your password.',
      );
      return;
    }

    final ok = await context.read<AuthProvider>().sendPasswordReset(email);
    if (!mounted || !ok) return;
    setState(() => _infoMessage = 'Password reset link sent to $email.');
    showAppSnackBar(context, 'Password reset email sent.');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.translucent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final headerHeight =
                  (constraints.maxHeight * 0.28).clamp(168.0, 230.0);
              final logoWidth = math.min(constraints.maxWidth * 0.54, 220.0);

              return Column(
                children: [
                  _CurvedHeader(height: headerHeight, logoWidth: logoWidth),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 400),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  _isSignUp
                                      ? 'Create your account'
                                      : 'Welcome back',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.greeting,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _isSignUp
                                      ? 'Start tracking your meals, hydration, and nutrition goals.'
                                      : 'Track your daily meals, macros, and Pinoy favorites.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.subtitle
                                      .copyWith(fontSize: 13.5),
                                ),
                                const SizedBox(height: 18),
                                SegmentedToggle<_AuthMode>(
                                  options: _AuthMode.values,
                                  selected: _mode,
                                  labelBuilder: (m) => m == _AuthMode.signIn
                                      ? 'Sign in'
                                      : 'Create account',
                                  onChanged: _switchMode,
                                ),
                                if (auth.errorMessage != null) ...[
                                  const SizedBox(height: 14),
                                  _StatusBanner(
                                    message: auth.errorMessage!,
                                    color: AppColors.error,
                                    icon: Icons.error_outline_rounded,
                                  ),
                                ],
                                if (_infoMessage != null) ...[
                                  const SizedBox(height: 14),
                                  _StatusBanner(
                                    message: _infoMessage!,
                                    color: AppColors.success,
                                    icon: Icons.check_circle_outline_rounded,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Form(
                                  key: _formKey,
                                  child: AutofillGroup(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (_isSignUp) ...[
                                          TextFormField(
                                            controller: _nameController,
                                            enabled: !auth.isLoading,
                                            textInputAction:
                                                TextInputAction.next,
                                            textCapitalization:
                                                TextCapitalization.words,
                                            autofillHints: const [
                                              AutofillHints.name,
                                            ],
                                            decoration: _fieldDecoration(
                                              label: 'Full name',
                                              hint: 'Juan Dela Cruz',
                                              icon: Icons.person_outline_rounded,
                                            ),
                                            validator: Validators.displayName,
                                          ),
                                          const SizedBox(height: 12),
                                        ],
                                        TextFormField(
                                          controller: _emailController,
                                          enabled: !auth.isLoading,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.next,
                                          autocorrect: false,
                                          autofillHints: const [
                                            AutofillHints.email,
                                          ],
                                          decoration: _fieldDecoration(
                                            label: 'Email address',
                                            hint: 'you@example.com',
                                            icon: Icons.mail_outline_rounded,
                                          ),
                                          validator: Validators.email,
                                        ),
                                        const SizedBox(height: 12),
                                        TextFormField(
                                          controller: _passwordController,
                                          enabled: !auth.isLoading,
                                          obscureText: _obscurePassword,
                                          textInputAction: _isSignUp
                                              ? TextInputAction.next
                                              : TextInputAction.done,
                                          autofillHints: [
                                            _isSignUp
                                                ? AutofillHints.newPassword
                                                : AutofillHints.password,
                                          ],
                                          onFieldSubmitted: _isSignUp
                                              ? null
                                              : (_) => _submit(),
                                          decoration: _fieldDecoration(
                                            label: 'Password',
                                            hint: _isSignUp
                                                ? 'At least 6 characters'
                                                : 'Enter your password',
                                            icon: Icons.lock_outline_rounded,
                                            suffixIcon: IconButton(
                                              tooltip: _obscurePassword
                                                  ? 'Show password'
                                                  : 'Hide password',
                                              onPressed: () => setState(
                                                () => _obscurePassword =
                                                    !_obscurePassword,
                                              ),
                                              icon: Icon(
                                                _obscurePassword
                                                    ? Icons.visibility_outlined
                                                    : Icons
                                                        .visibility_off_outlined,
                                                color: AppColors.textSecondary,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                          validator: (v) => Validators.password(
                                            v,
                                            requireMinLength: _isSignUp,
                                          ),
                                        ),
                                        if (_isSignUp) ...[
                                          const SizedBox(height: 12),
                                          TextFormField(
                                            controller: _confirmController,
                                            enabled: !auth.isLoading,
                                            obscureText: _obscureConfirm,
                                            textInputAction:
                                                TextInputAction.done,
                                            autofillHints: const [
                                              AutofillHints.newPassword,
                                            ],
                                            onFieldSubmitted: (_) => _submit(),
                                            decoration: _fieldDecoration(
                                              label: 'Confirm password',
                                              hint: 'Re-enter your password',
                                              icon: Icons.lock_outline_rounded,
                                              suffixIcon: IconButton(
                                                tooltip: _obscureConfirm
                                                    ? 'Show password'
                                                    : 'Hide password',
                                                onPressed: () => setState(
                                                  () => _obscureConfirm =
                                                      !_obscureConfirm,
                                                ),
                                                icon: Icon(
                                                  _obscureConfirm
                                                      ? Icons
                                                          .visibility_outlined
                                                      : Icons
                                                          .visibility_off_outlined,
                                                  color:
                                                      AppColors.textSecondary,
                                                  size: 20,
                                                ),
                                              ),
                                            ),
                                            validator: (v) =>
                                                Validators.confirmPassword(
                                              v,
                                              _passwordController.text,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                if (!_isSignUp)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: auth.isLoading
                                          ? null
                                          : _forgotPassword,
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.accent,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 6,
                                        ),
                                      ),
                                      child: Text(
                                        auth.isResetLoading
                                            ? 'Sending reset link...'
                                            : 'Forgot password?',
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.accent,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 18),
                                SizedBox(
                                  width: double.infinity,
                                  child: PrimaryButton(
                                    height: 52,
                                    label: auth.isEmailLoading
                                        ? (_isSignUp
                                            ? 'Creating account...'
                                            : 'Signing in...')
                                        : (_isSignUp
                                            ? 'Create account'
                                            : 'Sign in'),
                                    onPressed:
                                        auth.isLoading ? null : _submit,
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const _OrDivider(),
                                const SizedBox(height: 18),
                                _GoogleSignInButton(
                                  isLoading: auth.isGoogleLoading,
                                  onPressed: auth.isLoading
                                      ? null
                                      : () => context
                                          .read<AuthProvider>()
                                          .signInWithGoogle(),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _isSignUp
                                          ? 'Already have an account? '
                                          : "Don't have an account? ",
                                      style: AppTextStyles.caption,
                                    ),
                                    GestureDetector(
                                      onTap: auth.isLoading
                                          ? null
                                          : () => _switchMode(
                                                _isSignUp
                                                    ? _AuthMode.signIn
                                                    : _AuthMode.signUp,
                                              ),
                                      child: Text(
                                        _isSignUp ? 'Sign in' : 'Create one',
                                        style: AppTextStyles.caption.copyWith(
                                          color: AppColors.accent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Your meals, hydration, and goals stay private to your account.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    OutlineInputBorder border(Color color, {double width = 1.2}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: AppTextStyles.subtitle,
      hintStyle: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
      prefixIcon: Icon(icon, size: 20, color: AppColors.textSecondary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: border(AppColors.divider),
      disabledBorder: border(AppColors.divider),
      focusedBorder: border(AppColors.primary, width: 1.6),
      errorBorder: border(AppColors.error),
      focusedErrorBorder: border(AppColors.error, width: 1.6),
    );
  }
}

class _CurvedHeader extends StatelessWidget {
  const _CurvedHeader({required this.height, required this.logoWidth});

  final double height;
  final double logoWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ColoredBox(
        color: AppColors.primary,
        child: Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: Center(
                  child: Semantics(
                    label: '${AppStrings.appName}, ${AppStrings.fullName}',
                    child: Image.asset(
                      AppAssets.logo,
                      width: logoWidth,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.rice_bowl_outlined,
                            color: Colors.white,
                            size: 36,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppStrings.appName,
                            style: AppTextStyles.bigNumber.copyWith(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 3,
                            ),
                          ),
                          Text(
                            AppStrings.fullName,
                            style: AppTextStyles.cardTitle
                                .copyWith(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 42,
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ClipPath(
                      clipper: const _TopCurveClipper(),
                      child: ColoredBox(
                        color: AppColors.accent.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    top: 12,
                    child: ClipPath(
                      clipper: _TopCurveClipper(),
                      child: ColoredBox(color: AppColors.background),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('or', style: AppTextStyles.caption),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({
    required this.isLoading,
    required this.onPressed,
  });

  final bool isLoading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          disabledBackgroundColor: AppColors.surface,
          disabledForegroundColor: AppColors.textSecondary,
          overlayColor: AppColors.blush,
          side: const BorderSide(color: AppColors.divider, width: 1.5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Signing in...',
                style: AppTextStyles.button.copyWith(
                  fontSize: 15,
                  color: AppColors.textSecondary,
                ),
              ),
            ] else ...[
              const CustomPaint(
                size: Size.square(20),
                painter: _GoogleMarkPainter(),
              ),
              const SizedBox(width: 12),
              Text(
                'Continue with Google',
                style: AppTextStyles.button.copyWith(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final stroke = size.width * 0.20;
    final radius = size.width * 0.39;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    const deg = math.pi / 180;
    // Red (top), Yellow (left), Green (bottom), Blue (right + crossbar).
    canvas.drawArc(
      rect,
      -145 * deg,
      108 * deg,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      145 * deg,
      72 * deg,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      34 * deg,
      113 * deg,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    canvas.drawArc(
      rect,
      -8 * deg,
      45 * deg,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + radius + stroke * 0.46, center.dy),
      arcPaint(const Color(0xFF4285F4)),
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}

class _TopCurveClipper extends CustomClipper<Path> {
  const _TopCurveClipper();

  static const double _depth = 28;

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, _depth)
      ..quadraticBezierTo(size.width / 2, -_depth * 0.55, size.width, _depth)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_TopCurveClipper oldClipper) => false;
}
