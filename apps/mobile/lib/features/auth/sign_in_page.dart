import 'package:oga/design_system/design_system.dart';
import 'package:oga/l10n/l10n.dart';
import 'package:oga/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _authService = AuthService();
  bool _busy = false;
  String? _error;

  Future<void> _onGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _authService.signInWithGoogle();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openInviteRedeem(BuildContext context) async {
    final token = await showDialog<String?>(
      context: context,
      builder: (ctx) => const _InviteTokenDialog(),
    );
    if (!context.mounted || token == null || token.isEmpty) {
      return;
    }
    var path = token;
    if (path.contains('/invite/')) {
      final i = path.indexOf('/invite/');
      path = path.substring(i + '/invite/'.length);
    }
    path = path.split('?').first.trim();
    if (path.isEmpty) {
      return;
    }
    context.go('/invite/$path');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final emphasized = context.emphasizedTextTheme;
    final horizontal = kSanctuaryScreenPadding(context).left;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: MediaQuery.sizeOf(context).height * 0.55,
            right: -100,
            child: IgnorePointer(
              child: Transform.rotate(
                angle: -0.21,
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(48),
                    color: scheme.primaryContainer.withValues(alpha: 0.12),
                  ),
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(28),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      horizontal,
                      14,
                      horizontal,
                      22,
                    ),
                    child: Row(
                      children: [
                        const AppBrandLogo(height: 40),
                        const SizedBox(width: 12),
                        Text(
                          l10n.signInBrand,
                          style: emphasized.titleLarge?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    horizontal,
                    28,
                    horizontal,
                    40 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.signInWelcomeTitle,
                            textAlign: TextAlign.center,
                            style: emphasized.headlineSmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.signInWelcomeSubtitle,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 32),
                          CozyCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  l10n.signInAccessCardTitle,
                                  style: emphasized.titleMedium?.copyWith(
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  l10n.signInAccessCardDescription,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 28),
                                SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: FilledButton(
                                    onPressed: _busy ? null : _onGoogle,
                                    child: _busy
                                        ? SizedBox(
                                            height: 24,
                                            width: 24,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: scheme.onPrimary,
                                            ),
                                          )
                                        : Text(
                                            l10n.signInContinueWithGoogle,
                                            style: emphasized.labelLarge
                                                ?.copyWith(
                                                  color: scheme.onPrimary,
                                                ),
                                          ),
                                  ),
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 16),
                                  Text(
                                    _error!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.error,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            l10n.signInJoinExistingHomeTitle,
                            textAlign: TextAlign.center,
                            style: emphasized.titleMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.signInJoinExistingHomeDescription,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _openInviteRedeem(context),
                            child: Text(l10n.signInRedeemCode),
                          ),
                          const SizedBox(height: 32),
                          Text(
                            l10n.signInFooterTagline,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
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
        ],
      ),
    );
  }
}

class _InviteTokenDialog extends StatefulWidget {
  const _InviteTokenDialog();

  @override
  State<_InviteTokenDialog> createState() => _InviteTokenDialogState();
}

class _InviteTokenDialogState extends State<_InviteTokenDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.inviteDialogTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          filled: true,
          hintText: l10n.inviteDialogHint,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final t = _controller.text.trim();
            Navigator.pop(context, t.isEmpty ? null : t);
          },
          child: Text(l10n.commonContinue),
        ),
      ],
    );
  }
}
