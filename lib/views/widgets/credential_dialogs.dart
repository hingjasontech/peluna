import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:peluna/models/security_settings.dart';

/// Lets the user pick PIN or password when setting up or changing the lock.
Future<LockMethod?> showLockMethodDialog(
  BuildContext context, {
  String title = 'Set Up App Lock',
}) {
  return showDialog<LockMethod>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.pin_outlined),
            title: const Text('PIN'),
            subtitle: const Text('4–8 digits. Fast to type.'),
            onTap: () => Navigator.of(dialogContext).pop(LockMethod.pin),
          ),
          ListTile(
            leading: const Icon(Icons.password_outlined),
            title: const Text('Password'),
            subtitle: const Text('At least 6 characters.'),
            onTap: () => Navigator.of(dialogContext).pop(LockMethod.password),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}

/// Collects a new PIN/password twice. Pops the credential, or null.
Future<String?> showCredentialSetupDialog(
  BuildContext context, {
  required LockMethod method,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CredentialSetupDialog(method: method),
  );
}

/// Asks for the current credential and keeps the dialog open until [verify]
/// accepts it. Pops the verified credential, or null when cancelled.
Future<String?> showVerifyCredentialDialog(
  BuildContext context, {
  required LockMethod method,
  required Future<bool> Function(String credential) verify,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _VerifyCredentialDialog(method: method, verify: verify),
  );
}

/// Picks how long Peluna may stay in the background before it locks.
Future<int?> showAutoLockDialog(BuildContext context, {required int selected}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _AutoLockDialog(selected: selected),
  );
}

class _CredentialSetupDialog extends StatefulWidget {
  const _CredentialSetupDialog({required this.method});

  final LockMethod method;

  @override
  State<_CredentialSetupDialog> createState() => _CredentialSetupDialogState();
}

class _CredentialSetupDialogState extends State<_CredentialSetupDialog> {
  final TextEditingController _credential = TextEditingController();
  final TextEditingController _confirmation = TextEditingController();
  bool _obscure = true;
  String? _error;

  bool get _isPin => widget.method == LockMethod.pin;

  @override
  void dispose() {
    _credential.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  String? _validate(String value) {
    if (_isPin) {
      if (!RegExp(r'^\d{4,8}$').hasMatch(value)) return 'Use 4–8 digits.';
    } else if (value.length < 6) {
      return 'Use at least 6 characters.';
    }
    return null;
  }

  void _save() {
    final value = _credential.text;
    final error = _validate(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (value != _confirmation.text) {
      setState(() => _error = 'Entries do not match.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = widget.method.label;
    final inputFormatters = _isPin
        ? <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ]
        : null;

    return AlertDialog(
      title: Text('Set $label'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'There is no way to recover a forgotten '
                '${widget.method.phrase}. Keep it somewhere safe.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _credential,
                autofocus: true,
                obscureText: _obscure,
                keyboardType: _isPin
                    ? TextInputType.number
                    : TextInputType.visiblePassword,
                inputFormatters: inputFormatters,
                decoration: InputDecoration(
                  labelText: label,
                  errorText: _error,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show' : 'Hide',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmation,
                obscureText: _obscure,
                keyboardType: _isPin
                    ? TextInputType.number
                    : TextInputType.visiblePassword,
                inputFormatters: inputFormatters,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: 'Confirm $label',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _VerifyCredentialDialog extends StatefulWidget {
  const _VerifyCredentialDialog({required this.method, required this.verify});

  final LockMethod method;
  final Future<bool> Function(String credential) verify;

  @override
  State<_VerifyCredentialDialog> createState() =>
      _VerifyCredentialDialogState();
}

class _VerifyCredentialDialogState extends State<_VerifyCredentialDialog> {
  final TextEditingController _credential = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  bool get _isPin => widget.method == LockMethod.pin;

  @override
  void dispose() {
    _credential.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _credential.text.isEmpty) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final valid = await widget.verify(_credential.text);
    if (!mounted) return;

    if (valid) {
      Navigator.of(context).pop(_credential.text);
      return;
    }

    setState(() {
      _busy = false;
      _error = 'Incorrect ${widget.method.label}.';
      _credential.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.method.label;

    return AlertDialog(
      title: Text('Confirm $label'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enter your current ${widget.method.phrase} to continue.'),
            const SizedBox(height: 16),
            TextField(
              controller: _credential,
              autofocus: true,
              obscureText: _obscure,
              enabled: !_busy,
              keyboardType: _isPin
                  ? TextInputType.number
                  : TextInputType.visiblePassword,
              inputFormatters: _isPin
                  ? <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ]
                  : null,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: label,
                errorText: _error,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show' : 'Hide',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Confirm'),
        ),
      ],
    );
  }
}

class _AutoLockDialog extends StatefulWidget {
  const _AutoLockDialog({required this.selected});

  final int selected;

  @override
  State<_AutoLockDialog> createState() => _AutoLockDialogState();
}

class _AutoLockDialogState extends State<_AutoLockDialog> {
  late int _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.selected;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Auto-lock'),
      content: SizedBox(
        width: double.maxFinite,
        child: RadioGroup<int>(
          groupValue: _selected,
          onChanged: (value) {
            if (value != null) setState(() => _selected = value);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final seconds in autoLockDelays)
                RadioListTile<int>(
                  minVerticalPadding: 12,
                  value: seconds,
                  title: Text(autoLockLabel(seconds)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ],
    );
  }
}
