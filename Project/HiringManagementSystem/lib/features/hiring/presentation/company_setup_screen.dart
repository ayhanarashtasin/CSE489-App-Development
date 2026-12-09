import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';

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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your company'),
        actions: [
          TextButton(
            onPressed: widget.onSignOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              Text(
                'Finish your company account',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Signed in as ${widget.email}. You will be the HR manager of '
                'this company and can post jobs right away.',
              ),
              const SizedBox(height: AppSpacing.xl),
              TextFormField(
                controller: _fullName,
                readOnly: _submitting,
                decoration: const InputDecoration(labelText: 'Full name'),
                textCapitalization: TextCapitalization.words,
                validator: (value) => (value?.trim().length ?? 0) < 2
                    ? 'Enter your full name.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _company,
                readOnly: _submitting,
                decoration: const InputDecoration(labelText: 'Company name'),
                textCapitalization: TextCapitalization.words,
                validator: (value) => (value?.trim().length ?? 0) < 2
                    ? 'Enter your company name.'
                    : null,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error case final message?) ...[
                const SizedBox(height: AppSpacing.md),
                Text(message, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Saving…' : 'Create company'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
