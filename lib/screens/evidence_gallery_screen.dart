import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/activity_submission_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../widgets/server_config_dialog.dart';

class EvidenceGalleryScreen extends StatefulWidget {
  final int? initialAssignmentId;

  const EvidenceGalleryScreen({super.key, this.initialAssignmentId});

  @override
  State<EvidenceGalleryScreen> createState() => _EvidenceGalleryScreenState();
}

class _EvidenceGalleryScreenState extends State<EvidenceGalleryScreen> {
  List<ActivitySubmission> _submissions = [];
  bool _loading = true;
  String? _errorMessage;
  String _baseUrl = '';
  String _filter = 'all'; // 'all', 'approved', 'pending', 'rejected'
  bool _isGrid = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final base = await StorageService.getBaseUrl();
      final list = await ApiService.getActivitySubmissions(
        assignmentId: widget.initialAssignmentId,
      );

      if (mounted) {
        setState(() {
          _baseUrl = base;
          _submissions = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final local = await StorageService.getSavedSubmissions();
        final base = await StorageService.getBaseUrl();
        setState(() {
          _baseUrl = base;
          _submissions = widget.initialAssignmentId != null
              ? local.where((s) => s.assignmentId == widget.initialAssignmentId).toList()
              : local;
          _errorMessage = local.isEmpty ? e.toString() : null;
          _loading = false;
        });
      }
    }
  }

