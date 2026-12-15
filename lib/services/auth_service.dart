import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  // turns 9876543210 into +919876543210
  static String normalizePhone(String input) {
    final d = input.replaceAll(RegExp(r'\D'), '');
    return d.length == 10 ? '+91$d' : '+$d';
  }

  // phone + password is saved as a hidden email + password login
  static String _phoneEmail(String phone) =>
      '${phone.replaceAll('+', '')}@phone.harihara.app';

  bool get hasPassword =>
      _auth.currentUser?.providerData.any((p) => p.providerId == 'password') ??
      false;

  // ---------- email ----------
  Future<void> signInEmail(String email, String pass) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: pass);

  Future<void> registerEmail(String name, String email, String pass) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: pass);
    await cred.user?.updateDisplayName(name.trim());
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  // ---------- google ----------
  Future<void> signInGoogle() async {
    final account = await GoogleSignIn().signIn();
    if (account == null) return; // user closed the popup
    final g = await account.authentication;
    await _auth.signInWithCredential(GoogleAuthProvider.credential(
        accessToken: g.accessToken, idToken: g.idToken));
  }

  // ---------- phone ----------
  Future<void> verifyPhone({
    required String phone,
    required void Function(String id, int? token) onCodeSent,
    required void Function(String msg) onError,
    int? resendToken,
  }) {
    return _auth.verifyPhoneNumber(
      phoneNumber: phone,
      forceResendingToken: resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) => _auth.signInWithCredential(cred),
      verificationFailed: (e) => onError(e.message ?? 'Verification failed'),
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<void> confirmOtp(String verificationId, String code) =>
      _auth.signInWithCredential(PhoneAuthProvider.credential(
          verificationId: verificationId, smsCode: code));

  Future<void> signInPhonePassword(String phone, String pass) => _auth
      .signInWithEmailAndPassword(email: _phoneEmail(phone), password: pass);

  // after OTP login, lets the user set a password for next time
  Future<void> setPhonePassword(String pass) async {
    final u = _auth.currentUser!;
    await u.linkWithCredential(EmailAuthProvider.credential(
        email: _phoneEmail(u.phoneNumber!), password: pass));
  }

  // ---------- user record + admin role ----------
  Future<void> ensureUserDoc(User u) async {
    final ref = _db.collection('users').doc(u.uid);
    if (!(await ref.get()).exists) {
      await ref.set({
        'name': u.displayName ?? '',
        'email': u.email ?? '',
        'phone': u.phoneNumber ?? '',
        'role': 'customer',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Stream<String> roleStream(String uid) => _db
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((d) => (d.data()?['role'] as String?) ?? 'customer');

  Future<void> signOut() async {
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }
}