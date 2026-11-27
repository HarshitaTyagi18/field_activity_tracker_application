import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'api_service.dart';
import 'location_service.dart';

class TrackingService extends ChangeNotifier {
  static final TrackingService instance = TrackingService._internal();
  TrackingService._internal();

  Timer? _timer;
  int? _activeAssignmentId;
  bool _isTracking = false;
  Position? _lastPosition;
  DateTime? _lastSentTime;
  int _pointsSent = 0;
  String? _lastError;

  bool get isTracking => _isTracking;
  int? get activeAssignmentId => _activeAssignmentId;
  Position? get lastPosition => _lastPosition;
  DateTime? get lastSentTime => _lastSentTime;
  int get pointsSent => _pointsSent;
  String? get lastError => _lastError;

  Future<void> startTracking(int assignmentId, {int intervalSeconds = 20}) async {
    if (_isTracking && _activeAssignmentId == assignmentId) return;

    stopTracking();

    _activeAssignmentId = assignmentId;
    _isTracking = true;
    _pointsSent = 0;
    _lastError = null;
    notifyListeners();

    // Send immediately once
    _sendLocationTick();

    // Setup periodic sending
    _timer = Timer.periodic(Duration(seconds: intervalSeconds), (timer) {
      if (!_isTracking || _activeAssignmentId == null) {
        timer.cancel();
        return;
      }
      _sendLocationTick();
    });
  }

  Future<void> _sendLocationTick() async {
    if (_activeAssignmentId == null) return;
    try {
      final pos = await LocationService.getCurrentLocation();
      _lastPosition = pos;

      await ApiService.sendWorkerLocation(
        assignmentId: _activeAssignmentId!,
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracy: pos.accuracy,
        speed: pos.speed,
        heading: pos.heading,
      );

      _lastSentTime = DateTime.now();
      _pointsSent++;
      _lastError = null;
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
    }
  }

  void stopTracking() {
    _timer?.cancel();
    _timer = null;
    _isTracking = false;
    _activeAssignmentId = null;
    notifyListeners();
  }
}
