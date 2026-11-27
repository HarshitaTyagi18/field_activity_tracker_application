class ActivityReport {
  final int id;
  final int assignmentId;
  final int? workerId;
  final String reportType; // 'technical_issue', 'location_issue', 'material_issue', 'permission_issue', 'safety_issue', 'other'
  final String title;
  final String description;
  final String? imagePath;
  final double? latitude;
  final double? longitude;
  final double? locationAccuracy;
  final String status; // 'open', 'in_review', 'resolved', 'rejected'
  final DateTime? createdAt;

  ActivityReport({
    required this.id,
    required this.assignmentId,
    this.workerId,
    required this.reportType,
    required this.title,
    required this.description,
    this.imagePath,
    this.latitude,
    this.longitude,
    this.locationAccuracy,
    required this.status,
    this.createdAt,
  });

  factory ActivityReport.fromJson(Map<String, dynamic> json) {
    return ActivityReport(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      assignmentId: json['assignment_id'] is int
          ? json['assignment_id']
          : (int.tryParse(json['assignment_id']?.toString() ?? '0') ?? 0),
      workerId: json['worker_id'] is int ? json['worker_id'] : int.tryParse(json['worker_id']?.toString() ?? ''),
      reportType: json['report_type']?.toString() ?? 'other',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      imagePath: json['image_path'] ?? json['image'],
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      locationAccuracy: json['location_accuracy'] != null ? double.tryParse(json['location_accuracy'].toString()) : null,
      status: json['status']?.toString() ?? 'open',
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'assignment_id': assignmentId,
    'worker_id': workerId,
    'report_type': reportType,
    'title': title,
    'description': description,
    'image_path': imagePath,
    'latitude': latitude,
    'longitude': longitude,
    'location_accuracy': locationAccuracy,
    'status': status,
    'created_at': createdAt?.toIso8601String(),
  };

  static String formatReportType(String type) {
    switch (type) {
      case 'technical_issue':
        return 'Technical Issue';
      case 'location_issue':
        return 'Location Issue';
      case 'material_issue':
        return 'Material Shortage / Issue';
      case 'permission_issue':
        return 'Permission / Access Issue';
      case 'safety_issue':
        return 'Safety Hazard';
      case 'other':
      default:
        return 'Other Issue';
    }
  }
}
