import 'activity_session_model.dart';
import 'activity_submission_model.dart';

class ProjectAssignment {
  final int id;
  final int? projectId;
  final String? projectName;
  final String title;
  final String? description;
  final String activityType; // 'single_submission', 'start_end', 'continuous_tracking'
  final String status; // 'pending', 'in_progress', 'pending_approval', 'completed', 'cancelled'
  final int? targetQuantity;
  final int? completedQuantity;
  final String? locationName;
  final double? targetLatitude;
  final double? targetLongitude;
  final double? radiusMeters;
  final DateTime? assignedAt;
  final DateTime? dueDate;
  final ActivitySession? activeSession;
  final List<ActivitySubmission> submissions;
  final Map<String, dynamic> rawJson;

  ProjectAssignment({
    required this.id,
    this.projectId,
    this.projectName,
    required this.title,
    this.description,
    required this.activityType,
    required this.status,
    this.targetQuantity,
    this.completedQuantity,
    this.locationName,
    this.targetLatitude,
    this.targetLongitude,
    this.radiusMeters,
    this.assignedAt,
    this.dueDate,
    this.activeSession,
    this.submissions = const [],
    required this.rawJson,
  });

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    String str = value.toString().trim();
    if (str.isEmpty) return null;
    if (!str.endsWith('Z') && !str.contains('+')) {
      str = '${str.replaceAll(' ', 'T')}Z';
    } else if (str.contains(' ') && !str.contains('T')) {
      str = str.replaceAll(' ', 'T');
    }
    return DateTime.tryParse(str)?.toLocal();
  }

  factory ProjectAssignment.fromJson(Map<String, dynamic> json) {
    int parsedId = 0;
    if (json['id'] != null) {
      parsedId = json['id'] is int ? json['id'] : (int.tryParse(json['id'].toString()) ?? 0);
    } else if (json['assignment_id'] != null) {
      parsedId = json['assignment_id'] is int ? json['assignment_id'] : (int.tryParse(json['assignment_id'].toString()) ?? 0);
    }
    
    // Activity type could be in 'activity_type', 'type', 'mode', or inside project_activity / activity
    String rawType = json['activity_type']?.toString() ?? json['type']?.toString() ?? json['mode']?.toString() ?? '';
    if (rawType.isEmpty && json['project_activity'] != null && json['project_activity'] is Map) {
      final pa = json['project_activity'] as Map;
      rawType = pa['activity_type']?.toString() ?? pa['type']?.toString() ?? pa['mode']?.toString() ?? '';
    }
    if (rawType.isEmpty && json['activity'] != null && json['activity'] is Map) {
      final act = json['activity'] as Map;
      rawType = act['activity_type']?.toString() ?? act['type']?.toString() ?? act['mode']?.toString() ?? '';
    }
    if (rawType.isEmpty) {
      rawType = 'single_submission';
    }

    String title = json['title']?.toString() ??
        json['activity_name']?.toString() ??
        json['name']?.toString() ??
        (json['project_activity'] is Map ? (json['project_activity']['name']?.toString() ?? json['project_activity']['title']?.toString()) : null) ??
        (json['activity'] is Map ? (json['activity']['name']?.toString() ?? json['activity']['title']?.toString()) : null) ??
        'Assignment #$parsedId';

    String? desc = json['description']?.toString() ??
        (json['project_activity'] is Map ? json['project_activity']['description']?.toString() : null) ??
        (json['activity'] is Map ? json['activity']['description']?.toString() : null);

    String? projName;
    if (json['project'] is Map) {
      projName = json['project']['name']?.toString() ?? json['project']['title']?.toString();
    } else if (json['project_name'] != null) {
      projName = json['project_name']?.toString();
    }

    String rawStatus = json['status']?.toString().toLowerCase().trim() ?? 'pending';

    ActivitySession? session;
    if (json['active_session'] != null && json['active_session'] is Map) {
      session = ActivitySession.fromJson(Map<String, dynamic>.from(json['active_session'] as Map));
    } else if (json['latest_session'] != null && json['latest_session'] is Map) {
      session = ActivitySession.fromJson(Map<String, dynamic>.from(json['latest_session'] as Map));
    } else if (json['session'] != null && json['session'] is Map) {
      session = ActivitySession.fromJson(Map<String, dynamic>.from(json['session'] as Map));
    }

    List<ActivitySubmission> subs = [];
    dynamic rawSubs = json['submissions'] ?? json['activity_submissions'] ?? json['proofs'] ?? json['photos'];
    if (rawSubs is List) {
      subs = rawSubs
          .whereType<Map>()
          .map((item) => ActivitySubmission.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }

    return ProjectAssignment(
      id: parsedId,
      projectId: json['project_id'] is int ? json['project_id'] : int.tryParse(json['project_id']?.toString() ?? ''),
      projectName: projName,
      title: title,
      description: desc,
      activityType: rawType,
      status: rawStatus,
      targetQuantity: json['target_quantity'] is int ? json['target_quantity'] : int.tryParse(json['target_quantity']?.toString() ?? ''),
      completedQuantity: json['completed_quantity'] is int ? json['completed_quantity'] : int.tryParse(json['completed_quantity']?.toString() ?? ''),
      locationName: json['location_name']?.toString() ?? json['address']?.toString() ?? json['location']?.toString(),
      targetLatitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      targetLongitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      radiusMeters: json['radius'] != null ? double.tryParse(json['radius'].toString()) : null,
      assignedAt: _parseDate(json['created_at']),
      dueDate: _parseDate(json['due_date']),
      activeSession: session,
      submissions: subs,
      rawJson: json,
    );
  }

  String get displayActivityType {
    switch (activityType) {
      case 'single_submission':
        return 'Single Submission';
      case 'start_end':
        return 'Start / End Session';
      case 'continuous_tracking':
        return 'Continuous Tracking';
      default:
        return activityType.replaceAll('_', ' ').toUpperCase();
    }
  }

  String get displayStatus {
    switch (status) {
      case 'in_progress':
      case 'active':
        return 'In Progress';
      case 'pending_approval':
      case 'in_review':
      case 'submitted':
        return 'Pending Review';
      case 'completed':
      case 'approved':
        return 'Completed';
      case 'pending':
      case 'assigned':
      case 'open':
      case 'new':
        return 'Pending / New';
      case 'rejected':
        return 'Rejected';
      default:
        return status.replaceAll('_', ' ').toUpperCase();
    }
  }
}
