import 'dart:convert';

import 'package:http/http.dart' as http;

class GymApi {
  static const _baseUrl = String.fromEnvironment('API_BASE_URL');
Future<List<Map<String, dynamic>>> trainerSchedule(String token) =>
      _getTrainingList(token, 'schedule');
  Future<void> registerMember({
    required String fullName,
    required String phone,
    required String password,
  }) async {
    if (_baseUrl.isEmpty) {
      throw const GymApiException('Start Flutter with API_BASE_URL set.');
    }

    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'fullName': fullName,
            'phone': phone,
            'password': password,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 201) return;

    Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException('The registration API returned an unexpected response.');
    }

    final message = data is Map<String, dynamic> ? data['message'] : null;
    throw GymApiException(
      message is String ? message : 'Could not register your account.',
    );
  }
  Future<void> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/member/change-password'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'currentPassword': currentPassword,
            'newPassword': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 204) return;

    Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException('Could not change your password. Try again.');
    }

    final message = data is Map<String, dynamic> ? data['message'] : null;
    throw GymApiException(
      message is String
          ? message
          : 'Could not change your password. Try again.',
    );
  }
  Future<MemberSession> signIn({
    required String phone,
    required String password,
  }) async {
    if (_baseUrl.isEmpty) {
      throw const GymApiException('Start Flutter with API_BASE_URL set.');
    }

    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone, 'password': password}),
        )
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The login API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The login API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(message is String ? message : 'Could not sign in.');
    }

    final user = data['user'];
    if (user is! Map<String, dynamic> || user['role'] != 'member') {
      throw const GymApiException('Sign in with a gym member account.');
    }

   final token = data['token'];
    final fullName = user['fullName'];
    final memberPhone = user['phone'];

    if (token is! String ||
        token.isEmpty ||
        fullName is! String ||
        memberPhone is! String) {
      throw const GymApiException(
        'The API did not return a complete member session.',
      );
    }

    return MemberSession(token: token, fullName: fullName, phone: memberPhone);
  }
  Future<Map<String, dynamic>> membership(String token) async {
    final response = await http
        .get(
          Uri.parse('$_baseUrl/api/member/membership'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The membership API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The membership API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not load your membership.',
      );
    }

    final membership = data['membership'];
    if (membership is! Map<String, dynamic>) {
      throw const GymApiException(
        'Membership details are missing from the response.',
      );
    }

    return membership;
  }
  Future<Map<String, dynamic>> receipts(String token, {int page = 1}) async {
    final url = Uri.parse(
      '$_baseUrl/api/member/receipts',
    ).replace(queryParameters: {'page': '$page'});

    final response = await http
        .get(url, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The receipts API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The receipts API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not load your receipts.',
      );
    }

    return data;
  }
  Future<List<Map<String, dynamic>>> trainingPosts(String token) =>
      _getTrainingList(token, 'posts');

  Future<List<Map<String, dynamic>>> trainingEvents(String token) =>
      _getTrainingList(token, 'events');

  Future<List<Map<String, dynamic>>> _getTrainingList(
    String token,
    String resource,
  ) async {
    final response = await http
        .get(
          Uri.parse('$_baseUrl/api/training/$resource'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The training API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The training API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not load training $resource.',
      );
    }

    final items = data[resource];
    if (items is! List) {
      throw GymApiException('The training API did not return $resource.');
    }

    return items.cast<Map<String, dynamic>>();
  }
  Future<Map<String, dynamic>> inbox(String token, {int page = 1}) async {
    final url = Uri.parse(
      '$_baseUrl/api/messages/inbox',
    ).replace(queryParameters: {'page': '$page'});

    final response = await http
        .get(url, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 10));

    return _readInboxResponse(response);
  }

  Future<void> markMessageRead(String token, String messageId) async {
    final url = Uri.parse(
      '$_baseUrl/api/messages/${Uri.encodeComponent(messageId)}/read',
    );

    final response = await http
        .patch(url, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 10));

    _readInboxResponse(response);
  }

  Map<String, dynamic> _readInboxResponse(http.Response response) {
    final Object? data;

    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The inbox API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The inbox API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not complete the inbox request.',
      );
    }

    return data;
  }
  Future<Map<String, dynamic>> availablePlans(String token) async {
    final response = await http
        .get(
          Uri.parse('$_baseUrl/api/member/plans'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The packages API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The packages API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not load membership packages.',
      );
    }

    return data;
  }

Future<({List<Map<String, dynamic>> videos, String? nextPageToken})>
  workoutMusic(
    String token, {
    required String genre,
    String? pageToken,
    bool refresh = false,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/member/music').replace(
      queryParameters: {
        'genre': genre,
        if (pageToken != null) 'pageToken': pageToken,
        if (refresh) 'refresh': 'true',
      },
    );

    // Keep the rest of your existing method unchanged:
    // HTTP request, response validation and return statement.


  final response = await http
      .get(uri, headers: {'Authorization': 'Bearer $token'})
      .timeout(const Duration(seconds: 20));

  final Object? data;
  try {
    data = jsonDecode(utf8.decode(response.bodyBytes));
  } on FormatException {
    throw const GymApiException(
      'The music API returned an unexpected response.',
    );
  }

  if (response.statusCode != 200) {
    final message = data is Map<String, dynamic> ? data['message'] : null;
    throw GymApiException(
      message is String ? message : 'Could not load workout music.',
    );
  }

  if (data is! Map<String, dynamic> || data['videos'] is! List) {
    throw const GymApiException(
      'The music API returned an unexpected response.',
    );
  }

  return (
      videos: (data['videos'] as List).cast<Map<String, dynamic>>(),
      nextPageToken: data['nextPageToken'] as String?,
    );
}
  Future<Map<String, dynamic>> createCheckout({
    required String token,
    required String planId,
    required String requestId,
  }) async {
    final response = await http
        .post(
          Uri.parse('$_baseUrl/api/member/checkout'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'planId': planId, 'requestId': requestId}),
        )
        .timeout(const Duration(seconds: 10));

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const GymApiException(
        'The checkout API returned an unexpected response.',
      );
    }

    if (data is! Map<String, dynamic>) {
      throw const GymApiException(
        'The checkout API returned an unexpected response.',
      );
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      final message = data['message'];
      throw GymApiException(
        message is String ? message : 'Could not start checkout.',
      );
    }

    final checkout = data['checkout'];
    if (checkout is! Map<String, dynamic>) {
      throw const GymApiException('The checkout details are missing.');
    }

    return checkout;
  }
}
class MemberSession {
  const MemberSession({
    required this.token,
    required this.fullName,
    String? phone,
  }) : phone = phone ?? '';

  final String token;
  final String fullName;
  final String phone;
}
class GymApiException implements Exception {
  const GymApiException(this.message);

  final String message;

  @override
  String toString() => 'GymApiException: $message';
}
