import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final authProvider = StreamProvider<User?>(
  (ref) => FirebaseAuth.instance.authStateChanges(),
);
final profileProvider = StreamProvider.autoDispose
    .family<Map<String, dynamic>?, String>(
      (ref, uid) => FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .map((doc) => doc.data()),
    );

String messageFor(String code) => switch (code) {
  'invalid-credential' ||
  'wrong-password' ||
  'user-not-found' => 'Check your email and password and try again.',
  'email-already-in-use' =>
    'This email already has an account. Sign in to continue.',
  'weak-password' => 'Choose a stronger password.',
  'invalid-email' => 'Enter a valid email address.',
  'too-many-requests' => 'Please wait a moment before trying again.',
  'network-request-failed' ||
  'unavailable' => 'Check your connection and try again.',
  'operation-not-allowed' =>
    'Email sign-in needs to be enabled for this project.',
  'permission-denied' => 'Your account could not access this profile.',
  _ => 'The request could not be completed ($code).',
};
