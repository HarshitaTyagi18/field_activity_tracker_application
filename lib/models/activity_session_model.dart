class ActivitySession {
  final int id;
  final int assignmentId;
  final int? workerId;
  final String status; // 'in_progress', 'pending_approval', 'completed', 'rejected'
  final DateTime? startTime;
  final DateTime? endTime;
  final String? startImagePath;
  final double? startLatitude;
  final double? startLongitude;
  final double? startLocationAccuracy;
  final String? startRemark;
  final String? endImagePath;
  final double? endLatitude;
  final double? endLongitude;
  final double? endLocationAccuracy;
  final String? endRemark;

  ActivitySession({
    required this.id,
    required this.assignmentId,
    this.workerId,
    required this.status,
    this.startTime,
    this.endTime,
    this.startImagePath,
    this.startLatitude,
    this.startLongitude,
    this.startLocationAccuracy,
    this.startRemark,
    this.endImagePath,
    this.endLatitude,
    this.endLongitude,
    this.endLocationAccuracy,
    this.endRemark,
  });

  factory ActivitySession.fromJson(Map<String, dynamic> json) {
    return ActivitySession(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      assignmentId: json['assignment_id'] is int
          ? json['assignment_id']
          : (int.tryParse(json['assignment_id']?.toString() ?? '0') ?? 0),
      workerId: json['worker_id'] is int ? json['worker_id'] : int.tryParse(json['worker_id']?.toString() ?? ''),
      status: json['status']?.toString() ?? 'in_progress',
      startTime: json['start_time'] != null
          ? DateTime.tryParse(json['start_time'].toString())
          : (json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null),
      endTime: json['end_time'] != null ? DateTime.tryParse(json['end_time'].toString()) : null,
      startImagePath: json['start_image'] ?? json['start_image_path'],
      startLatitude: json['start_latitude'] != null ? double.tryParse(json['start_latitude'].toString()) : null,
      startLongitude: json['start_longitude'] != null ? double.tryParse(json['start_longitude'].toString()) : null,
      startLocationAccuracy: json['start_location_accuracy'] != null ? double.tryParse(json['start_location_accuracy'].toString()) : null,
      startRemark: json['start_remark'],
      endImagePath: json['end_image'] ?? json['end_image_path'],
      endLatitude: json['end_latitude'] != null ? double.tryParse(json['end_latitude'].toString()) : null,
      endLongitude: json['end_longitude'] != null ? double.tryParse(json['end_longitude'].toString()) : null,
      endLocationAccuracy: json['end_location_accuracy'] != null ? double.tryParse(json['end_location_accuracy'].toString()) : null,
      endRemark: json['end_remark'],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'assignment_id': assignmentId,
    'worker_id': workerId,
    'status': status,
    'start_time': startTime?.toIso8601String(),
    'end_time': endTime?.toIso8601String(),
    'start_image': startImagePath,
    'start_latitude': startLatitude,
    'start_longitude': startLongitude,
    'start_location_accuracy': startLocationAccuracy,
    'start_remark': startRemark,
    'end_image': endImagePath,
    'end_latitude': endLatitude,
    'end_longitude': endLongitude,
    'end_location_accuracy': endLocationAccuracy,
    'end_remark': endRemark,
  };
}
