import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// REGISTER
  Future<String?> registerUser({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      UserCredential cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await _firestore.collection('users').doc(cred.user!.uid).set({
        'name': name,
        'email': email,
        'role': role,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (role == 'doctor') {
        await ensureDoctorDirectoryEntry(cred.user!.uid, name);
      }

      return null; // success
    } on FirebaseAuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  /// LOGIN
  Future<Map<String, dynamic>?> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(cred.user!.uid)
          .get();

      if (!userDoc.exists) {
        throw "User data not found";
      }

      final data = userDoc.data() as Map<String, dynamic>;
      if (data['role'] == 'doctor') {
        await ensureDoctorDirectoryEntry(
          cred.user!.uid,
          data['name'] as String? ?? 'Doctor',
        );
      }

      return data;
    } on FirebaseAuthException catch (e) {
      throw e.message ?? "Login failed";
    }
  }

  Future<void> ensureDoctorDirectoryEntry(String uid, String name) async {
    final profile = _firestore.collection('doctor_profile').doc(uid);
    final existing = await profile.get();
    if (existing.exists) return;

    await profile.set({
      'uid': uid,
      'name': name,
      'phone': '',
      'degree': '',
      'experience': '',
      'speciality': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
