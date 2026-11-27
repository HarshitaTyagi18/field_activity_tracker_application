import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/worker_model.dart';
import '../models/assignment_model.dart';
import '../models/activity_session_model.dart';
import '../models/activity_submission_model.dart';
import '../models/activity_report_model.dart';
import '../models/worker_location_model.dart';
import 'storage_service.dart';
import 'notification_service.dart';

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final Map<String, dynamic>? errors;

  ApiException(this.message, this.statusCode, {this.errors});

  @override
  String toString() {
    if (errors != null && errors!.isNotEmpty) {
      final buffer = StringBuffer(message);
      buffer.writeln();
      errors!.forEach((key, val) {
        if (val is List) {
          buffer.writeln('• ${val.join(", ")}');
        } else {
          buffer.writeln('• $val');
        }
      });
      return buffer.toString().trim();
    }
    return message;
  }
}

class ApiService {
  static Future<String> _getBaseUrl() async {
    return await StorageService.getBaseUrl();
  }

  static Future<Map<String, String>> _getHeaders({bool isJson = true}) async {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (isJson) {
      headers['Content-Type'] = 'application/json';
    }
    final token = await StorageService.getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Map<String, dynamic> _decode(String responseBody, int statusCode) {
    if (responseBody.isEmpty) return {};
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map<String, dynamic>) return decoded;
      return {'data': decoded};
    } catch (_) {
      return {'message': responseBody};
    }
  }

  static void _handleError(Map<String, dynamic> body, int statusCode) {
    String message = body['message'] ?? 'An error occurred (Status $statusCode)';
    Map<String, dynamic>? errors;

    if (body['errors'] is Map<String, dynamic>) {
      errors = body['errors'] as Map<String, dynamic>;
    }

    if (statusCode == 401) {
      message = body['message'] ?? 'Unauthorized or session expired. Please log in again.';
    } else if (statusCode == 403) {
      message = body['message'] ?? 'Access denied. You do not have permission.';
    } else if (statusCode == 404) {
      message = body['message'] ?? 'Resource not found.';
    } else if (statusCode == 422) {
      message = body['message'] ?? 'Validation failed. Please check the entered fields.';
    } else if (statusCode >= 500) {
      message = body['message'] ?? 'Internal server error. Please try again later.';
    }

    throw ApiException(message, statusCode, errors: errors);
  }

  // 1. Worker Registration (POST /api/worker/register)
  static Future<Map<String, dynamic>> registerWorker({
    required String name,
    required String mobile,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String companyCode,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/worker/register');

    final response = await http.post(
      uri,
      headers: await _getHeaders(isJson: true),
      body: jsonEncode({
        'name': name,
        'mobile': mobile,
        'email': email,
        'password': password,
        'password_confirmation': passwordConfirmation,
        'company_code': companyCode.toUpperCase(),
      }),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return body;
    }
    _handleError(body, response.statusCode);
    return body;
  }

  // 2. Worker Login (POST /api/login)
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/login');

    final response = await http.post(
      uri,
      headers: await _getHeaders(isJson: true),
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200 || response.statusCode == 201) {
      String? token;
      if (body['data'] is Map) {
        token = body['data']['token']?.toString() ?? body['data']['access_token']?.toString();
      }
      token ??= body['token']?.toString() ?? body['access_token']?.toString();

      if (token != null && token.isNotEmpty) {
        await StorageService.saveToken(token);
      }

      dynamic userData;
      if (body['data'] is Map) {
        userData = body['data']['user'] ?? body['data']['worker'] ?? body['data'];
      }
      userData ??= body['user'] ?? body['worker'];

      if (userData != null && userData is Map) {
        final worker = WorkerUser.fromJson(Map<String, dynamic>.from(userData));
        await StorageService.saveUser(worker);
      }
      return body;
    }
    _handleError(body, response.statusCode);
    return body;
  }

  // 3. Current Profile (GET /api/me)
  static Future<WorkerUser> getMe() async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/me');

    final response = await http.get(
      uri,
      headers: await _getHeaders(isJson: true),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200) {
      final userData = body['data'] != null ? body['data']['user'] ?? body['data'] : body['user'];
      if (userData is Map) {
        final worker = WorkerUser.fromJson(Map<String, dynamic>.from(userData));
        await StorageService.saveUser(worker);
        return worker;
      }
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to parse user profile', response.statusCode);
  }

  // 4. Logout (POST /api/logout)
  static Future<void> logout() async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/logout');
      await http.post(
        uri,
        headers: await _getHeaders(isJson: true),
      );
    } catch (_) {
      // Ignore network errors on logout
    } finally {
      await StorageService.clearAll();
    }
  }

  // 5. Logout All (POST /api/logout-all)
  static Future<void> logoutAll() async {
    try {
      final base = await _getBaseUrl();
      final uri = Uri.parse('$base/logout-all');
      await http.post(
        uri,
        headers: await _getHeaders(isJson: true),
      );
    } catch (_) {
      // Ignore network errors
    } finally {
      await StorageService.clearAll();
    }
  }

  // 6. Assigned Tasks (GET /api/project-assignments)
  static Future<List<ProjectAssignment>> getProjectAssignments() async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/project-assignments');

    final response = await http.get(
      uri,
      headers: await _getHeaders(isJson: true),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200) {
      final dynamic rawData = body['data'] ?? body['assignments'] ?? body['project_assignments'] ?? body;
      List list = [];
      if (rawData is List) {
        list = rawData;
      } else if (rawData is Map) {
        if (rawData['data'] is List) {
          list = rawData['data'];
        } else if (rawData['assignments'] is List) {
          list = rawData['assignments'];
        } else if (rawData['project_assignments'] is List) {
          list = rawData['project_assignments'];
        } else if (rawData['items'] is List) {
          list = rawData['items'];
        } else if (rawData['records'] is List) {
          list = rawData['records'];
        }
      }

      final assignments = list
          .whereType<Map>()
          .map((item) => ProjectAssignment.fromJson(Map<String, dynamic>.from(item)))
          .toList();

      // Collect any submissions from assignments and check for approval status updates
      final allSubs = <ActivitySubmission>[];
      for (final a in assignments) {
        allSubs.addAll(a.submissions);
      }
      if (allSubs.isNotEmpty) {
        await StorageService.saveSubmissionsList(allSubs);
      }
      await NotificationService.instance.checkApprovalStatusUpdates(
        assignments: assignments,
        submissions: allSubs,
      );

      return assignments;
    }
    _handleError(body, response.statusCode);
    return [];
  }

  // 7. Task Detail (GET /api/project-assignments/{id})
  static Future<ProjectAssignment> getProjectAssignmentDetail(int assignmentId) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/project-assignments/$assignmentId');

    final response = await http.get(
      uri,
      headers: await _getHeaders(isJson: true),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200) {
      final dynamic itemData = body['data'] != null ? body['data']['assignment'] ?? body['data'] : body['assignment'] ?? body;
      if (itemData is Map<String, dynamic>) {
        final assignment = ProjectAssignment.fromJson(itemData);
        if (assignment.submissions.isNotEmpty) {
          await StorageService.saveSubmissionsList(assignment.submissions);
          await NotificationService.instance.checkApprovalStatusUpdates(
            assignments: [assignment],
            submissions: assignment.submissions,
          );
        }
        return assignment;
      }
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to load assignment details', response.statusCode);
  }

  // 8. Single Submission Activity (POST /api/activity-submissions)
  static Future<ActivitySubmission> submitSingleActivity({
    required int assignmentId,
    required File imageFile,
    required double latitude,
    required double longitude,
    double? locationAccuracy,
    String? remark,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/activity-submissions');

    final request = http.MultipartRequest('POST', uri);
    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['assignment_id'] = assignmentId.toString();
    request.fields['latitude'] = latitude.toString();
    request.fields['longitude'] = longitude.toString();
    if (locationAccuracy != null) {
      request.fields['location_accuracy'] = locationAccuracy.toStringAsFixed(2);
    }
    if (remark != null && remark.isNotEmpty) {
      request.fields['remark'] = remark;
    }

    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response.body, response.statusCode);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final currentUser = await StorageService.getUser();
      final subData = body['data'] != null ? body['data']['submission'] ?? body['data'] : body['submission'] ?? body;
      ActivitySubmission submission;
      if (subData is Map<String, dynamic>) {
        submission = ActivitySubmission.fromJson(subData);
        if (submission.workerId == null && currentUser != null) {
          submission = ActivitySubmission(
            id: submission.id,
            assignmentId: submission.assignmentId,
            assignmentTitle: submission.assignmentTitle,
            workerId: currentUser.id,
            imagePath: submission.imagePath,
            latitude: submission.latitude,
            longitude: submission.longitude,
            locationAccuracy: submission.locationAccuracy,
            remark: submission.remark,
            approvalStatus: submission.approvalStatus,
            createdAt: submission.createdAt,
          );
        }
      } else {
        submission = ActivitySubmission(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          assignmentId: assignmentId,
          workerId: currentUser?.id,
          latitude: latitude,
          longitude: longitude,
          locationAccuracy: locationAccuracy,
          remark: remark,
          approvalStatus: 'pending',
          createdAt: DateTime.now(),
        );
      }
      await StorageService.saveSubmission(submission);
      return submission;
    }
    _handleError(body, response.statusCode);
    throw ApiException('Submission failed', response.statusCode);
  }

  // 9. Start Activity Session (POST /api/activity-sessions/start)
  static Future<ActivitySession> startActivitySession({
    required int assignmentId,
    required File startImage,
    required double startLatitude,
    required double startLongitude,
    double? startLocationAccuracy,
    String? startRemark,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/activity-sessions/start');

    final request = http.MultipartRequest('POST', uri);
    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['assignment_id'] = assignmentId.toString();
    request.fields['start_latitude'] = startLatitude.toString();
    request.fields['start_longitude'] = startLongitude.toString();
    if (startLocationAccuracy != null) {
      request.fields['start_location_accuracy'] = startLocationAccuracy.toStringAsFixed(2);
    }
    if (startRemark != null && startRemark.isNotEmpty) {
      request.fields['start_remark'] = startRemark;
    }

    request.files.add(
      await http.MultipartFile.fromPath('start_image', startImage.path),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response.body, response.statusCode);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final sessionData = body['data'] != null ? body['data']['session'] ?? body['data'] : body['session'] ?? body;
      if (sessionData is Map<String, dynamic>) {
        return ActivitySession.fromJson(sessionData);
      }
      return ActivitySession(
        id: 0,
        assignmentId: assignmentId,
        status: 'in_progress',
      );
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to start session', response.statusCode);
  }

  // 10. Complete Activity Session (POST /api/activity-sessions/{sessionId}/complete)
  static Future<ActivitySession> completeActivitySession({
    required int sessionId,
    required File endImage,
    required double endLatitude,
    required double endLongitude,
    double? endLocationAccuracy,
    String? endRemark,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/activity-sessions/$sessionId/complete');

    final request = http.MultipartRequest('POST', uri);
    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['end_latitude'] = endLatitude.toString();
    request.fields['end_longitude'] = endLongitude.toString();
    if (endLocationAccuracy != null) {
      request.fields['end_location_accuracy'] = endLocationAccuracy.toStringAsFixed(2);
    }
    if (endRemark != null && endRemark.isNotEmpty) {
      request.fields['end_remark'] = endRemark;
    }

    request.files.add(
      await http.MultipartFile.fromPath('end_image', endImage.path),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response.body, response.statusCode);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final sessionData = body['data'] != null ? body['data']['session'] ?? body['data'] : body['session'] ?? body;
      if (sessionData is Map<String, dynamic>) {
        return ActivitySession.fromJson(sessionData);
      }
      return ActivitySession(
        id: sessionId,
        assignmentId: 0,
        status: 'pending_approval',
      );
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to complete session', response.statusCode);
  }

  // 11. Send Worker Location GPS (POST /api/worker-locations)
  static Future<WorkerLocation> sendWorkerLocation({
    required int assignmentId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
    double? heading,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/worker-locations');

    final response = await http.post(
      uri,
      headers: await _getHeaders(isJson: true),
      body: jsonEncode({
        'assignment_id': assignmentId,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'speed': speed,
        'heading': heading,
      }),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200 || response.statusCode == 201) {
      final locData = body['data'] != null ? body['data']['location'] ?? body['data'] : body['location'] ?? body;
      if (locData is Map<String, dynamic>) {
        return WorkerLocation.fromJson(locData);
      }
      return WorkerLocation(
        id: 0,
        assignmentId: assignmentId,
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        speed: speed,
        heading: heading,
      );
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to submit GPS location', response.statusCode);
  }

  // 12. Send Activity Progress Update (POST /api/activity-updates)
  static Future<Map<String, dynamic>> sendActivityUpdate({
    int? sessionId,
    int? assignmentId,
    required File imageFile,
    required double latitude,
    required double longitude,
    double? locationAccuracy,
    String? remark,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/activity-updates');

    final request = http.MultipartRequest('POST', uri);
    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    if (sessionId != null) {
      request.fields['session_id'] = sessionId.toString();
    }
    if (assignmentId != null) {
      request.fields['assignment_id'] = assignmentId.toString();
    }
    request.fields['latitude'] = latitude.toString();
    request.fields['longitude'] = longitude.toString();
    if (locationAccuracy != null) {
      request.fields['location_accuracy'] = locationAccuracy.toStringAsFixed(2);
    }
    if (remark != null && remark.isNotEmpty) {
      request.fields['remark'] = remark;
    }

    request.files.add(
      await http.MultipartFile.fromPath('image', imageFile.path),
    );

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response.body, response.statusCode);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return body;
    }
    _handleError(body, response.statusCode);
    return body;
  }

  // 13. Complete Continuous Assignment (POST /api/project-assignments/{id}/complete)
  static Future<Map<String, dynamic>> completeContinuousAssignment(int assignmentId) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/project-assignments/$assignmentId/complete');

    final response = await http.post(
      uri,
      headers: await _getHeaders(isJson: true),
    );

    final body = _decode(response.body, response.statusCode);
    if (response.statusCode == 200 || response.statusCode == 201) {
      return body;
    }
    _handleError(body, response.statusCode);
    return body;
  }

  // 14. Worker Issue / Activity Report (POST /api/activity-reports)
  static Future<ActivityReport> reportIssue({
    required int assignmentId,
    required String reportType,
    required String title,
    required String description,
    File? imageFile,
    double? latitude,
    double? longitude,
    double? locationAccuracy,
  }) async {
    final base = await _getBaseUrl();
    final uri = Uri.parse('$base/activity-reports');

    final request = http.MultipartRequest('POST', uri);
    final headers = await _getHeaders(isJson: false);
    request.headers.addAll(headers);

    request.fields['assignment_id'] = assignmentId.toString();
    request.fields['report_type'] = reportType;
    request.fields['title'] = title;
    request.fields['description'] = description;
    if (latitude != null) {
      request.fields['latitude'] = latitude.toString();
    }
    if (longitude != null) {
      request.fields['longitude'] = longitude.toString();
    }
    if (locationAccuracy != null) {
      request.fields['location_accuracy'] = locationAccuracy.toStringAsFixed(2);
    }

    if (imageFile != null) {
      request.files.add(
        await http.MultipartFile.fromPath('image', imageFile.path),
      );
    }

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);
    final body = _decode(response.body, response.statusCode);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final repData = body['data'] != null ? body['data']['report'] ?? body['data'] : body['report'] ?? body;
      if (repData is Map<String, dynamic>) {
        return ActivityReport.fromJson(repData);
      }
      return ActivityReport(
        id: 0,
        assignmentId: assignmentId,
        reportType: reportType,
        title: title,
        description: description,
        latitude: latitude,
        longitude: longitude,
        locationAccuracy: locationAccuracy,
        status: 'open',
      );
    }
    _handleError(body, response.statusCode);
    throw ApiException('Failed to submit issue report', response.statusCode);
  }

  // 15. Activity Submissions / Uploaded Evidence List (GET /api/activity-submissions)
  static Future<List<ActivitySubmission>> getActivitySubmissions({int? assignmentId}) async {
    final base = await _getBaseUrl();
    final currentUser = await StorageService.getUser();
    final currentUserId = currentUser?.id;

    final query = assignmentId != null ? '?assignment_id=$assignmentId' : '';
    final uri = Uri.parse('$base/activity-submissions$query');

    List<ActivitySubmission> fetched = [];

    try {
      final response = await http.get(
        uri,
        headers: await _getHeaders(isJson: true),
      );

      final body = _decode(response.body, response.statusCode);
      if (response.statusCode == 200) {
        final dynamic rawData = body['data'] ?? body['submissions'] ?? body['activity_submissions'] ?? body;
        List list = [];
        if (rawData is List) {
          list = rawData;
        } else if (rawData is Map) {
          if (rawData['data'] is List) {
            list = rawData['data'];
          } else if (rawData['submissions'] is List) {
            list = rawData['submissions'];
          } else if (rawData['items'] is List) {
            list = rawData['items'];
          }
        }

        fetched = list
            .whereType<Map>()
            .map((item) => ActivitySubmission.fromJson(Map<String, dynamic>.from(item)))
            .toList();
      }
    } catch (_) {
      // Fallback below
    }

    // Also extract submissions from current worker's assigned tasks
    final Set<int> workerAssignmentIds = {};
    try {
      final assignments = await getProjectAssignments();
      for (final a in assignments) {
        workerAssignmentIds.add(a.id);
        if (assignmentId != null && a.id != assignmentId) continue;
        for (final sub in a.submissions) {
          if (!fetched.any((x) => x.id == sub.id && sub.id > 0)) {
            fetched.add(sub);
          }
        }
      }
    } catch (_) {}

    // Strictly filter evidence so ONLY the current logged-in worker's images are included
    if (currentUserId != null && currentUserId > 0) {
      fetched = fetched.where((s) {
        if (assignmentId != null && s.assignmentId != assignmentId) return false;

        // If workerId is present on submission, must match current user's id
        if (s.workerId != null && s.workerId! > 0) {
          return s.workerId == currentUserId;
        }

        // If workerId is not populated in JSON, verify it belongs to this worker's assigned tasks
        if (workerAssignmentIds.isNotEmpty) {
          return workerAssignmentIds.contains(s.assignmentId);
        }

        return true;
      }).toList();
    }

    // Also merge with locally cached submissions for this worker
    final saved = await StorageService.getSavedSubmissions();
    for (final s in saved) {
      if (assignmentId != null && s.assignmentId != assignmentId) continue;
      if (currentUserId != null && s.workerId != null && s.workerId != currentUserId) continue;

      final existingIdx = fetched.indexWhere((x) => x.id == s.id && s.id > 0);
      if (existingIdx == -1) {
        fetched.add(s);
      }
    }

    // Save back to storage
    await StorageService.saveSubmissionsList(fetched);

    // Check for approval status updates & notify!
    await NotificationService.instance.checkApprovalStatusUpdates(submissions: fetched);

    // Sort descending by created_at
    fetched.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));

    return fetched;
  }
}