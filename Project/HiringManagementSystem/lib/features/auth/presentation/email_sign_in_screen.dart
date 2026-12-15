import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/estely_components.dart';
import '../data/supabase_auth_repository.dart';

/// Sign-in for HR and candidates, plus company (HR) account creation (D021),
/// styled after Estely's dark-forest hero header + rising 28dp rounded sheet.
class EmailSignInScreen extends StatefulWidget {
  const EmailSignInScreen({
    required this.onSignIn,
    this.onSignUp,
    this.notice,
    this.startWithSignUp = false,
    super.key,
  });

  static const minPasswordLength = 8;

  final Future<void> Function(String email, String password) onSignIn;

  /// Returns a notice to show after the account is created (for example
  /// "check your email"), or `null` when the user is already signed in.
  final Future<String?> Function(HrSignUp details)? onSignUp;
  final String? notice;
  final bool startWithSignUp;

  @override
  State<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends State<EmailSignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _company = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _submitting = false;
  bool _obscurePassword = true;
  late bool _creatingAccount = widget.startWithSignUp;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _fullName.dispose();
    _company.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() {
      _creatingAccount = !_creatingAccount;
      _error = null;
      _info = null;
      _confirmPassword.clear();
    });
    _formKey.currentState?.reset();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final creating = _creatingAccount;
    setState(() {
      _submitting = true;
      _error = null;
      _info = null;
    });
    try {
      final email = _email.text.trim();
      if (creating) {
        final notice = await widget.onSignUp!((
          fullName: _fullName.text.trim(),
          companyName: _company.text.trim(),
          email: email,
          password: _password.text,
        ));
        if (!mounted || notice == null) return;
        setState(() {
          _creatingAccount = false;
          _info = notice;
          _password.clear();
          _confirmPassword.clear();
        });
      } else {
        await widget.onSignIn(email, _password.text);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AppFailure
            ? error.message
            : creating
            ? 'Could not create the account. Check your connection and try again.'
            : 'Could not sign in. Check your connection and try again.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    final canCreate = widget.onSignUp != null;
    final creating = _creatingAccount && canCreate;
    final title = creating ? 'Create company account' : 'Sign in';
    final busyLabel = creating ? 'Creating account…' : 'Signing in…';
    final notice = _info ?? widget.notice;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EstelyBrandHeader(
              brandTitle: 'GradGate',
              leading: canPop
                  ? EstelyCircleIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      translucent: true,
                      onPressed: () => Navigator.of(context).maybePop(),
                    )
                  : null,
              headline: creating
                  ? 'Launch your hiring pipeline in minutes'
                  : 'Your hiring & exam workspace is ready',
            ),
            Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: BoxDecoration(
                  color: estely.bg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppSpacing.sheetRadius),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.space20,
                          AppSpacing.xl,
                          AppSpacing.space20,
                          AppSpacing.xl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(title, style: theme.textTheme.headlineSmall),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              creating
                                  ? 'For employers. You become the HR manager of your company and can invite your team later.'
                                  : 'Candidates: use the login ID and temporary password from your exam invitation email.',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            if (notice != null) ...<Widget>[
                              Semantics(
                                liveRegion: true,
                                child: Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: estely.sage,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: estely.line),
                                  ),
                                  child: Text(
                                    notice,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: estely.ink,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            AutofillGroup(
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    if (creating) ...<Widget>[
                                      TextFormField(
                                        controller: _fullName,
                                        readOnly: _submitting,
                                        decoration: const InputDecoration(
                                          labelText: 'Full name',
                                          prefixIcon: Icon(
                                            Icons.person_outline_rounded,
                                          ),
                                        ),
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofillHints: const [
                                          AutofillHints.name,
                                        ],
                                        textInputAction: TextInputAction.next,
                                        validator: (value) =>
                                            (value?.trim().length ?? 0) < 2
                                            ? 'Enter your full name.'
                                            : null,
                                      ),
                                      const SizedBox(height: AppSpacing.md),
                                      TextFormField(
                                        controller: _company,
                                        readOnly: _submitting,
                                        decoration: const InputDecoration(
                                          labelText: 'Company name',
                                          prefixIcon: Icon(
                                            Icons.business_outlined,
                                          ),
                                        ),
                                        textCapitalization:
                                            TextCapitalization.words,
                                        autofillHints: const [
                                          AutofillHints.organizationName,
                                        ],
                                        textInputAction: TextInputAction.next,
                                        validator: (value) =>
                                            (value?.trim().length ?? 0) < 2
                                            ? 'Enter your company name.'
                                            : null,
                                      ),
                                      const SizedBox(height: AppSpacing.md),
                                    ],
                                    TextFormField(
                                      controller: _email,
                                      readOnly: _submitting,
                                      decoration: InputDecoration(
                                        labelText: creating
                                            ? 'Work email'
                                            : 'Email',
                                        prefixIcon: const Icon(
                                          Icons.mail_outline_rounded,
                                        ),
                                      ),
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      autofillHints: <String>[
                                        creating
                                            ? AutofillHints.email
                                            : AutofillHints.username,
                                      ],
                                      autocorrect: false,
                                      validator: (value) =>
                                          value == null ||
                                              !value.trim().contains('@')
                                          ? 'Enter your email address.'
                                          : null,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    TextFormField(
                                      controller: _password,
                                      readOnly: _submitting,
                                      decoration: InputDecoration(
                                        labelText: 'Password',
                                        prefixIcon: const Icon(
                                          Icons.lock_outline_rounded,
                                        ),
                                        helperText: creating
                                            ? 'At least ${EmailSignInScreen.minPasswordLength} characters.'
                                            : null,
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
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      obscureText: _obscurePassword,
                                      enableSuggestions: false,
                                      autocorrect: false,
                                      autofillHints: <String>[
                                        creating
                                            ? AutofillHints.newPassword
                                            : AutofillHints.password,
                                      ],
                                      textInputAction: creating
                                          ? TextInputAction.next
                                          : TextInputAction.done,
                                      validator: (value) {
                                        if (value == null || value.isEmpty) {
                                          return 'Enter your password.';
                                        }
                                        if (creating &&
                                            value.length <
                                                EmailSignInScreen
                                                    .minPasswordLength) {
                                          return 'Use at least ${EmailSignInScreen.minPasswordLength} characters.';
                                        }
                                        return null;
                                      },
                                      onFieldSubmitted: creating
                                          ? null
                                          : (_) => _submit(),
                                    ),
                                    if (creating) ...<Widget>[
                                      const SizedBox(height: AppSpacing.md),
                                      TextFormField(
                                        controller: _confirmPassword,
                                        readOnly: _submitting,
                                        decoration: const InputDecoration(
                                          labelText: 'Confirm password',
                                          prefixIcon: Icon(
                                            Icons.lock_outline_rounded,
                                          ),
                                        ),
                                        obscureText: _obscurePassword,
                                        enableSuggestions: false,
                                        autocorrect: false,
                                        autofillHints: const [
                                          AutofillHints.newPassword,
                                        ],
                                        textInputAction: TextInputAction.done,
                                        validator: (value) =>
                                            value != _password.text
                                            ? 'Passwords do not match.'
                                            : null,
                                        onFieldSubmitted: (_) => _submit(),
                                      ),
                                    ],
                                    if (_error case final message?) ...<Widget>[
                                      const SizedBox(height: AppSpacing.md),
                                      Semantics(
                                        liveRegion: true,
                                        child: Container(
                                          padding: const EdgeInsets.all(
                                            AppSpacing.md,
                                          ),
                                          decoration: BoxDecoration(
                                            color: context
                                                .semanticColors
                                                .errorContainer,
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Text(
                                            message,
                                            style: TextStyle(
                                              color:
                                                  context.semanticColors.error,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: AppSpacing.xl),
                                    FilledButton(
                                      onPressed: _submitting ? null : _submit,
                                      style: FilledButton.styleFrom(
                                        minimumSize: const Size(
                                          double.infinity,
                                          AppSpacing.buttonHeight,
                                        ),
                                      ),
                                      child: Text(
                                        _submitting ? busyLabel : title,
                                      ),
                                    ),
                                    if (canCreate) ...<Widget>[
                                      const SizedBox(height: AppSpacing.md),
                                      TextButton(
                                        onPressed: _submitting
                                            ? null
                                            : _toggleMode,
                                        child: Text(
                                          creating
                                              ? 'Already have an account? Sign in'
                                              : 'Hiring? Create a company account',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
