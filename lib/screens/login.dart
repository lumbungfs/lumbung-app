import 'package:flutter/material.dart';

import '../api.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/file_icon.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final Session _session = context.readSession;
  late final _address = TextEditingController(text: _session.address);
  final _password = TextEditingController();
  late bool _stay = _session.stay;
  bool _hidden = true;
  bool _busy = false;
  String? _addressProblem;
  String? _passwordProblem;

  @override
  void dispose() {
    _address.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _addressProblem = _address.text.trim().isEmpty ? 'Enter the address of your server.' : null;
      _passwordProblem = _password.text.isEmpty ? 'Enter your password.' : null;
    });
    if (_busy || _addressProblem != null || _passwordProblem != null) return;
    setState(() => _busy = true);
    try {
      await _session.login(_address.text, _password.text, stay: _stay);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.status == 401 || e.status == 429) {
          _passwordProblem = e.message;
        } else {
          _addressProblem = e.isDown ? '${e.message}. Check the address, and that your server is on.' : e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = Theme.of(context).textTheme.titleMedium!;
    final tall = FilledButton.styleFrom(minimumSize: const Size.fromHeight(46), textStyle: label.copyWith(fontSize: 15));
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(24, 24, 24, 0), child: Logo()),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Log in to your storage', style: Theme.of(context).textTheme.headlineSmall),
                          if (_session.notice.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_session.notice, style: TextStyle(color: context.look.mute))),
                          const SizedBox(height: 28),
                          Text('Server address', style: label),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _address,
                            keyboardType: TextInputType.url,
                            autocorrect: false,
                            autofillHints: const [AutofillHints.url],
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(fontSize: 15),
                            decoration: InputDecoration(hintText: 'api.example.com or 192.168.1.5', errorText: _addressProblem),
                          ),
                          const SizedBox(height: 16),
                          Text('Password', style: label),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _password,
                            obscureText: _hidden,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: const [AutofillHints.password],
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _login(),
                            style: const TextStyle(fontSize: 15),
                            decoration: InputDecoration(
                              errorText: _passwordProblem,
                              suffixIconConstraints: const BoxConstraints(minWidth: 46),
                              suffixIcon: IconAction(_hidden ? Ph.eye : Ph.eyeSlash, _hidden ? 'Show password' : 'Hide password', size: 18, onTap: () => setState(() => _hidden = !_hidden)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          MergeSemantics(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => setState(() => _stay = !_stay),
                              child: Row(
                                children: [
                                  Transform.translate(
                                    offset: const Offset(-12, 0),
                                    child: Checkbox(
                                      value: _stay,
                                      onChanged: (v) => setState(() => _stay = v!),
                                      side: BorderSide(color: context.look.edge, width: 1.5),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                                    ),
                                  ),
                                  Expanded(child: Transform.translate(offset: const Offset(-12, 0), child: const Text('Stay logged in for 7 days'))),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(style: tall, onPressed: _busy ? null : _login, child: Text(_busy ? 'Logging in…' : 'Log in')),
                        ],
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
