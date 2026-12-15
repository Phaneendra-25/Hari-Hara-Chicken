import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_logo.dart';

import 'models.dart';
import 'services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _auth = AuthService();
  final phone = TextEditingController();
  final otp = TextEditingController();
  final phonePass = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final emailPass = TextEditingController();

  int tab = 0; // 0 = phone, 1 = email
  bool phoneWithPassword = false; // phone tab: password login instead of OTP
  bool createAccount = false; // email tab
  bool hide = true;
  bool busy = false;
  String? verId, error;
  int? resendToken;
  String _pendingPassword = '';

  @override
  void dispose() {
    for (final c in [phone, otp, phonePass, name, email, emailPass]) {
      c.dispose();
    }
    super.dispose();
  }

  String _msg(Object e) {
    if (e is String) return e;
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'Incorrect details. Please check and try again.';
        case 'email-already-in-use':
          return 'This email is already registered. Try signing in.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
        case 'invalid-email':
          return 'Enter a valid email address.';
        case 'invalid-verification-code':
          return 'Wrong OTP. Please try again.';
        case 'too-many-requests':
          return 'Too many attempts. Try again later.';
        case 'network-request-failed':
          return 'No internet connection.';
      }
      return e.message ?? 'Something went wrong.';
    }
    return 'Something went wrong. Please try again.';
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => error = _msg(e));
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _ensureDoc() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    try {
      await _auth.ensureUserDoc(u);
    } catch (_) {}
  }

  Future<void> _finishPhoneLogin() async {
    if (_pendingPassword.isNotEmpty && !_auth.hasPassword) {
      try {
        await _auth.setPhonePassword(_pendingPassword);
      } catch (_) {}
    }
    await _ensureDoc();
  }

  // ---------- actions ----------
  Future<void> sendOtp() => _run(() async {
        if (phone.text.trim().length != 10) {
          throw 'Enter a valid 10-digit mobile number';
        }
        _pendingPassword = phonePass.text;
        if (_pendingPassword.isNotEmpty && _pendingPassword.length < 6) {
          throw 'Password must be at least 6 characters';
        }
        await _auth.verifyPhone(
          phone: AuthService.normalizePhone(phone.text),
          resendToken: resendToken,
          onAutoSignedIn: _finishPhoneLogin,
          onError: (m) {
            if (mounted) setState(() => error = m);
          },
          onCodeSent: (id, t) {
            if (mounted) setState(() {
              verId = id;
              resendToken = t;
            });
          },
        );
      });

  Future<void> verify() => _run(() async {
        if (otp.text.trim().length != 6) throw 'Enter the 6-digit code';
        await _auth.confirmOtp(verId!, otp.text.trim());
        await _finishPhoneLogin();
      });

  Future<void> phoneLogin() => _run(() async {
        if (phone.text.trim().length != 10) {
          throw 'Enter a valid 10-digit mobile number';
        }
        await _auth.signInPhonePassword(
            AuthService.normalizePhone(phone.text), phonePass.text);
        await _ensureDoc();
      });

  Future<void> emailSubmit() => _run(() async {
        if (createAccount) {
          if (name.text.trim().isEmpty) throw 'Please enter your name';
          await _auth.registerEmail(name.text, email.text, emailPass.text);
        } else {
          await _auth.signInEmail(email.text, emailPass.text);
        }
        await _ensureDoc();
      });

  Future<void> google() => _run(() async {
        await _auth.signInGoogle();
        await _ensureDoc();
      });

  Future<void> forgot() => _run(() async {
        if (email.text.trim().isEmpty) {
          throw 'Type your email first, then tap Forgot password';
        }
        await _auth.resetPassword(email.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Reset link sent to your email')));
        }
      });

  // ---------- UI ----------
  bool get otpStage => verId != null && tab == 0;

  VoidCallback get _primary => tab == 0
      ? (otpStage ? verify : (phoneWithPassword ? phoneLogin : sendOtp))
      : emailSubmit;

  String get _label => tab == 0
      ? (otpStage
          ? 'Verify & Login'
          : (phoneWithPassword ? 'Sign in' : 'Send OTP'))
      : (createAccount ? 'Create account' : 'Sign in');

  Widget _field(TextEditingController c, String label, IconData icon,
      {TextInputType? type,
      bool pass = false,
      int? max,
      String? prefix,
      List<TextInputFormatter>? fmt}) {
    return TextField(
      controller: c,
      keyboardType: type,
      maxLength: max,
      inputFormatters: fmt,
      obscureText: pass && hide,
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        counterText: '',
        prefixIcon: Icon(icon),
        suffixIcon: pass
            ? IconButton(
                icon: Icon(hide ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => hide = !hide))
            : null,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _phoneUi() {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    if (otpStage) {
      return Column(key: const ValueKey('otp'), children: [
        _field(otp, 'Enter OTP sent to +91 ${phone.text}', Icons.sms_outlined,
            type: TextInputType.number, max: 6, fmt: digits),
        TextButton(
          onPressed: () => setState(() {
            verId = null;
            otp.clear();
            error = null;
          }),
          child: const Text('Change number'),
        ),
      ]);
    }
    return Column(key: ValueKey('phone$phoneWithPassword'), children: [
      _field(phone, 'Mobile number', Icons.phone,
          type: TextInputType.phone, max: 10, prefix: '+91  ', fmt: digits),
      const SizedBox(height: 4),
      _field(
          phonePass,
          phoneWithPassword ? 'Password' : 'Create a password (optional)',
          Icons.lock_outline,
          pass: true),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => setState(() {
            phoneWithPassword = !phoneWithPassword;
            phonePass.clear();
            error = null;
          }),
          child: Text(phoneWithPassword
              ? 'Use OTP instead'
              : 'Already set a password? Sign in with it'),
        ),
      ),
    ]);
  }

  Widget _emailUi() {
    return Column(key: ValueKey('email$createAccount'), children: [
      if (createAccount) ...[
        _field(name, 'Full name', Icons.person_outline),
        const SizedBox(height: 12),
      ],
      _field(email, 'Email', Icons.email_outlined,
          type: TextInputType.emailAddress),
      const SizedBox(height: 12),
      _field(emailPass, 'Password', Icons.lock_outline, pass: true),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          createAccount
              ? const SizedBox()
              : TextButton(onPressed: forgot, child: const Text('Forgot password?')),
          TextButton(
            onPressed: () => setState(() {
              createAccount = !createAccount;
              error = null;
            }),
            child: Text(createAccount ? 'I have an account' : 'Create account'),
          ),
        ],
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [brand, Color(0xFFE57373), Color(0xFFFFF8F3)],
            stops: [0, 0.32, 0.65],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(size: 80)
                      .animate()
                      .scale(duration: 600.ms, curve: Curves.elasticOut),
                  const SizedBox(height: 6),
                  const Text('Hari Hara Fresh Chicken',
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: Colors.white))
                      .animate()
                      .fadeIn(delay: 200.ms),
                  const Text('Fresh • Hygienic • Delivered',
                          style: TextStyle(color: Colors.white70))
                      .animate()
                      .fadeIn(delay: 350.ms),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black12,
                            blurRadius: 24,
                            offset: Offset(0, 10))
                      ],
                    ),
                    child: Column(
                      children: [
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(
                                value: 0,
                                icon: Icon(Icons.phone_android),
                                label: Text('Phone')),
                            ButtonSegment(
                                value: 1,
                                icon: Icon(Icons.email_outlined),
                                label: Text('Email')),
                          ],
                          selected: {tab},
                          onSelectionChanged: otpStage
                              ? null
                              : (s) => setState(() {
                                    tab = s.first;
                                    error = null;
                                  }),
                        ),
                        const SizedBox(height: 18),
                        AnimatedSwitcher(
                          duration: 250.ms,
                          child: tab == 0 ? _phoneUi() : _emailUi(),
                        ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(error!,
                                style: const TextStyle(color: Colors.red)),
                          ),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton(
                            style:
                                FilledButton.styleFrom(backgroundColor: brand),
                            onPressed: busy ? null : _primary,
                            child: busy
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : Text(_label),
                          ),
                        ),
                        if (!otpStage) ...[
                          const SizedBox(height: 14),
                          const Row(children: [
                            Expanded(child: Divider()),
                            Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Text('or')),
                            Expanded(child: Divider()),
                          ]),
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: busy ? null : google,
                              icon: const Icon(Icons.g_mobiledata, size: 32),
                              label: const Text('Continue with Google'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ).animate().fadeIn(delay: 400.ms).slideY(begin: 0.12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}