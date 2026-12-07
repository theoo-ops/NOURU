import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../router/app_router.dart';

/// Maroon splash with the logo and a curved light bottom section.
/// Goes to Today when the progress bar fills (~2 s).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDurations.splash,
  );

  @override
  void initState() {
    super.initState();
    _controller
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          final signedIn = context.read<AuthProvider>().isSignedIn;
          context.go(signedIn ? AppRoutes.today : AppRoutes.login);
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.primary,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final bottomHeight = (constraints.maxHeight * 0.3).clamp(200.0, 300.0);
            final logoWidth = math.min(constraints.maxWidth * 0.72, 340.0);
            return Column(
              children: [
                Expanded(
                  child: SafeArea(
                    bottom: false,
                    child: Center(child: _Logo(width: logoWidth)),
                  ),
                ),
                SizedBox(
                  height: bottomHeight,
                  child: Stack(
                    children: [
                      // Rose wave behind the light section.
                      Positioned.fill(
                        child: ClipPath(
                          clipper: const _TopCurveClipper(),
                          child: ColoredBox(
                            color: AppColors.accent.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        top: 16,
                        child: ClipPath(
                          clipper: const _TopCurveClipper(),
                          child: ColoredBox(
                            color: AppColors.splashBottom,
                            child: SafeArea(
                              top: false,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const SizedBox(height: 24),
                                  Text(
                                    AppStrings.tagline,
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.sectionTitle.copyWith(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  AnimatedBuilder(
                                    animation: _controller,
                                    builder: (context, _) => ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: SizedBox(
                                        width: 72,
                                        height: 4,
                                        child: LinearProgressIndicator(
                                          value: _controller.value,
                                          backgroundColor: AppColors.ringTrack,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Exported Figma logo, or a text version if the asset is missing.
class _Logo extends StatelessWidget {
  const _Logo({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${AppStrings.appName}, ${AppStrings.fullName}',
      child: Image.asset(
        AppAssets.logo,
        width: width,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.rice_bowl_outlined, color: Colors.white, size: 44),
            const SizedBox(height: 4),
            Text(
              AppStrings.appName,
              style: AppTextStyles.bigNumber.copyWith(
                fontSize: 52,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: 3,
              ),
            ),
            Text(
              AppStrings.fullName,
              style: AppTextStyles.cardTitle.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clips a rectangle so its top edge is a gentle upward arc.
class _TopCurveClipper extends CustomClipper<Path> {
  const _TopCurveClipper();

  static const double _depth = 40;

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, _depth)
      ..quadraticBezierTo(size.width / 2, -_depth * 0.6, size.width, _depth)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_TopCurveClipper oldClipper) => false;
}
