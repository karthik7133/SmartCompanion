class MessageModel {
  final String senderId;
  final String text;
  final String? emotionDetected;
  final DateTime timestamp;

  MessageModel({
    required this.senderId,
    required this.text,
    this.emotionDetected,
    required this.timestamp,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      senderId: json['senderId']?.toString() ?? '',
      text: json['text'] ?? '',
      emotionDetected: json['emotionDetected'],
      timestamp: json['timestamp'] != null ? DateTime.parse(json['timestamp']) : DateTime.now(),
    );
  }
}
