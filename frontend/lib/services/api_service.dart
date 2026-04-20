import 'dart:convert';
import 'dart:developer';
import 'package:http/http.dart' as http;
import '../core/constants/api_endpoints.dart';

class ApiService {
  // Helper to build auth headers
  Map<String, String> _authHeaders(String idToken) => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $idToken',
  };

  Future<Map<String, dynamic>?> login({
    required String idToken,
    required String role,
    required String name,
    required String phone,
  }) async {
    try {
      log('ApiService: POST ${ApiEndpoints.login}');
      final response = await http.post(
        Uri.parse(ApiEndpoints.login),
        headers: _authHeaders(idToken),
        body: jsonEncode({'role': role, 'name': name, 'phone': phone}),
      );
      log('ApiService: login status=${response.statusCode} body=${response.body}');
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (e) {
      log('ApiService: login exception: $e');
      return null;
    }
  }

  Future<String?> createInviteCode(String userId, String firebaseUid, String idToken) async {
    try {
      log('ApiService: POST ${ApiEndpoints.createInvite}');
      final response = await http.post(
        Uri.parse(ApiEndpoints.createInvite),
        headers: _authHeaders(idToken),
        body: jsonEncode({'userId': userId, 'firebaseUid': firebaseUid}),
      );
      log('ApiService: createInviteCode status=${response.statusCode} body=${response.body}');
      if (response.statusCode == 201) return jsonDecode(response.body)['code'];
      return null;
    } catch (e) {
      log('ApiService: createInviteCode exception: $e');
      return null;
    }
  }

  Future<String?> submitInviteCode(String userId, String firebaseUid, String code, String idToken) async {
    try {
      log('ApiService: POST ${ApiEndpoints.submitInvite}');
      final response = await http.post(
        Uri.parse(ApiEndpoints.submitInvite),
        headers: _authHeaders(idToken),
        body: jsonEncode({
          'userId': userId,
          'firebaseUid': firebaseUid,
          'inviteCode': code,
        }),
      );
      log('ApiService: submitInviteCode status=${response.statusCode} body=${response.body}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        // Backend returns { elderId: "..." } or { elder: { _id: "..." } }
        final elderId = data['elderId']?.toString()
          ?? (data['elder'] is Map ? data['elder']['_id']?.toString() : null);
        log('ApiService: submitInviteCode → elderId=$elderId');
        return elderId;
      }
      log('ApiService: submitInviteCode failed → ${response.body}');
      return null;
    } catch (e) {
      log('ApiService: submitInviteCode exception: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getChatHistory(String userId, String idToken) async {
    try {
      final url = '${ApiEndpoints.chatHistory}?userId=$userId';
      log('ApiService: GET $url');
      final response = await http.get(
        Uri.parse(url),
        headers: _authHeaders(idToken),
      );
      log('ApiService: getChatHistory status=${response.statusCode}');
      if (response.statusCode == 200) {
        final List<dynamic> raw = jsonDecode(response.body);
        final list = raw.cast<Map<String, dynamic>>();
        // Backend returns newest-first (↓); reverse so oldest is first for display
        log('ApiService: getChatHistory → ${list.length} messages');
        return list.reversed.toList();
      }
      log('ApiService: getChatHistory FAILED → ${response.body}');
      return [];
    } catch (e) {
      log('ApiService: getChatHistory exception: $e');
      return [];
    }
  }

  /// Fetch daily emotion trends for an elder (last 7 days)
  Future<List<Map<String, dynamic>>> getEmotionTrends(String elderId, String idToken) async {
    try {
      final response = await http.get(
          Uri.parse('${ApiEndpoints.emotionDaily}/$elderId'),
          headers: _authHeaders(idToken),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['daily']);
      }
      return [];
    } catch (e) {
      log('ApiService: getEmotionTrends exception: $e');
      return [];
    }
  }

  /// Fetch stored weekly summaries for an elder
  Future<List<Map<String, dynamic>>> getWeeklySummaries(String elderId, String idToken) async {
    try {
      final response = await http.get(
          Uri.parse('${ApiEndpoints.emotionWeekly}/$elderId'),
          headers: _authHeaders(idToken),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['summaries']);
      }
      return [];
    } catch (e) {
      log('ApiService: getWeeklySummaries exception: $e');
      return [];
    }
  }

  /// Fetch family group chat history for a room
  Future<List<Map<String, dynamic>>> getFamilyChatHistory(
      String roomId, String idToken) async {
    try {
      final url = '${ApiEndpoints.familyChat}/$roomId?limit=80';
      log('ApiService: GET $url (token prefix: ${idToken.substring(0, idToken.length > 20 ? 20 : idToken.length)}...)');
      final response = await http.get(
        Uri.parse(url),
        headers: _authHeaders(idToken),
      );
      log('ApiService: getFamilyChatHistory status=${response.statusCode} body=${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}');
      if (response.statusCode == 200) {
        final List<dynamic> raw = jsonDecode(response.body);
        final list = raw.cast<Map<String, dynamic>>();
        log('ApiService: getFamilyChatHistory → ${list.length} messages');
        return list;
      }
      log('ApiService: getFamilyChatHistory FAILED → ${response.body}');
      return [];
    } catch (e) {
      log('ApiService: getFamilyChatHistory exception: $e');
      return [];
    }
  }

  /// Upload device FCM token so backend can send push notifications
  Future<bool> updateFcmToken(String userId, String fcmToken, String idToken) async {
    try {
      log('ApiService: POST ${ApiEndpoints.fcmToken}');
      final response = await http.post(
        Uri.parse(ApiEndpoints.fcmToken),
        headers: _authHeaders(idToken),
        body: jsonEncode({'userId': userId, 'fcmToken': fcmToken}),
      );
      log('ApiService: updateFcmToken status=${response.statusCode}');
      return response.statusCode == 200;
    } catch (e) {
      log('ApiService: updateFcmToken exception: $e');
      return false;
    }
  }
}
