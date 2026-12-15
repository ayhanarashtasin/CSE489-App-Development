import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/estely_components.dart';

/// Completes HR registration for an account that has no company yet.
class CompanySetupScreen extends StatefulWidget {
  const CompanySetupScreen({
    required this.email,
    required this.onRegister,
    required this.onSignOut,
    this.initialName,
    super.key,
  });

  final String email;
  final String? initialName;
  final Future<void> Function({
    required String companyName,
    required String fullName,
  })
  onRegister;
  final VoidCallback onSignOut;

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _fullName = TextEditingController(
    text: widget.initialName == widget.email ? '' : widget.initialName,
  );
  final _company = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _company.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onRegister(
        companyName: _company.text.trim(),
        fullName: _fullName.text.trim(),
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppFailure
              ? error.message
              : 'Could not register the company. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            EstelyBrandHeader(
              brandTitle: 'Set up your company',
              headline: 'Finish your company account',
              subtitle:
                  'Signed in as ${widget.email}. You will be the HR manager '
                  'of this company and can post jobs right away.',
              trailing: TextButton(
                onPressed: widget.onSignOut,
                style: TextButton.styleFrom(
                  foregroundColor: EstelyPalette.brandGroundInk,
                  backgroundColor: EstelyPalette.nightGlass,
                ),
                child: const Text('Sign out'),
              ),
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
                      child: Form(
                        key: _formKey,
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
                              TextFormField(
                                controller: _fullName,
                                readOnly: _submitting,
                                decoration: const InputDecoration(
                                  labelText: 'Full name',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                                textCapitalization: TextCapitalization.words,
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
                                  prefixIcon: Icon(Icons.business_outlined),
                                ),
                                textCapitalization: TextCapitalization.words,
                                validator: (value) =>
                                    (value?.trim().length ?? 0) < 2
                                    ? 'Enter your company name.'
                                    : null,
                                onFieldSubmitted: (_) => _submit(),
                              ),
                              if (_error case final message?) ...<Widget>[
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  message,
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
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
                                  _submitting ? 'Saving…' : 'Create company',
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
            ),
          ],
        ),
      ),
    );
  }
}
