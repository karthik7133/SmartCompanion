class ApiEndpoints {
  // Use 10.0.2.2 for Android Emulator to connect to localhost on host machine
  static const String baseUrl = "http://192.168.0.107:3000";
  static const String socketUrl = "http://192.168.0.107:3000";
  
  static const String login = "$baseUrl/api/auth/login";
  static const String sendChat = "$baseUrl/api/chat/send";
  static const String sendChatTest = "$baseUrl/api/chat/send_test";
  static const String chatHistory = "$baseUrl/api/chat/history";
  static const String profile = "$baseUrl/api/family/profile";
  static const String createInvite = "$baseUrl/api/family/invite/create";
  static const String submitInvite = "$baseUrl/api/family/invite/submit";
  static const String emotionDaily = "$baseUrl/api/emotions/daily";
  static const String emotionWeekly = "$baseUrl/api/emotions/weekly";
  static const String familyChat = "$baseUrl/api/family/chat";
  static const String fcmToken = "$baseUrl/api/family/fcm-token";
}
