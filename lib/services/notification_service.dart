import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/activity_submission_model.dart';
import '../models/assignment_model.dart';
import '../models/notification_model.dart';

class NotificationService extends ChangeNotifier {
  static final NotificationService instance = NotificationService._internal();
  NotificationService._internal();

  static const String _notificationsKey = 'app_notifications_history';
  static const String _statusCacheKey = 'submissions_status_cache';

  List<AppNotification> _notifications = [];
  Map<String, String> _knownStatuses = {};
  bool _initialized = false;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  Future<void> init() async {
    if (_initialized) return;
    final prefs = await SharedPreferences.getInstance();

    final notifStr = prefs.getString(_notificationsKey);
    if (notifStr != null && notifStr.isNotEmpty) {
      _notifications = AppNotification.decodeList(notifStr);
    }

    final statusStr = prefs.getString(_statusCacheKey);
    if (statusStr != null && statusStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(statusStr);
        if (decoded is Map) {
          _knownStatuses = Map<String, String>.from(decoded);
        }
      } catch (_) {}
    }

    _initialized = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notificationsKey, AppNotification.encodeList(_notifications));
    await prefs.setString(_statusCacheKey, jsonEncode(_knownStatuses));
  }

  Future<void> addNotification({
    required String title,
    required String message,
    String type = 'approved',
    int? assignmentId,
    int? submissionId,
  }) async {
    await init();
    final notif = AppNotification(
      id: '${DateTime.now().millisecondsSinceEpoch}_${_notifications.length}',
      title: title,
      message: message,
      type: type,
      timestamp: DateTime.now(),
      isRead: false,
      assignmentId: assignmentId,
      submissionId: submissionId,
    );
    _notifications.insert(0, notif);
    if (_notifications.length > 50) {
      _notifications = _notifications.sublist(0, 50);
    }
    await _save();
    notifyListeners();
  }

  Future<void> markAsRead(String id) async {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx].isRead = true;
      await _save();
      notifyListeners();
    }
  }

  Future<void> markAllAsRead() async {
    for (var n in _notifications) {
      n.isRead = true;
    }
    await _save();
    notifyListeners();
  }

  Future<void> clearAll() async {
    _notifications.clear();
    await _save();
    notifyListeners();
  }

  /// Checks for status transitions (e.g. pending -> approved or rejected)
  /// Returns list of newly generated notifications.
  Future<List<AppNotification>> checkApprovalStatusUpdates({
    List<ProjectAssignment>? assignments,
    List<ActivitySubmission>? submissions,
  }) async {
    await init();
    final newNotifs = <AppNotification>[];
    bool changed = false;

    // 1. Check Submissions status
    if (submissions != null) {
      for (final sub in submissions) {
        if (sub.id <= 0) continue;
        final key = 'sub_${sub.id}';
        final prevStatus = _knownStatuses[key];
        final currentStatus = sub.approvalStatus.toLowerCase().trim();

        if (prevStatus != null && prevStatus != currentStatus) {
          if (currentStatus == 'approved') {
            final notif = AppNotification(
              id: 'notif_${key}_${DateTime.now().millisecondsSinceEpoch}',
              title: '🎉 Evidence Approved!',
              message: 'Your photo evidence for "${sub.assignmentTitle ?? 'Assignment #${sub.assignmentId}'}" has been approved by admin.',
              type: 'approved',
              timestamp: DateTime.now(),
              assignmentId: sub.assignmentId,
              submissionId: sub.id,
            );
            _notifications.insert(0, notif);
            newNotifs.add(notif);
            changed = true;
          } else if (currentStatus == 'rejected') {
            final notif = AppNotification(
              id: 'notif_${key}_${DateTime.now().millisecondsSinceEpoch}',
              title: '❌ Evidence Rejected',
              message: 'Your photo evidence for "${sub.assignmentTitle ?? 'Assignment #${sub.assignmentId}'}" was rejected by admin.',
              type: 'rejected',
              timestamp: DateTime.now(),
              assignmentId: sub.assignmentId,
              submissionId: sub.id,
            );
            _notifications.insert(0, notif);
            newNotifs.add(notif);
            changed = true;
          }
        }
        _knownStatuses[key] = currentStatus;
      }
    }

    // 2. Check Assignments status
    if (assignments != null) {
      for (final a in assignments) {
        final key = 'assign_${a.id}';
        final prevStatus = _knownStatuses[key];
        final currentStatus = a.status.toLowerCase().trim();

        if (prevStatus != null && prevStatus != currentStatus) {
          if (currentStatus == 'completed' || currentStatus == 'approved') {
            final notif = AppNotification(
              id: 'notif_${key}_${DateTime.now().millisecondsSinceEpoch}',
              title: '✅ Task Completed & Approved!',
              message: 'Task #${a.id} "${a.title}" has been verified and marked completed.',
              type: 'approved',
              timestamp: DateTime.now(),
              assignmentId: a.id,
            );
            _notifications.insert(0, notif);
            newNotifs.add(notif);
            changed = true;
          } else if (currentStatus == 'rejected') {
            final notif = AppNotification(
              id: 'notif_${key}_${DateTime.now().millisecondsSinceEpoch}',
              title: '⚠️ Task Needs Correction',
              message: 'Task #${a.id} "${a.title}" was marked rejected by reviewer.',
              type: 'rejected',
              timestamp: DateTime.now(),
              assignmentId: a.id,
            );
            _notifications.insert(0, notif);
            newNotifs.add(notif);
            changed = true;
          }
        }
        _knownStatuses[key] = currentStatus;
      }
    }

    if (changed || _notifications.length > 50) {
      if (_notifications.length > 50) {
        _notifications = _notifications.sublist(0, 50);
      }
      await _save();
      notifyListeners();
    }

    return newNotifs;
  }
}