  List<ActivitySubmission> get _filteredSubmissions {
    var list = _submissions;

    if (_filter == 'approved') {
      list = list.where((s) => s.approvalStatus.toLowerCase() == 'approved').toList();
    } else if (_filter == 'pending') {
      list = list.where((s) =>
          s.approvalStatus.toLowerCase() == 'pending' ||
          s.approvalStatus.toLowerCase() == 'pending_approval' ||
          s.approvalStatus.toLowerCase() == 'in_review').toList();
    } else if (_filter == 'rejected') {
      list = list.where((s) => s.approvalStatus.toLowerCase() == 'rejected').toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((s) {
        final title = (s.assignmentTitle ?? '').toLowerCase();
        final remark = (s.remark ?? '').toLowerCase();
        final id = s.assignmentId.toString();
        return title.contains(q) || remark.contains(q) || id.contains(q);
      }).toList();
    }

    return list;
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'pending':
      case 'pending_approval':
      case 'in_review':
      default:
        return Colors.orange.shade800;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      case 'pending':
      case 'pending_approval':
      case 'in_review':
      default:
        return Icons.hourglass_top;
    }
  }

  String _formatTimestamp(DateTime? dt) {
    if (dt == null) return 'Time not recorded';
    final local = dt.toLocal();
    final now = DateTime.now();
    final isToday = local.year == now.year && local.month == now.month && local.day == now.day;
    if (isToday) {
      return 'Today, ${DateFormat('hh:mm a').format(local)} (${DateFormat('HH:mm').format(local)})';
    }
    return DateFormat('dd MMM yyyy, hh:mm a').format(local);
  }

  void _showImageDetailModal(ActivitySubmission sub) {
    final imgUrl = sub.fullImageUrl(_baseUrl);

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        sub.assignmentTitle ?? 'Task Evidence #${sub.id}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),

              // Image Viewer (Zoomable)
              Container(
                height: 280,
                color: Colors.black,
                child: imgUrl != null
                    ? InteractiveViewer(
                        clipBehavior: Clip.none,
                        minScale: 0.8,
                        maxScale: 4.0,
                        child: Image.network(
                          imgUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (c, child, progress) {
                            if (progress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value: progress.expectedTotalBytes != null
                                    ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
                                    : null,
                                color: Colors.white,
                              ),
                            );
                          },
                          errorBuilder: (c, err, stack) => Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.broken_image, color: Colors.white54, size: 48),
                                const SizedBox(height: 8),
                                Text(
                                  'Image not reachable\n($imgUrl)',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : const Center(
                        child: Icon(Icons.photo_outlined, color: Colors.white54, size: 54),
                      ),
              ),

              // Info & Metadata
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getStatusColor(sub.approvalStatus).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: _getStatusColor(sub.approvalStatus)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_getStatusIcon(sub.approvalStatus),
                                  size: 16, color: _getStatusColor(sub.approvalStatus)),
                              const SizedBox(width: 6),
                              Text(
                                sub.displayStatus.toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: _getStatusColor(sub.approvalStatus),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Task #${sub.assignmentId}',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.indigo),
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    // Timestamp
                    _buildMetaRow(
                      Icons.access_time,
                      'Submitted At',
                      _formatTimestamp(sub.createdAt),
                    ),
                    const SizedBox(height: 10),

                    // Location coordinates
                    if (sub.latitude != null && sub.longitude != null) ...[
                      _buildMetaRow(
                        Icons.pin_drop,
                        'GPS Geotag',
                        '${sub.latitude!.toStringAsFixed(6)}, ${sub.longitude!.toStringAsFixed(6)}'
                            '${sub.locationAccuracy != null ? ' (±${sub.locationAccuracy!.toStringAsFixed(1)}m)' : ''}',
                      ),
                      const SizedBox(height: 10),
                    ],

                    // Remarks
                    if (sub.remark != null && sub.remark!.isNotEmpty) ...[
                      _buildMetaRow(
                        Icons.comment_outlined,
                        'Remark / Proof Note',
                        sub.remark!,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.indigo),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w500)),
              Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredSubmissions;
    final approvedCount = _submissions.where((s) => s.approvalStatus.toLowerCase() == 'approved').length;
    final pendingCount = _submissions.where((s) =>
        s.approvalStatus.toLowerCase() == 'pending' ||
        s.approvalStatus.toLowerCase() == 'pending_approval' ||
        s.approvalStatus.toLowerCase() == 'in_review').length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialAssignmentId != null
            ? 'Task #${widget.initialAssignmentId} Evidences'
            : 'Uploaded Evidences'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: _isGrid ? 'List View' : 'Grid View',
            icon: Icon(_isGrid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _isGrid = !_isGrid),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
          IconButton(
            tooltip: 'Server Settings',
            icon: const Icon(Icons.settings_ethernet),
            onPressed: () => ServerConfigDialog.show(context),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Chips & Search Bar
          Container(
            color: Colors.indigo.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              children: [
                // Search Box
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Search by task title or remark...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    isDense: true,
                    contentPadding: const EdgeInsets.all(10),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'All (${_submissions.length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip('approved', 'Approved ($approvedCount)', color: Colors.green),
                      const SizedBox(width: 8),
                      _buildFilterChip('pending', 'Pending ($pendingCount)', color: Colors.orange.shade800),
                      const SizedBox(width: 8),
                      _buildFilterChip('rejected', 'Rejected', color: Colors.red),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Body list / grid
          Expanded(
            child: _loading && _submissions.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadData,
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.photo_library_outlined, size: 64, color: Colors.grey.shade400),
                                  const SizedBox(height: 12),
                                  Text(
                                    _errorMessage != null
                                        ? _errorMessage!
                                        : (_searchQuery.isNotEmpty
                                            ? 'No evidences matching "$_searchQuery"'
                                            : 'No uploaded evidences found in this filter'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Submit photo proofs from the task page or upload screen.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _isGrid
                            ? _buildGridView(filtered)
                            : _buildListView(filtered),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, {Color? color}) {
    final isSelected = _filter == key;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _filter = key),
      selectedColor: color?.withValues(alpha: 0.2) ?? Colors.indigo.shade100,
      labelStyle: TextStyle(
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 12,
        color: isSelected ? (color ?? Colors.indigo.shade900) : Colors.black87,
      ),
      side: BorderSide(
        color: isSelected ? (color ?? Colors.indigo) : Colors.grey.shade300,
      ),
    );
  }

  Widget _buildGridView(List<ActivitySubmission> items) {
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.76,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemCount: items.length,
      itemBuilder: (ctx, idx) {
        final sub = items[idx];
        final imgUrl = sub.fullImageUrl(_baseUrl);
        final statusColor = _getStatusColor(sub.approvalStatus);

        return Card(
          elevation: 2,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: statusColor.withValues(alpha: 0.4), width: 1.5),
          ),
          child: InkWell(
            onTap: () => _showImageDetailModal(sub),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Image Box
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      imgUrl != null
                          ? Image.network(
                              imgUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) => Container(
                                color: Colors.grey.shade200,
                                child: const Icon(Icons.broken_image, color: Colors.grey),
                              ),
                              loadingBuilder: (c, child, progress) =>
                                  progress == null ? child : Container(color: Colors.grey.shade100),
                            )
                          : Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.photo_outlined, color: Colors.grey),
                            ),

                      // Status Badge Tag
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusColor,
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(_getStatusIcon(sub.approvalStatus), size: 12, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                sub.displayStatus,
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Info Footer
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sub.assignmentTitle ?? 'Assignment #${sub.assignmentId}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _formatTimestamp(sub.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: Colors.black54),
                      ),
                      if (sub.remark != null && sub.remark!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          sub.remark!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10, color: Colors.indigo.shade800, fontStyle: FontStyle.italic),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildListView(List<ActivitySubmission> items) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (ctx, idx) {
        final sub = items[idx];
        final imgUrl = sub.fullImageUrl(_baseUrl);
        final statusColor = _getStatusColor(sub.approvalStatus);

        return Card(
          elevation: 1.5,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 60,
                height: 60,
                child: imgUrl != null
                    ? Image.network(
                        imgUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (c, e, s) => Container(
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.broken_image, color: Colors.grey, size: 24),
                        ),
                      )
                    : Container(
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.photo_outlined, color: Colors.grey, size: 24),
                      ),
              ),
            ),
            title: Text(
              sub.assignmentTitle ?? 'Assignment #${sub.assignmentId}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 2),
                Text(
                  _formatTimestamp(sub.createdAt),
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                if (sub.remark != null && sub.remark!.isNotEmpty)
                  Text(
                    sub.remark!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.indigo.shade800),
                  ),
              ],
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: statusColor),
              ),
              child: Text(
                sub.displayStatus,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
              ),
            ),
            onTap: () => _showImageDetailModal(sub),
          ),
        );
      },
    );
  }
}
