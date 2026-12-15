import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phone = TextEditingController();
  final otp = TextEditingController();
  String? verId, error;
  bool busy = false;

  Future<void> sendOtp() async {
    final n = phone.text.trim();
    if (n.length != 10) {
      setState(() => error = 'Enter a valid 10-digit mobile number');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: '+91$n',
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) async {
        await FirebaseAuth.instance.signInWithCredential(cred); // auto-read OTP
      },
      verificationFailed: (e) {
        if (mounted) setState(() {
          busy = false;
          error = e.message;
        });
      },
      codeSent: (id, _) {
        if (mounted) setState(() {
          verId = id;
          busy = false;
        });
      },
      codeAutoRetrievalTimeout: (id) => verId = id,
    );
  }

  Future<void> verify() async {
    if (otp.text.trim().length != 6) {
      setState(() => error = 'Enter the 6-digit code');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithCredential(
        PhoneAuthProvider.credential(verificationId: verId!, smsCode: otp.text.trim()),
      );
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() {
        busy = false;
        error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final otpStage = verId != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🍗', style: TextStyle(fontSize: 72)),
                const SizedBox(height: 8),
                const Text('Hari Hara Fresh Chicken',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: brand)),
                const Text('Fresh • Hygienic • Delivered', style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 36),
                if (!otpStage)
                  TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Mobile number',
                      prefixText: '+91  ',
                      border: OutlineInputBorder(),
                    ),
                  )
                else
                  TextField(
                    controller: otp,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Enter OTP sent to +91 ${phone.text}',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(error!, style: const TextStyle(color: Colors.red)),
                  ),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: brand),
                    onPressed: busy ? null : (otpStage ? verify : sendOtp),
                    child: busy
                        ? const SizedBox(
                            width: 22, height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(otpStage ? 'Verify & Login' : 'Send OTP'),
                  ),
                ),
                if (otpStage)
                  TextButton(
                    onPressed: () => setState(() {
                      verId = null;
                      otp.clear();
                      error = null;
                    }),
                    child: const Text('Change number'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
