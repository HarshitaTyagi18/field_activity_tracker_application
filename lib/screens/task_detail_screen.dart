import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/assignment_model.dart';
import '../models/activity_session_model.dart';
import '../models/activity_submission_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../services/image_compressor.dart';
import '../services/location_service.dart';
import '../services/tracking_service.dart';
import 'report_issue_screen.dart';
import 'evidence_gallery_screen.dart';

class TaskDetailScreen extends StatefulWidget {
  final ProjectAssignment assignment;

  const TaskDetailScreen({
    super.key,
    required this.assignment,
  });

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  late ProjectAssignment _assignment;
  List<ActivitySubmission> _taskSubmissions = [];
  String _baseUrl = '';
  bool _loading = false;
  String? _statusMessage;

  // Single Submission State
  File? _singleImage;
  File? _singleCompressed;
  Position? _singlePosition;
  final _singleRemarkController = TextEditingController();

  // Start / End State
  ActivitySession? _activeSession;
  File? _startImage;
  File? _startCompressed;
  Position? _startPosition;
  final _startRemarkController = TextEditingController();

  File? _endImage;
  File? _endCompressed;
  Position? _endPosition;
  final _endRemarkController = TextEditingController();

  // Continuous Tracking State
  final TrackingService _tracker = TrackingService.instance;
  final _updateRemarkController = TextEditingController();
  File? _updateCompressed;

  @override
  void initState() {
    super.initState();
    _assignment = widget.assignment;
    _activeSession = _assignment.activeSession;
    _tracker.addListener(_onTrackerUpdated);
    _refreshDetail();
    _acquireInitialGps();
  }

  @override
  void dispose() {
    _tracker.removeListener(_onTrackerUpdated);
    _singleRemarkController.dispose();
    _startRemarkController.dispose();
    _endRemarkController.dispose();
    _updateRemarkController.dispose();
    super.dispose();
  }

  void _onTrackerUpdated() {
    if (mounted) setState(() {});
  }

