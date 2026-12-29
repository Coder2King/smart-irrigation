import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Exposes the raw Firebase Auth stream — rebuilds the entire app when auth state changes
final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

// Convenience provider — throws if called when user is not logged in
final currentUserProvider = Provider<User>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) throw Exception('No authenticated user');
  return user;
});

// Auth actions — login, signup, logout
class AuthNotifier extends Notifier<void> {
  @override
  void build() {}

  Future<void> signIn(String email, String password) async {
    await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    // Email verification is enforced by the router redirect — no need to sign out here.
    // Unverified users are redirected to /verify-email; verified users proceed normally.
  }

  Future<void> signUp(String email, String password, String displayName) async {
    final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user?.updateDisplayName(displayName);
    await cred.user?.sendEmailVerification();

    // Write profile node to RTDB on first signup
    final db  = FirebaseDatabase.instance.ref();
    final uid = cred.user!.uid;
    await db.child('users/$uid/profile').set({
      'displayName': displayName,
      'email':       email.trim(),
      'createdAt':   ServerValue.timestamp,
    });
  }

  Future<void> signOut() async {
    await FirebaseAuth.instance.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> resendVerification() async {
    await FirebaseAuth.instance.currentUser?.sendEmailVerification();
  }

  Future<void> reloadUser() async {
    await FirebaseAuth.instance.currentUser?.reload();
  }
}

final authNotifierProvider = NotifierProvider<AuthNotifier, void>(AuthNotifier.new);