import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/feedback.dart';

/// Privacy & security: sign-in method, Firestore isolation summary, and
/// permanent account deletion backed by `AccountService.deleteAccount`.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _deleting = false;

  static String _providerSummary(AuthProvider auth) {
    final labels = <String>[
      if (auth.hasGoogleProvider) 'Google',
      if (auth.hasPasswordProvider) 'Email & password',
    ];
    return labels.isEmpty ? 'Firebase Authentication' : labels.join(', ');
  }

  Future<void> _sendPasswordReset(String email) async {
    final ok = await context.read<AuthProvider>().sendPasswordReset(email);
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(context, 'Password reset email sent to $email.');
    } else {
      final err = context.read<AuthProvider>().errorMessage;
      if (err != null) showAppSnackBar(context, err);
    }
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete account?', style: AppTextStyles.sectionTitle),
        content: Text(
          'This permanently deletes your NOURU profile, nutritional goals, food logs, daily summaries, weight entries, recipes, favorites, saved photos, and sign-in account. This cannot be undone.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runDelete();
  }

  Future<void> _runDelete() async {
    setState(() => _deleting = true);
    final auth = context.read<AuthProvider>();
    try {
      await auth.deleteAccount();
    } on backend.RecentLoginRequiredException {
      if (!mounted) return;
      final reauthed = await _promptReauthentication(auth);
      if (reauthed && mounted) {
        await _runDeleteAfterReauth(auth);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showAppSnackBar(
          context,
          e.message ?? 'Could not delete account (${e.code}).',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Could not delete account: $e');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _runDeleteAfterReauth(AuthProvider auth) async {
    try {
      await auth.deleteAccount();
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Could not delete account: $e');
    }
  }

  Future<bool> _promptReauthentication(AuthProvider auth) async {
    final passwordController = TextEditingController();
    var busy = false;
    String? error;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('Confirm your identity', style: AppTextStyles.sectionTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'For your security, sign in again before permanently deleting your account.',
                style: AppTextStyles.body,
              ),
              if (auth.hasPasswordProvider) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  enabled: !busy,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    errorText: error,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
              ] else if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: AppTextStyles.caption.copyWith(color: AppColors.error),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  busy ? null : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            if (auth.hasGoogleProvider)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        setDialogState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await auth.reauthenticateWithGoogle();
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(true);
                          }
                        } catch (e) {
                          setDialogState(() {
                            busy = false;
                            error = 'Google verification failed: $e';
                          });
                        }
                      },
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(busy ? 'Verifying...' : 'Verify with Google'),
              ),
            if (auth.hasPasswordProvider)
              TextButton(
                onPressed: busy
                    ? null
                    : () async {
                        final pw = passwordController.text;
                        if (pw.isEmpty) {
                          setDialogState(() => error = 'Enter your password.');
                          return;
                        }
                        setDialogState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await auth.reauthenticateWithPassword(pw);
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop(true);
                          }
                        } on FirebaseAuthException catch (e) {
                          setDialogState(() {
                            busy = false;
                            error = e.message ?? 'Incorrect password.';
                          });
                        } catch (e) {
                          setDialogState(() {
                            busy = false;
                            error = 'Verification failed: $e';
                          });
                        }
                      },
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: Text(busy ? 'Verifying...' : 'Confirm & Delete'),
              ),
          ],
        ),
      ),
    );
    passwordController.dispose();
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final email = auth.email?.trim() ?? '';

    return ShellPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 20, 24),
        children: [
          Row(
            children: [
              const AppBackButton(fallbackLocation: AppRoutes.profile),
              Expanded(
                child: Text(
                  'Privacy & security',
                  style: AppTextStyles.screenTitle,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'How your NOURU account and data are protected.',
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Account & sign-in',
                        style: AppTextStyles.cardTitle,
                      ),
                      const SizedBox(height: 10),
                      if (email.isNotEmpty) ...[
                        _InfoRow(label: 'Signed-in email', value: email),
                        const SizedBox(height: 8),
                      ],
                      _InfoRow(
                        label: 'Sign-in method',
                        value: _providerSummary(auth),
                      ),
                      if (auth.hasPasswordProvider && email.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: auth.isLoading || _deleting
                              ? null
                              : () => _sendPasswordReset(email),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            padding: EdgeInsets.zero,
                          ),
                          icon: const Icon(Icons.lock_reset_rounded, size: 18),
                          label: Text(
                            auth.isResetLoading
                                ? 'Sending reset link...'
                                : 'Send password reset email',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Data protection', style: AppTextStyles.cardTitle),
                      const SizedBox(height: 10),
                      const _SecurityBullet(
                        icon: Icons.verified_user_outlined,
                        text:
                            'Your profile, goals, meals, hydration, and weight entries are isolated under your own account in Firestore and cannot be accessed by other users.',
                      ),
                      const SizedBox(height: 10),
                      const _SecurityBullet(
                        icon: Icons.rule_rounded,
                        text:
                            'Firestore security rules validate fields, types, and numeric ranges on every write.',
                      ),
                      const SizedBox(height: 10),
                      const _SecurityBullet(
                        icon: Icons.photo_outlined,
                        text:
                            'Optional meal and avatar photos are compressed on-device (≤ 480 px, ≤ 150 KB JPEG) and stored privately under your account.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete account',
                        style: AppTextStyles.cardTitle
                            .copyWith(color: AppColors.error),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Permanently erase all your Firestore data and remove your authentication account.',
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _deleting ? null : _confirmDeleteAccount,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                        ),
                        icon: _deleting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.error,
                                ),
                              )
                            : const Icon(Icons.delete_outline_rounded, size: 18),
                        label: Text(
                          _deleting ? 'Deleting account...' : 'Delete account',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _SecurityBullet extends StatelessWidget {
  const _SecurityBullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}
