import 'dart:convert';

class AppNotification {
  final String id;
  final String title;
  final String message;
  final String type; // 'approved', 'rejected', 'assignment', 'info'
  final DateTime timestamp;
  bool isRead;
  final int? assignmentId;
  final int? submissionId;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    this.type = 'info',
    required this.timestamp,
    this.isRead = false,
    this.assignmentId,
    this.submissionId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? '',
      type: json['type']?.toString() ?? 'info',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString())?.toLocal() ?? DateTime.now()
          : DateTime.now(),
      isRead: json['is_read'] == true || json['is_read'] == 1 || json['is_read'] == 'true',
      assignmentId: json['assignment_id'] is int ? json['assignment_id'] : int.tryParse(json['assignment_id']?.toString() ?? ''),
      submissionId: json['submission_id'] is int ? json['submission_id'] : int.tryParse(json['submission_id']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'type': type,
    'timestamp': timestamp.toIso8601String(),
    'is_read': isRead,
    'assignment_id': assignmentId,
    'submission_id': submissionId,
  };

  static String encodeList(List<AppNotification> list) =>
      jsonEncode(list.map((n) => n.toJson()).toList());

  static List<AppNotification> decodeList(String str) {
    if (str.isEmpty) return [];
    try {
      final decoded = jsonDecode(str);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((item) => AppNotification.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {}
    return [];
  }
}
