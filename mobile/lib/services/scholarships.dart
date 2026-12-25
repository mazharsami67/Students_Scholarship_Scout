import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

const apiBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);

Future<Map<String, dynamic>> scholarshipRequest(
  String path, [
  Map<String, String> parameters = const {},
]) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) throw StateError('Sign in to continue.');
  final uri = Uri.parse('$apiBase/api/v1/$path')
      .replace(queryParameters: parameters);
  final response = await http
      .get(uri, headers: {'Authorization': 'Bearer $token'})
      .timeout(const Duration(seconds: 20));
  if (response.statusCode != 200) {
    throw StateError(
      'Scholarship service unavailable (${response.statusCode}).',
    );
  }
  return jsonDecode(response.body) as Map<String, dynamic>;
}
