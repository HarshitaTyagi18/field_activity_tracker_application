import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/worker_model.dart';
import '../models/activity_submission_model.dart';

/// Persists auth token, user profile, submissions and server settings locally.
class StorageService {
  static const _tokenKey = 'auth_token';
  static const _userKey = 'auth_user';
  static const _baseUrlKey = 'custom_base_url';
  static const _submissionsKey = 'local_activity_submissions';

  // Default fallback base URL
  static const String defaultBaseUrl = 'https://field.unbaiq.com/api';

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> saveUser(WorkerUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  static Future<WorkerUser?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_userKey);
    if (jsonStr == null || jsonStr.isEmpty) return null;
    try {
      final map = jsonDecode(jsonStr);
      return WorkerUser.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<String> _getSubmissionsKey() async {
    final user = await getUser();
    if (user != null && user.id > 0) {
      return '${_submissionsKey}_${user.id}';
    }
    return _submissionsKey;
  }

  static Future<void> saveSubmission(ActivitySubmission submission) async {
    final prefs = await SharedPreferences.getInstance();
    final user = await getUser();
    final key = await _getSubmissionsKey();

    ActivitySubmission subToSave = submission;
    if (subToSave.workerId == null && user != null) {
      subToSave = ActivitySubmission(
        id: submission.id,
        assignmentId: submission.assignmentId,
        assignmentTitle: submission.assignmentTitle,
        workerId: user.id,
        imagePath: submission.imagePath,
        latitude: submission.latitude,
        longitude: submission.longitude,
        locationAccuracy: submission.locationAccuracy,
        remark: submission.remark,
        approvalStatus: submission.approvalStatus,
        createdAt: submission.createdAt,
      );
    }

    final list = await getSavedSubmissions();
    // Insert at start or update existing
    final existingIdx = list.indexWhere((s) => s.id == subToSave.id && subToSave.id > 0);
    if (existingIdx >= 0) {
      list[existingIdx] = subToSave;
    } else {
      list.insert(0, subToSave);
    }
    // Keep max 100
    final limited = list.length > 100 ? list.sublist(0, 100) : list;
    await prefs.setString(
      key,
      jsonEncode(limited.map((s) => s.toJson()).toList()),
    );
  }

  static Future<void> saveSubmissionsList(List<ActivitySubmission> newItems) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getSubmissionsKey();
    final current = await getSavedSubmissions();
    final map = <int, ActivitySubmission>{};
    for (final s in current) {
      if (s.id > 0) map[s.id] = s;
    }
    for (final s in newItems) {
      if (s.id > 0) map[s.id] = s;
    }
    final merged = map.values.toList()
      ..sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    final limited = merged.length > 100 ? merged.sublist(0, 100) : merged;
    await prefs.setString(
      key,
      jsonEncode(limited.map((s) => s.toJson()).toList()),
    );
  }

  static Future<List<ActivitySubmission>> getSavedSubmissions() async {
    final prefs = await SharedPreferences.getInstance();
    final user = await getUser();
    final key = await _getSubmissionsKey();
    final jsonStr = prefs.getString(key);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is List) {
        final list = decoded
            .whereType<Map>()
            .map((item) => ActivitySubmission.fromJson(Map<String, dynamic>.from(item)))
            .toList();

        if (user != null && user.id > 0) {
          return list.where((s) => s.workerId == null || s.workerId == user.id).toList();
        }
        return list;
      }
    } catch (_) {}
    return [];
  }

  static Future<void> saveBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    var cleanUrl = url.trim();
    if (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.substring(0, cleanUrl.length - 1);
    }
    if (!cleanUrl.endsWith('/api')) {
      cleanUrl = '$cleanUrl/api';
    }
    await prefs.setString(_baseUrlKey, cleanUrl);
  }

  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_baseUrlKey);
    if (saved != null && saved.isNotEmpty && !saved.contains('192.168.1.18')) {
      return saved;
    }
    return defaultBaseUrl;
  }

  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _getSubmissionsKey();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
    await prefs.remove(_submissionsKey);
    await prefs.remove(key);
  }

  static Future<void> clearToken() async {
    await clearAll();
  }
}