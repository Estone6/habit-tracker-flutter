import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../core/badge.dart';

/// Name and email, then a 4-digit code. Demo only: any code is accepted.
/// To go live, call your auth service in [_sendCode] and [_verify].
class SignIn extends StatefulWidget {
  const SignIn({super.key});
  @override
  State<SignIn> createState() => _SignInState();
}

enum _Check { idle, checking, ok }

class _SignInState extends State<SignIn> {
  late final _name = TextEditingController();
  late final _email = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  bool _codeStep = false, _tried = false, _ready = false;
  _Check _check = _Check.idle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final s = StoreScope.of(context);
    _name.text = s.name;
    _email.text = s.email;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().isEmpty ? 'Enter your name' : null;
  String? get _emailError =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())
      ? null
      : 'Enter an email like maya@example.com';

  void _sendCode() {
    if (_nameError != null || _emailError != null) {
      HapticFeedback.heavyImpact();
      return setState(() => _tried = true);
    }
    HapticFeedback.lightImpact();
    setState(() => _codeStep = true);
    // Once the code form is the one showing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _codeStep) _codeFocus.requestFocus();
    });
  }

  Future<void> _verify() async {
    if (_code.text.length < 4 || _check != _Check.idle) return;
    final store = StoreScope.of(context);
    _codeFocus.unfocus();
    setState(() => _check = _Check.checking);
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _check = _Check.ok);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (mounted) store.signIn(_name.text.trim(), _email.text.trim());
  }

  void _back() {
    _codeFocus.unfocus();
    setState(() {
      _codeStep = false;
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final returning = store.name.isNotEmpty;
    return PopScope(
      canPop: !_codeStep,
      onPopInvokedWithResult: (did, _) {
        if (!did && _check == _Check.idle) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    // Fills up as you go, like a day does.
                    NameBadge(
                      name: _name.text.trim(),
                      progress: _check == _Check.ok
                          ? 1
                          : (_nameError == null ? .3 : 0) +
                                (_emailError == null ? .3 : 0) +
                                _code.text.length * .08,
                    ),
                    const SizedBox(height: 26),
                    AnimatedSize(
                      duration: M.of(context, M.base),
                      curve: M.out,
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      // One autofill session for both steps. Closing it between them
                      // would also close the code field's keyboard.
                      child: AutofillGroup(
                        // Forward comes in from the right, back from the left.
                        child: Layers(
                          fill: false,
                          index: _codeStep ? 1 : 0,
                          children: [_details(returning), _codeForm()],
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
    );
  }

  Widget _details(bool returning) => Column(
    key: const ValueKey('details'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        returning ? 'Welcome Back' : 'Save Your\nProgress',
        textAlign: TextAlign.center,
        style: T.title,
      ),
      const SizedBox(height: 24),
      Field(
        'Name',
        _name,
        key: const ValueKey('name'),
        hint: 'Maya',
        maxLength: 60,
        action: TextInputAction.next,
        autofill: const [AutofillHints.givenName],
        error: _tried ? _nameError : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      Field(
        'Email',
        _email,
        key: const ValueKey('email'),
        hint: 'maya@example.com',
        type: TextInputType.emailAddress,
        action: TextInputAction.done,
        autofill: const [AutofillHints.email],
        error: _tried ? _emailError : null,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _sendCode(),
      ),
      const SizedBox(height: 24),
      PillButton('Continue', key: const ValueKey('continue'), onTap: _sendCode),
      const SizedBox(height: 14),
      const Text(
        'Demo app. Your details stay on this phone.',
        textAlign: TextAlign.center,
        style: T.small,
      ),
    ],
  );

  Widget _codeForm() {
    final idle = _check == _Check.idle;
    return Column(
      key: const ValueKey('code'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _check == _Check.ok ? 'You’re In' : 'Enter Your Code',
          textAlign: TextAlign.center,
          style: T.title,
        ),
        const SizedBox(height: 8),
        Text(
          _check == _Check.checking
              ? 'Checking your code…'
              : 'Demo mode: no email is sent. Any 4 digits work.',
          textAlign: TextAlign.center,
          style: T.small,
        ),
        const SizedBox(height: 26),
        Stack(
          alignment: Alignment.center,
          children: [
            // One invisible field behind four drawn boxes.
            Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: TextField(
                key: const ValueKey('codeField'),
                controller: _code,
                focusNode: _codeFocus,
                enabled: idle,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                decoration: const InputDecoration(labelText: '4-digit code'),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                onChanged: (v) {
                  setState(() {});
                  _verify();
                },
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: idle
                  ? () {
                      // Reopens the keyboard if it was dismissed.
                      _codeFocus.unfocus();
                      _codeFocus.requestFocus();
                    }
                  : null,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [for (var i = 0; i < 4; i++) _box(i)],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Press(
          onTap: idle ? _back : null,
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Change email',
              textAlign: TextAlign.center,
              style: T.strong,
            ),
          ),
        ),
      ],
    );
  }

  Widget _box(int i) {
    final filled = i < _code.text.length, ok = _check == _Check.ok;
    final active = i == _code.text.length && _check == _Check.idle;
    // Digits appear as fast as you type. Only the result is animated.
    return AnimatedContainer(
      duration: ok ? Duration(milliseconds: 160 + i * 50) : Duration.zero,
      curve: M.out,
      width: 60,
      height: 70,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ok ? C.lime : (filled ? Colors.white : C.fill),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? C.ink : (ok ? C.lime : C.line),
          width: active ? 1.5 : 1,
        ),
        boxShadow: filled ? softShadow : null,
      ),
      child: Text(filled ? _code.text[i] : '', style: T.number),
    );
  }
}
