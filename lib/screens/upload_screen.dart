import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/assignment_model.dart';
import '../services/api_service.dart';
import '../services/image_compressor.dart';
import '../services/location_service.dart';
import 'login_screen.dart';
import 'evidence_gallery_screen.dart';

class UploadScreen extends StatefulWidget {
  final int? initialAssignmentId;

  const UploadScreen({super.key, this.initialAssignmentId});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _assignmentIdController = TextEditingController();
  final _remarkController = TextEditingController();

  List<ProjectAssignment> _assignments = [];
  ProjectAssignment? _selectedAssignment;
  bool _loadingAssignments = true;

  File? _originalFile;
  File? _compressedFile;
  bool _busy = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialAssignmentId != null) {
      _assignmentIdController.text = widget.initialAssignmentId.toString();
    }
    _loadAssignments();
  }

  Future<void> _loadAssignments() async {
    try {
      final list = await ApiService.getProjectAssignments();
      if (mounted) {
        setState(() {
          _assignments = list;
          if (widget.initialAssignmentId != null) {
            _selectedAssignment = list.firstWhere(
              (a) => a.id == widget.initialAssignmentId,
              orElse: () => list.first,
            );
          } else if (list.isNotEmpty) {
            _selectedAssignment = list.first;
            _assignmentIdController.text = list.first.id.toString();
          }
          _loadingAssignments = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingAssignments = false);
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 90);
    if (picked == null) return;

    final orig = File(picked.path);
    final comp = await ImageCompressor.compress(orig, quality: 65);

    setState(() {
      _originalFile = orig;
      _compressedFile = comp;
      _status = '';
    });
  }

  void _showSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera, color: Colors.indigo),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.indigo),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _compressAndUpload() async {
    int? targetId;
    if (_selectedAssignment != null) {
      targetId = _selectedAssignment!.id;
    } else {
      targetId = int.tryParse(_assignmentIdController.text.trim());
    }

    if (targetId == null || targetId <= 0) {
      setState(() => _status = 'Error: Please select or enter a valid Assignment ID');
      return;
    }

    if (_originalFile == null) {
      setState(() => _status = 'Error: Please select or capture an image');
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Compressing image & getting location...';
    });

    try {
      final compressed = _compressedFile ?? await ImageCompressor.compress(_originalFile!);
      final position = await LocationService.getCurrentLocation();

      setState(() => _status = 'Uploading field proof to server...');

      await ApiService.submitSingleActivity(
        assignmentId: targetId,
        imageFile: compressed,
        latitude: position.latitude,
        longitude: position.longitude,
        locationAccuracy: position.accuracy,
        remark: _remarkController.text.trim(),
      );

      setState(() {
        _status = 'Upload successful! Status: PENDING REVIEW by Admin.';
        _originalFile = null;
        _compressedFile = null;
        _remarkController.clear();
      });
    } catch (e) {
      setState(() => _status = 'Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    await ApiService.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final originalKb = _originalFile != null ? ImageCompressor.kilobytes(_originalFile!) : null;
    final compressedKb =
        _compressedFile != null ? ImageCompressor.kilobytes(_compressedFile!) : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Field Activity Upload'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'View Uploaded Evidences',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EvidenceGalleryScreen()),
            ),
          ),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Assignment selector
              if (!_loadingAssignments && _assignments.isNotEmpty) ...[
                const Text('Select Task / Assignment:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                DropdownButtonFormField<ProjectAssignment>(
                  initialValue: _selectedAssignment,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: _assignments.map((a) {
                    return DropdownMenuItem(
                      value: a,
                      child: Text('#${a.id}: ${a.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedAssignment = val;
                        _assignmentIdController.text = val.id.toString();
                      });
                    }
                  },
                ),
                const SizedBox(height: 16),
              ] else ...[
                TextField(
                  controller: _assignmentIdController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Assignment ID *',
                    hintText: 'e.g. 1',
                    helperText: 'Must be an assignment assigned to your logged-in worker ID',
                    prefixIcon: Icon(Icons.tag),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Image Box
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: _originalFile == null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo, size: 52, color: Colors.grey.shade400),
                              const SizedBox(height: 8),
                              const Text('No photo selected', style: TextStyle(color: Colors.black54)),
                            ],
                          ),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(_compressedFile ?? _originalFile!, fit: BoxFit.cover),
                        ),
                ),
              ),
              const SizedBox(height: 14),

              ElevatedButton.icon(
                onPressed: _busy ? null : _showSourcePicker,
                icon: const Icon(Icons.image),
                label: const Text('Choose / Capture Image'),
              ),
              const SizedBox(height: 10),

              if (originalKb != null && compressedKb != null)
                Text(
                  'Original: ${originalKb.toStringAsFixed(1)} KB  →  Compressed: ${compressedKb.toStringAsFixed(1)} KB (${(100 - (compressedKb / originalKb * 100)).toStringAsFixed(0)}% smaller)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              const SizedBox(height: 14),

              TextField(
                controller: _remarkController,
                decoration: const InputDecoration(
                  labelText: 'Remark / Proof Note',
                  hintText: 'e.g. Completed poster installation',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),

              ElevatedButton(
                onPressed: (_originalFile == null || _busy) ? null : _compressAndUpload,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation(Colors.white)),
                      )
                    : const Text('Compress, Tag GPS & Upload Evidence', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 16),

              if (_status.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _status.startsWith('Error') ? Colors.red.shade50 : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _status.startsWith('Error') ? Colors.red.shade200 : Colors.green.shade200,
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        _status,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _status.startsWith('Error') ? Colors.red.shade900 : Colors.green.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!_status.startsWith('Error')) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => const EvidenceGalleryScreen()),
                          ),
                          icon: const Icon(Icons.photo_library, size: 16),
                          label: const Text('View in Evidence Gallery'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // View Gallery Button
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const EvidenceGalleryScreen()),
                ),
                icon: const Icon(Icons.photo_library_outlined, color: Colors.indigo),
                label: const Text('View All My Uploaded Proofs & Approval Status'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: Colors.indigo.shade200),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}