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
  Map<String, dynamic>? body,
]) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) throw StateError('Sign in to continue.');
  final uri = Uri.parse('$apiBase/api/v1/$path')
      .replace(queryParameters: parameters);
  final headers = {'Authorization': 'Bearer $token'};
  final response =
      await (body == null
              ? http.get(uri, headers: headers)
              : http.post(
                  uri,
                  headers: {...headers, 'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                ))
          .timeout(Duration(seconds: body == null ? 20 : 90));
  if (response.statusCode != 200) {
    if (body != null) {
      final error = jsonDecode(response.body);
      if (error is Map && error['detail'] is String) {
        throw StateError(error['detail'] as String);
      }
    }
    throw StateError(
      'Scholarship service unavailable (${response.statusCode}).',
    );
  }
  return jsonDecode(response.body) as Map<String, dynamic>;
}
