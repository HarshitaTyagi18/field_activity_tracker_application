class ActivitySubmission {
  final int id;
  final int assignmentId;
  final String? assignmentTitle;
  final int? workerId;
  final String? imagePath;
  final double? latitude;
  final double? longitude;
  final double? locationAccuracy;
  final String? remark;
  final String approvalStatus; // 'pending', 'approved', 'rejected'
  final DateTime? createdAt;

  ActivitySubmission({
    required this.id,
    required this.assignmentId,
    this.assignmentTitle,
    this.workerId,
    this.imagePath,
    this.latitude,
    this.longitude,
    this.locationAccuracy,
    this.remark,
    required this.approvalStatus,
    this.createdAt,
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

  factory ActivitySubmission.fromJson(Map<String, dynamic> json) {
    String? title;
    if (json['assignment'] is Map) {
      title = json['assignment']['title']?.toString() ?? json['assignment']['name']?.toString();
    } else if (json['project_assignment'] is Map) {
      title = json['project_assignment']['title']?.toString() ?? json['project_assignment']['name']?.toString();
    }
    title ??= json['assignment_title']?.toString() ?? json['title']?.toString();

    int? parsedWorkerId;
    if (json['worker_id'] != null) {
      parsedWorkerId = json['worker_id'] is int ? json['worker_id'] : int.tryParse(json['worker_id'].toString());
    }
    parsedWorkerId ??= json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id']?.toString() ?? '');
    if (parsedWorkerId == null && json['worker'] is Map) {
      parsedWorkerId = json['worker']['id'] is int ? json['worker']['id'] : int.tryParse(json['worker']['id']?.toString() ?? '');
    }
    if (parsedWorkerId == null && json['user'] is Map) {
      parsedWorkerId = json['user']['id'] is int ? json['user']['id'] : int.tryParse(json['user']['id']?.toString() ?? '');
    }
    if (parsedWorkerId == null && json['assignment'] is Map) {
      parsedWorkerId = json['assignment']['worker_id'] is int
          ? json['assignment']['worker_id']
          : int.tryParse(json['assignment']['worker_id']?.toString() ?? '');
    }
    if (parsedWorkerId == null && json['project_assignment'] is Map) {
      parsedWorkerId = json['project_assignment']['worker_id'] is int
          ? json['project_assignment']['worker_id']
          : int.tryParse(json['project_assignment']['worker_id']?.toString() ?? '');
    }

    return ActivitySubmission(
      id: json['id'] is int ? json['id'] : (int.tryParse(json['id']?.toString() ?? '0') ?? 0),
      assignmentId: json['assignment_id'] is int
          ? json['assignment_id']
          : (int.tryParse(json['assignment_id']?.toString() ?? '0') ?? 0),
      assignmentTitle: title,
      workerId: parsedWorkerId,
      imagePath: json['image_path'] ?? json['image'] ?? json['photo'] ?? json['file_path'],
      latitude: json['latitude'] != null ? double.tryParse(json['latitude'].toString()) : null,
      longitude: json['longitude'] != null ? double.tryParse(json['longitude'].toString()) : null,
      locationAccuracy: json['location_accuracy'] != null ? double.tryParse(json['location_accuracy'].toString()) : null,
      remark: json['remark']?.toString(),
      approvalStatus: json['approval_status']?.toString().toLowerCase().trim() ??
          json['status']?.toString().toLowerCase().trim() ??
          'pending',
      createdAt: _parseDate(json['created_at'] ?? json['submitted_at'] ?? json['timestamp']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'assignment_id': assignmentId,
    'assignment_title': assignmentTitle,
    'worker_id': workerId,
    'image_path': imagePath,
    'latitude': latitude,
    'longitude': longitude,
    'location_accuracy': locationAccuracy,
    'remark': remark,
    'approval_status': approvalStatus,
    'created_at': createdAt?.toIso8601String(),
  };

  bool get isApproved => approvalStatus == 'approved';
  bool get isRejected => approvalStatus == 'rejected';
  bool get isPending => approvalStatus == 'pending' || approvalStatus == 'pending_approval';

  String get formattedTime {
    if (createdAt == null) return 'Recently';
    final local = createdAt!.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '${hour.toString().padLeft(2, '0')}:$minute $period';
  }

  /// Computes full backend image URL from relative path
  String? fullImageUrl(String baseUrl) {
    if (imagePath == null || imagePath!.trim().isEmpty) return null;
    final path = imagePath!.trim();
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    var base = baseUrl.trim();
    if (base.endsWith('/api')) {
      base = base.substring(0, base.length - 4);
    } else if (base.endsWith('/api/')) {
      base = base.substring(0, base.length - 5);
    }
    if (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }

    if (path.startsWith('storage/')) {
      return '$base/$path';
    } else if (path.startsWith('/')) {
      return '$base$path';
    } else {
      return '$base/storage/$path';
    }
  }

  String get displayStatus {
    switch (approvalStatus) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      case 'pending':
      case 'pending_approval':
      default:
        return 'Pending Review';
    }
  }
}
