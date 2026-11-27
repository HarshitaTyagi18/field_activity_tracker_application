class WorkerLocation {
  final int id;
  final int assignmentId;
  final int? workerId;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? speed;
  final double? heading;
  final DateTime? createdAt;

  WorkerLocation({
    required this.id,
    required this.assignmentId,
    this.workerId,
    required this.latitude,
    required this.longitude,
    this.accuracy,
    this.speed,
    this.heading,
    this.createdAt,
  });

  factory WorkerLocation.fromJson(Map<String, dynamic> json) {
    return WorkerLocation(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      assignmentId: json['assignment_id'] is int
          ? json['assignment_id']
          : (int.tryParse(json['assignment_id']?.toString() ?? '0') ?? 0),
      workerId: json['worker_id'] is int ? json['worker_id'] : int.tryParse(json['worker_id']?.toString() ?? ''),
      latitude: json['latitude'] is num ? (json['latitude'] as num).toDouble() : (double.tryParse(json['latitude']?.toString() ?? '0') ?? 0.0),
      longitude: json['longitude'] is num ? (json['longitude'] as num).toDouble() : (double.tryParse(json['longitude']?.toString() ?? '0') ?? 0.0),
      accuracy: json['accuracy'] != null ? double.tryParse(json['accuracy'].toString()) : null,
      speed: json['speed'] != null ? double.tryParse(json['speed'].toString()) : null,
      heading: json['heading'] != null ? double.tryParse(json['heading'].toString()) : null,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'assignment_id': assignmentId,
    'worker_id': workerId,
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'speed': speed,
    'heading': heading,
    'created_at': createdAt?.toIso8601String(),
  };
}