  Future<void> _acquireInitialGps() async {
    try {
      final pos = await LocationService.getCurrentLocation();
      if (mounted) {
        setState(() {
          _singlePosition = pos;
          _startPosition = pos;
          _endPosition = pos;
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshDetail() async {
    try {
      final base = await StorageService.getBaseUrl();
      final updated = await ApiService.getProjectAssignmentDetail(_assignment.id);
      final subs = await ApiService.getActivitySubmissions(assignmentId: _assignment.id);

      if (mounted) {
        setState(() {
          _baseUrl = base;
          _assignment = updated;
          _taskSubmissions = subs;
          if (updated.activeSession != null) {
            _activeSession = updated.activeSession;
          }
        });
      }
    } catch (_) {
      final base = await StorageService.getBaseUrl();
      final local = await StorageService.getSavedSubmissions();
      if (mounted) {
        setState(() {
          _baseUrl = base;
          _taskSubmissions = local.where((s) => s.assignmentId == _assignment.id).toList();
        });
      }
    }
  }

  Future<void> _pickImageFor(String target, ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 90);
    if (picked == null) return;

    final orig = File(picked.path);
    final comp = await ImageCompressor.compress(orig, quality: 65);

    setState(() {
      if (target == 'single') {
        _singleImage = orig;
        _singleCompressed = comp;
      } else if (target == 'start') {
        _startImage = orig;
        _startCompressed = comp;
      } else if (target == 'end') {
        _endImage = orig;
        _endCompressed = comp;
      } else if (target == 'update') {
        _updateCompressed = comp;
      }
    });
  }

  void _showImagePicker(String target) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: Colors.indigo),
              title: const Text('Capture with Camera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImageFor(target, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.indigo),
              title: const Text('Select from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImageFor(target, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  // Submit Single Photo Submission
  Future<void> _submitSingle() async {
    if (_singleCompressed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select or capture a proof image first.')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _statusMessage = 'Fetching accurate GPS...';
    });

    try {
      final pos = await LocationService.getCurrentLocation();
      setState(() => _statusMessage = 'Uploading compressed evidence...');

      await ApiService.submitSingleActivity(
        assignmentId: _assignment.id,
        imageFile: _singleCompressed!,
        latitude: pos.latitude,
        longitude: pos.longitude,
        locationAccuracy: pos.accuracy,
        remark: _singleRemarkController.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _singleImage = null;
        _singleCompressed = null;
        _singleRemarkController.clear();
      });

      _showSuccessDialog(
        'Evidence Submitted',
        'Your photo evidence was successfully submitted. Status is now PENDING REVIEW by Admin/Company.',
      );
      _refreshDetail();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Start Session (Check-in)
  Future<void> _startSession() async {
    if (_startCompressed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please capture a start site photo first.')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _statusMessage = 'Fetching GPS coordinates...';
    });

    try {
      final pos = await LocationService.getCurrentLocation();
      setState(() => _statusMessage = 'Starting session on server...');

      final session = await ApiService.startActivitySession(
        assignmentId: _assignment.id,
        startImage: _startCompressed!,
        startLatitude: pos.latitude,
        startLongitude: pos.longitude,
        startLocationAccuracy: pos.accuracy,
        startRemark: _startRemarkController.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _activeSession = session;
      });

      _showSuccessDialog(
        'Activity Started!',
        'Session #${session.id} is now IN PROGRESS. Submit completion proof when your work is finished.',
      );
      _refreshDetail();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Complete Session (Check-out)
  Future<void> _completeSession() async {
    if (_activeSession == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active session found to complete.')),
      );
      return;
    }

    if (_endCompressed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please capture completion photo proof first.')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _statusMessage = 'Fetching completion GPS...';
    });

    try {
      final pos = await LocationService.getCurrentLocation();
      setState(() => _statusMessage = 'Submitting completion proof...');

      await ApiService.completeActivitySession(
        sessionId: _activeSession!.id,
        endImage: _endCompressed!,
        endLatitude: pos.latitude,
        endLongitude: pos.longitude,
        endLocationAccuracy: pos.accuracy,
        endRemark: _endRemarkController.text.trim(),
      );

      if (!mounted) return;
      _showSuccessDialog(
        'Activity Completed!',
        'Your activity session has been completed and sent for review (Pending Approval).',
      );
      _refreshDetail();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Continuous Tracking: Send Progress Photo Update
  Future<void> _sendProgressUpdate() async {
    if (_updateCompressed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an update image first.')),
      );
      return;
    }

    setState(() {
      _loading = true;
      _statusMessage = 'Capturing GPS & uploading update...';
    });

    try {
      final pos = await LocationService.getCurrentLocation();

      await ApiService.sendActivityUpdate(
        assignmentId: _assignment.id,
        sessionId: _activeSession?.id,
        imageFile: _updateCompressed!,
        latitude: pos.latitude,
        longitude: pos.longitude,
        locationAccuracy: pos.accuracy,
        remark: _updateRemarkController.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _updateCompressed = null;
        _updateRemarkController.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Intermediate progress update uploaded successfully!'),
          backgroundColor: Colors.green,
        ),
      );
      _refreshDetail();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Continuous Tracking: Complete Assignment
  Future<void> _completeContinuousTask() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Continuous Task?'),
        content: const Text(
          'Are you sure you want to finish this tracking assignment? It will be marked for approval.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finish Task'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _loading = true;
      _statusMessage = 'Marking assignment completed...';
    });

    try {
      _tracker.stopTracking();
      await ApiService.completeContinuousAssignment(_assignment.id);

      if (!mounted) return;
      _showSuccessDialog(
        'Task Completed!',
        'Continuous tracking assignment submitted for review (Pending Approval).',
      );
      _refreshDetail();
    } catch (e) {
      if (!mounted) return;
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showSuccessDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: Text(message),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showError(String message) {
    if (message.toLowerCase().contains('not authorized') ||
        message.toLowerCase().contains('forbidden') ||
        message.toLowerCase().contains('403')) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.shield_outlined, color: Colors.orange, size: 28),
              SizedBox(width: 8),
              Text('Not Authorized'),
            ],
          ),
          content: Text(
            '$message\n\nBackend Check: You can only submit evidence for assignments belonging to your worker ID and company.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_assignment.title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'View Evidences Gallery',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EvidenceGalleryScreen(initialAssignmentId: _assignment.id),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh Task',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshDetail,
          ),
          IconButton(
            tooltip: 'Report Issue',
            icon: const Icon(Icons.warning_amber_rounded, color: Colors.amberAccent),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ReportIssueScreen(
                  assignmentId: _assignment.id,
                  assignmentTitle: _assignment.title,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Card: Info, Mode, Status
                _buildHeaderCard(theme),
                const SizedBox(height: 16),

                // Mode Specific Action Flow
                if (_assignment.activityType == 'single_submission')
                  _buildSingleSubmissionFlow(theme)
                else if (_assignment.activityType == 'start_end')
                  _buildStartEndFlow(theme)
                else if (_assignment.activityType == 'continuous_tracking')
                  _buildContinuousTrackingFlow(theme)
                else
                  _buildSingleSubmissionFlow(theme),

                const SizedBox(height: 16),

                // Submitted Proofs / Evidences Section
                _buildSubmittedProofsSection(theme),

                const SizedBox(height: 16),

                // Report Problem Button
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ReportIssueScreen(
                        assignmentId: _assignment.id,
                        assignmentTitle: _assignment.title,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.report_problem_outlined, color: Colors.orange),
                  label: const Text('Report Field Problem / Issue on this Task'),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.orange.shade300),
                    foregroundColor: Colors.orange.shade900,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),

          // Loading overlay
          if (_loading)
            Container(
              color: Colors.black45,
              child: Center(
                child: Card(
                  elevation: 6,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          _statusMessage ?? 'Processing...',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Submitted Proofs / Evidences Section
  Widget _buildSubmittedProofsSection(ThemeData theme) {
    if (_taskSubmissions.isEmpty) return const SizedBox.shrink();

    final approvedCount = _taskSubmissions.where((s) => s.approvalStatus.toLowerCase() == 'approved').length;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_outlined, color: Colors.indigo),
                    const SizedBox(width: 8),
                    Text(
                      'Submitted Evidence (${_taskSubmissions.length})',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                if (approvedCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle, size: 12, color: Colors.green),
                        const SizedBox(width: 4),
                        Text(
                          '$approvedCount Approved',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Photos submitted for this task and their live approval status.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),

            // Horizontal List of Proofs
            SizedBox(
              height: 170,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _taskSubmissions.length,
                separatorBuilder: (c, i) => const SizedBox(width: 10),
                itemBuilder: (ctx, idx) {
                  final sub = _taskSubmissions[idx];
                  final imgUrl = sub.fullImageUrl(_baseUrl);
                  final isApproved = sub.approvalStatus.toLowerCase() == 'approved';
                  final isRejected = sub.approvalStatus.toLowerCase() == 'rejected';
                  final statusColor = isApproved ? Colors.green : (isRejected ? Colors.red : Colors.orange.shade800);

                  return InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EvidenceGalleryScreen(initialAssignmentId: _assignment.id),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 140,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
                                  child: imgUrl != null
                                      ? Image.network(
                                          imgUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (c, e, s) => Container(
                                            color: Colors.grey.shade200,
                                            child: const Icon(Icons.broken_image, color: Colors.grey),
                                          ),
                                        )
                                      : Container(
                                          color: Colors.grey.shade200,
                                          child: const Icon(Icons.photo_outlined, color: Colors.grey),
                                        ),
                                ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: statusColor,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      sub.displayStatus,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sub.createdAt != null
                                      ? DateFormat('hh:mm a, dd MMM').format(sub.createdAt!.toLocal())
                                      : 'Recently uploaded',
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                ),
                                if (sub.remark != null && sub.remark!.isNotEmpty)
                                  Text(
                                    sub.remark!,
                                    style: const TextStyle(fontSize: 9, color: Colors.black54),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Header Details Card
  Widget _buildHeaderCard(ThemeData theme) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'TASK #${_assignment.id}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.indigo),
                  ),
                ),
                _buildStatusBadge(_assignment.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _assignment.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (_assignment.projectName != null) ...[
              const SizedBox(height: 4),
              Text(
                'Project: ${_assignment.projectName}',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700, fontWeight: FontWeight.w500),
              ),
            ],
            if (_assignment.description != null && _assignment.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _assignment.description!,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
              ),
            ],
            const Divider(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _buildMetaItem(Icons.category_outlined, 'Mode: ${_assignment.displayActivityType}'),
                if (_assignment.locationName != null)
                  _buildMetaItem(Icons.place_outlined, _assignment.locationName!),
                if (_assignment.targetQuantity != null)
                  _buildMetaItem(Icons.flag_outlined, 'Target: ${_assignment.targetQuantity} units'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 1. Single Submission Flow Card
  Widget _buildSingleSubmissionFlow(ThemeData theme) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.camera_alt_outlined, color: Colors.indigo),
                const SizedBox(width: 8),
                Text(
                  'Single Evidence Submission',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Capture a high quality proof photo with geotagging and remarks to verify activity.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // Image Preview Box
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: _singleImage == null
                    ? Center(
                        child: TextButton.icon(
                          onPressed: () => _showImagePicker('single'),
                          icon: const Icon(Icons.add_a_photo, size: 28),
                          label: const Text('Capture / Choose Proof Photo'),
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(_singleCompressed ?? _singleImage!, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: CircleAvatar(
                              backgroundColor: Colors.black54,
                              child: IconButton(
                                icon: const Icon(Icons.edit, color: Colors.white, size: 18),
                                onPressed: () => _showImagePicker('single'),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (_singleCompressed != null) ...[
              const SizedBox(height: 6),
              Text(
                'Compressed size: ${ImageCompressor.kilobytes(_singleCompressed!).toStringAsFixed(1)} KB',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
            const SizedBox(height: 16),

            // GPS Geotag status
            _buildGpsTagTile(_singlePosition, () => _acquireInitialGps()),
            const SizedBox(height: 16),

            // Remark field
            TextField(
              controller: _singleRemarkController,
              decoration: const InputDecoration(
                labelText: 'Remark / Proof Note',
                hintText: 'e.g. Poster installed at main gate',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.note_alt_outlined),
              ),
            ),
            const SizedBox(height: 20),

            // Submit Button
            ElevatedButton.icon(
              onPressed: _loading ? null : _submitSingle,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Submit Field Evidence', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 2. Start / End Session Flow Card
  Widget _buildStartEndFlow(ThemeData theme) {
    final isInProgress = _activeSession != null && _activeSession!.status == 'in_progress';
    final isPendingApproval = _activeSession != null && _activeSession!.status == 'pending_approval';

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.timer_outlined, color: Colors.indigo),
                const SizedBox(width: 8),
                Text(
                  'Start / End Session Flow',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Required for canopy / multi-hour activity. Check-in at start & check-out at finish.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // If not yet started
            if (_activeSession == null || _activeSession!.status == 'pending') ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info, color: Colors.blue, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Step 1: Capture start-site photo and start activity.',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blue),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Start Photo Picker
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _startImage == null
                      ? Center(
                          child: TextButton.icon(
                            onPressed: () => _showImagePicker('start'),
                            icon: const Icon(Icons.add_a_photo, size: 28),
                            label: const Text('Capture Start Site Photo'),
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(_startCompressed ?? _startImage!, fit: BoxFit.cover),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              _buildGpsTagTile(_startPosition, () => _acquireInitialGps()),
              const SizedBox(height: 12),
              TextField(
                controller: _startRemarkController,
                decoration: const InputDecoration(
                  labelText: 'Start Remark (Optional)',
                  hintText: 'e.g. Canopy setup initiated',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loading ? null : _startSession,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start Activity (Check-In)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ]
            // If in progress -> End Flow
            else if (isInProgress) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timelapse, color: Colors.green, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Session #${_activeSession!.id} is IN PROGRESS',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                          if (_activeSession!.startTime != null)
                            Text(
                              'Started at: ${DateFormat('hh:mm a, dd MMM').format(_activeSession!.startTime!.toLocal())}',
                              style: const TextStyle(fontSize: 11, color: Colors.black54),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Step 2: Capture completion proof photo and complete session.',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 10),

              // End Photo Picker
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _endImage == null
                      ? Center(
                          child: TextButton.icon(
                            onPressed: () => _showImagePicker('end'),
                            icon: const Icon(Icons.add_a_photo, size: 28),
                            label: const Text('Capture Completion Proof Photo'),
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(_endCompressed ?? _endImage!, fit: BoxFit.cover),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              _buildGpsTagTile(_endPosition, () => _acquireInitialGps()),
              const SizedBox(height: 12),
              TextField(
                controller: _endRemarkController,
                decoration: const InputDecoration(
                  labelText: 'End Remark (Optional)',
                  hintText: 'e.g. Canopy dismantled and target accomplished',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loading ? null : _completeSession,
                icon: const Icon(Icons.stop),
                label: const Text('Complete Activity (Check-Out)'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ]
            // If completed / pending approval
            else if (isPendingApproval) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.hourglass_top, color: Colors.orange, size: 36),
                    SizedBox(height: 8),
                    Text(
                      'Session Completed & Awaiting Review',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Your start & end proofs were submitted. The company or admin team will verify and approve.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // 3. Continuous Tracking Flow Card
  Widget _buildContinuousTrackingFlow(ThemeData theme) {
    final isTrackingThis = _tracker.isTracking && _tracker.activeAssignmentId == _assignment.id;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.route_outlined, color: Colors.indigo),
                const SizedBox(width: 8),
                Text(
                  'Continuous GPS Tracking',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Periodically streams your field GPS coordinates and accepts progress photo updates.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // Live Tracking Panel
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isTrackingThis ? Colors.green.shade50 : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isTrackingThis ? Colors.green.shade400 : Colors.grey.shade300,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isTrackingThis ? Icons.satellite_alt : Icons.location_off,
                            color: isTrackingThis ? Colors.green : Colors.grey,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isTrackingThis ? 'Live GPS Active' : 'GPS Tracking Inactive',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isTrackingThis ? Colors.green.shade900 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      Switch(
                        value: isTrackingThis,
                        activeThumbColor: Colors.green,
                        onChanged: (val) {
                          if (val) {
                            _tracker.startTracking(_assignment.id);
                          } else {
                            _tracker.stopTracking();
                          }
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                  if (isTrackingThis) ...[
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('Interval', '20s'),
                        _buildStatColumn('Pings Sent', '${_tracker.pointsSent}'),
                        if (_tracker.lastPosition != null)
                          _buildStatColumn(
                            'Accuracy',
                            '±${_tracker.lastPosition!.accuracy.toStringAsFixed(1)}m',
                          ),
                        if (_tracker.lastSentTime != null)
                          _buildStatColumn(
                            'Last Ping',
                            '${DateTime.now().difference(_tracker.lastSentTime!).inSeconds}s ago',
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Intermediate Photo Upload
            const Text(
              'Add Progress Photo Proof (Optional):',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            if (_updateCompressed != null)
              Stack(
                children: [
                  Container(
                    height: 140,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(_updateCompressed!, fit: BoxFit.cover),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      backgroundColor: Colors.black54,
                      radius: 16,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.close, color: Colors.white, size: 16),
                        onPressed: () => setState(() {
                          _updateCompressed = null;
                        }),
                      ),
                    ),
                  ),
                ],
              )
            else
              OutlinedButton.icon(
                onPressed: () => _showImagePicker('update'),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add Progress Photo'),
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _updateRemarkController,
              decoration: const InputDecoration(
                labelText: 'Progress Description / Landmark',
                hintText: 'e.g. Reached Sector 15 checkpoint',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: (_updateCompressed == null || _loading) ? null : _sendProgressUpdate,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Send Progress Update'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade700,
                foregroundColor: Colors.white,
              ),
            ),
            const Divider(height: 32),

            // Complete Assignment Button
            ElevatedButton.icon(
              onPressed: _loading ? null : _completeContinuousTask,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Complete & Finish Assignment', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGpsTagTile(Position? pos, VoidCallback onRefresh) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            pos != null ? Icons.my_location : Icons.location_searching,
            color: pos != null ? Colors.green : Colors.orange,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pos != null
                  ? 'Lat: ${pos.latitude.toStringAsFixed(6)}, Lng: ${pos.longitude.toStringAsFixed(6)} (±${pos.accuracy.toStringAsFixed(1)}m)'
                  : 'Acquiring GPS location...',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18),
            onPressed: onRefresh,
            tooltip: 'Refresh GPS',
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      ],
    );
  }

  Widget _buildMetaItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.indigo),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg = Colors.grey.shade200;
    Color fg = Colors.grey.shade800;

    switch (status.toLowerCase()) {
      case 'in_progress':
      case 'active':
        bg = Colors.blue.shade50;
        fg = Colors.blue.shade800;
        break;
      case 'pending_approval':
      case 'in_review':
      case 'submitted':
        bg = Colors.amber.shade50;
        fg = Colors.amber.shade900;
        break;
      case 'completed':
      case 'approved':
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        break;
      case 'rejected':
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(
        status.replaceAll('_', ' ').toUpperCase(),
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: fg),
      ),
    );
  }
}
