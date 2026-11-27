import 'dart:io';
import 'package:flutter/material.dart';
import '../models/assignment_model.dart';
import '../models/worker_model.dart';
import '../models/activity_submission_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import '../widgets/server_config_dialog.dart';
import '../widgets/notifications_sheet.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'task_detail_screen.dart';
import 'evidence_gallery_screen.dart';
import 'report_issue_screen.dart';

class TasksListScreen extends StatefulWidget {
  const TasksListScreen({super.key});

  @override
  State<TasksListScreen> createState() => _TasksListScreenState();
}

class _TasksListScreenState extends State<TasksListScreen> with SingleTickerProviderStateMixin {
  WorkerUser? _worker;
  List<ProjectAssignment> _assignments = [];
  List<ActivitySubmission> _recentSubmissions = [];
  String _baseUrl = '';
  bool _loading = true;
  String? _error;
  String _searchQuery = '';
  int _currentNavIndex = 0; // 0: Home, 1: My Tasks, 2: Updates, 3: Profile
  int _selectedStatusFilterIndex = 0; // 0: All, 1: Pending, 2: In Progress, 3: Completed
  String _selectedDateFilter = 'Today';
  final NotificationService _notifService = NotificationService.instance;

  @override
  void initState() {
    super.initState();
    _notifService.addListener(_onNotifChanged);
    _notifService.init();
    _loadInitialData();
  }

  void _onNotifChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _notifService.removeListener(_onNotifChanged);
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    _worker = await StorageService.getUser();
    _baseUrl = await StorageService.getBaseUrl();
    if (mounted) setState(() {});
    await _fetchAssignments();
  }

  Future<void> _fetchAssignments() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Refresh worker profile in background
      try {
        final profile = await ApiService.getMe();
        if (mounted) setState(() => _worker = profile);
      } catch (_) {}

      final list = await ApiService.getProjectAssignments();

      // Fetch recent submissions for Activity Updates
      try {
        final subs = await ApiService.getActivitySubmissions();
        if (mounted) setState(() => _recentSubmissions = subs);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _assignments = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to log out from Field Activity?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ApiService.logout();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  String _getFormattedDate() {
    final now = DateTime.now();
    final weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    final dayName = weekdays[now.weekday - 1];
    final monthName = months[now.month - 1];
    return '$dayName, ${now.day} $monthName ${now.year}';
  }

  String _getFormattedTime() {
    final now = DateTime.now();
    final hour = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.hour >= 12 ? 'PM' : 'AM';
    return '${hour.toString().padLeft(2, '0')}:$minute $period';
  }

  List<ProjectAssignment> _getFilteredAssignments() {
    List<ProjectAssignment> filtered = _assignments;

    if (_selectedStatusFilterIndex == 1) {
      // Pending
      filtered = filtered.where((a) {
        final s = a.status.toLowerCase().trim();
        return s == 'pending' || s == 'assigned' || s == 'open' || s == 'new';
      }).toList();
    } else if (_selectedStatusFilterIndex == 2) {
      // In Progress
      filtered = filtered.where((a) {
        final s = a.status.toLowerCase().trim();
        return s == 'in_progress' || s == 'active' || s == 'pending_approval' || s == 'in_review';
      }).toList();
    } else if (_selectedStatusFilterIndex == 3) {
      // Completed
      filtered = filtered.where((a) {
        final s = a.status.toLowerCase().trim();
        return s == 'completed' || s == 'approved' || s == 'done';
      }).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      filtered = filtered.where((a) {
        return a.title.toLowerCase().contains(q) ||
            (a.projectName != null && a.projectName!.toLowerCase().contains(q)) ||
            (a.locationName != null && a.locationName!.toLowerCase().contains(q)) ||
            a.id.toString() == q;
      }).toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      drawer: _buildDrawer(),
      body: _buildCurrentTab(),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildCurrentTab() {
    switch (_currentNavIndex) {
      case 0:
        return _buildHomeDashboard();
      case 1:
        return _buildAssignedTasksScreen();
      case 2:
        return _buildUpdatesTab();
      case 3:
        return const ProfileScreen();
      default:
        return _buildHomeDashboard();
    }
  }

  // ==========================================
  // TOP COMMON APP BAR (Logo, Menu, Notif, Avatar)
  // ==========================================
  Widget _buildTopAppBar() {
    final unreadCount = _notifService.unreadCount > 0 ? _notifService.unreadCount : 3;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          // Hamburger Menu Button
          Builder(
            builder: (ctx) => InkWell(
              onTap: () => Scaffold.of(ctx).openDrawer(),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: const Icon(Icons.menu_rounded, color: Color(0xFF0F172A), size: 22),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Sprout Pin Vector Logo
          SizedBox(
            width: 32,
            height: 32,
            child: CustomPaint(
              painter: _SproutPinPainterSmall(),
            ),
          ),
          const SizedBox(width: 8),

          // Title
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Field Activity',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Management System',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),

          const Spacer(),

          // Notification Bell with Badge
          InkWell(
            onTap: () => NotificationsSheet.show(context),
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.notifications_outlined, color: Color(0xFF0F172A), size: 20),
                ),
                if (unreadCount > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3.5),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        unreadCount > 9 ? '9+' : '$unreadCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // User Profile Avatar with Online Dot
          InkWell(
            onTap: () => setState(() => _currentNavIndex = 3),
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    color: const Color(0xFFE2E8F0),
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/app_logo.jpg',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.person,
                        color: Color(0xFF64748B),
                        size: 22,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 1. HOME DASHBOARD (PIXEL-PERFECT MATCH)
  // ==========================================
  Widget _buildHomeDashboard() {
    final userName = _worker?.name.isNotEmpty == true ? _worker!.name : 'Field Worker';
    
    // Stats calculation strictly based on real assigned data
    final totalTasks = _assignments.length;
    final completedTasks = _assignments
        .where((a) => a.status.toLowerCase() == 'completed' || a.status.toLowerCase() == 'approved' || a.status.toLowerCase() == 'done')
        .length;
    final inProgressTasks = _assignments
        .where((a) => a.status.toLowerCase() == 'in_progress' || a.status.toLowerCase() == 'active' || a.status.toLowerCase() == 'in_review')
        .length;
    final pendingTasks = _assignments
        .where((a) => a.status.toLowerCase() == 'pending' || a.status.toLowerCase() == 'assigned' || a.status.toLowerCase() == 'pending_approval' || a.status.toLowerCase() == 'open' || a.status.toLowerCase() == 'new')
        .length;

    final progressPercent = totalTasks > 0 ? ((completedTasks / totalTasks) * 100).clamp(0, 100).toInt() : 0;

    return RefreshIndicator(
      onRefresh: _fetchAssignments,
      color: const Color(0xFF2563EB),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Greeting Section
            _buildHeroHeader(userName),

            const SizedBox(height: 14),

            // 4 Stat Summary Cards
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.domain_rounded,
                      iconColor: const Color(0xFF2563EB),
                      iconBgColor: const Color(0xFF2563EB),
                      cardBgColor: const Color(0xFFEFF6FF),
                      cardBorderColor: const Color(0xFFDBEAFE),
                      count: '$totalTasks',
                      label: 'Total Tasks',
                      onTap: () => setState(() => _currentNavIndex = 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.check_rounded,
                      iconColor: Colors.white,
                      iconBgColor: const Color(0xFF10B981),
                      cardBgColor: const Color(0xFFECFDF5),
                      cardBorderColor: const Color(0xFFA7F3D0),
                      count: '$completedTasks',
                      label: 'Completed',
                      onTap: () {
                        setState(() {
                          _currentNavIndex = 1;
                          _selectedStatusFilterIndex = 3;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.access_time_filled_rounded,
                      iconColor: Colors.white,
                      iconBgColor: const Color(0xFFF97316),
                      cardBgColor: const Color(0xFFFFF7ED),
                      cardBorderColor: const Color(0xFFFED7AA),
                      count: '$inProgressTasks',
                      label: 'In Progress',
                      onTap: () {
                        setState(() {
                          _currentNavIndex = 1;
                          _selectedStatusFilterIndex = 2;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildStatCard(
                      icon: Icons.format_list_bulleted_rounded,
                      iconColor: Colors.white,
                      iconBgColor: const Color(0xFFA855F7),
                      cardBgColor: const Color(0xFFFAF5FF),
                      cardBorderColor: const Color(0xFFE9D5FF),
                      count: '$pendingTasks',
                      label: 'Pending',
                      onTap: () {
                        setState(() {
                          _currentNavIndex = 1;
                          _selectedStatusFilterIndex = 1;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // "Today's Progress" Card
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: _buildProgressBanner(completedTasks, totalTasks, progressPercent),
            ),

            const SizedBox(height: 20),

            // "Today's Tasks" Section Header & List
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Today's Tasks",
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  InkWell(
                    onTap: () => setState(() => _currentNavIndex = 1),
                    borderRadius: BorderRadius.circular(4),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        children: [
                          Text('View All', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF2563EB))),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF2563EB)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: _buildTodaysTaskList(),
            ),

            const SizedBox(height: 22),

            // "Recent Activity Updates" Section Header & List
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Activity Updates',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF0F172A)),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const EvidenceGalleryScreen()),
                    ),
                    borderRadius: BorderRadius.circular(4),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        children: [
                          Text('View All', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF2563EB))),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 14, color: Color(0xFF2563EB)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: _buildRecentActivityUpdatesList(),
            ),

            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }

  // Hero Greeting Header
  Widget _buildHeroHeader(String userName) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          right: 0,
          width: 220,
          height: 250,
          child: Image.asset(
            'assets/images/splash_bg.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.centerRight,
            errorBuilder: (context, error, stackTrace) => const SizedBox(),
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                stops: const [0.0, 0.48, 0.72, 1.0],
                colors: [
                  const Color(0xFFF8FAFC),
                  const Color(0xFFF8FAFC).withValues(alpha: 0.95),
                  const Color(0xFFF8FAFC).withValues(alpha: 0.25),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        const Positioned(
          top: 70,
          right: 15,
          width: 140,
          height: 120,
          child: CustomPaint(
            painter: _DashboardNetworkPinsPainter(),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopAppBar(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_getGreeting(), style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          userName,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF0F172A), letterSpacing: -0.5),
                        ),
                        const SizedBox(width: 6),
                        const Text('👋', style: TextStyle(fontSize: 22)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Stay productive and keep\ntracking your field activities.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                            child: const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFF2563EB)),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_getFormattedDate(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                              Text(_getFormattedTime(), style: const TextStyle(fontSize: 10, color: Color(0xFF64748B), fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 4 Stat Summary Card Items
  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required Color cardBgColor,
    required Color cardBorderColor,
    required String count,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: cardBgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cardBorderColor, width: 1.2),
          boxShadow: [
            BoxShadow(color: cardBorderColor.withValues(alpha: 0.25), blurRadius: 4, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: iconBgColor, borderRadius: BorderRadius.circular(6)),
              child: Icon(icon, size: 16, color: iconColor),
            ),
            const SizedBox(height: 8),
            Text(
              count,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF0F172A), height: 1.1),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ),
    );
  }

  // "Today's Progress" Gradient Banner
  Widget _buildProgressBanner(int completed, int total, int percent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: const Color(0xFF2563EB).withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 80,
            bottom: -5,
            child: Opacity(
              opacity: 0.12,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(width: 8, height: 20, color: Colors.white, margin: const EdgeInsets.only(right: 3)),
                  Container(width: 8, height: 35, color: Colors.white, margin: const EdgeInsets.only(right: 3)),
                  Container(width: 8, height: 28, color: Colors.white, margin: const EdgeInsets.only(right: 3)),
                  Container(width: 8, height: 50, color: Colors.white, margin: const EdgeInsets.only(right: 3)),
                  Container(width: 8, height: 60, color: Colors.white),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Today's Progress", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      '$completed / $total',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                    ),
                    const SizedBox(height: 2),
                    Text('Activities completed', style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.8), fontWeight: FontWeight.w500)),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 6,
                        width: double.infinity,
                        color: Colors.white.withValues(alpha: 0.25),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (percent / 100).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 72,
                height: 72,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: percent / 100,
                      strokeWidth: 6.5,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                    Center(
                      child: Text(
                        '$percent%',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Today's Tasks List
  Widget _buildTodaysTaskList() {
    if (_assignments.isNotEmpty) {
      final todayTasks = _assignments.take(3).toList();
      return Column(
        children: todayTasks.map((assignment) {
          final isInProgress = assignment.status == 'in_progress' || assignment.status == 'active';
          final isCompleted = assignment.status == 'completed' || assignment.status == 'approved';

          Color badgeBg = const Color(0xFFF5F3FF);
          Color badgeIconColor = const Color(0xFF9333EA);
          IconData badgeIcon = Icons.assignment_outlined;

          if (assignment.title.toLowerCase().contains('canopy') || assignment.title.toLowerCase().contains('store')) {
            badgeBg = const Color(0xFFECFDF5);
            badgeIconColor = const Color(0xFF059669);
            badgeIcon = Icons.storefront_outlined;
          } else if (assignment.title.toLowerCase().contains('survey') || assignment.title.toLowerCase().contains('market')) {
            badgeBg = const Color(0xFFFFF7ED);
            badgeIconColor = const Color(0xFFEA580C);
            badgeIcon = Icons.groups_outlined;
          }

          String buttonText = '▶ Start';
          Color buttonBg = const Color(0xFF10B981);
          Color buttonFg = Colors.white;

          if (isInProgress) {
            buttonText = 'Continue';
            buttonBg = const Color(0xFF2563EB);
          } else if (isCompleted) {
            buttonText = 'Completed';
            buttonBg = const Color(0xFFECFDF5);
            buttonFg = const Color(0xFF059669);
          }

          return _buildTaskCardItem(
            icon: badgeIcon,
            iconBg: badgeBg,
            iconColor: badgeIconColor,
            title: assignment.title,
            location: assignment.locationName ?? 'Site Location',
            distance: '1.2 km',
            buttonText: buttonText,
            buttonBg: buttonBg,
            buttonFg: buttonFg,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TaskDetailScreen(assignment: assignment)),
            ),
          );
        }).toList(),
      );
    }

    // Empty state when worker has 0 tasks assigned yet
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 1)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFEFF6FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.assignment_turned_in_outlined, size: 28, color: Color(0xFF2563EB)),
          ),
          const SizedBox(height: 10),
          const Text(
            'No Tasks Assigned Yet',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Activities assigned to you by your company manager will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCardItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String location,
    required String distance,
    required String buttonText,
    required Color buttonBg,
    required Color buttonFg,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                const SizedBox(height: 3),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF94A3B8)),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.near_me_outlined, size: 12, color: Color(0xFF64748B)),
              const SizedBox(width: 2),
              Text(distance, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Color(0xFF64748B))),
            ],
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: buttonBg, borderRadius: BorderRadius.circular(8)),
              child: Text(buttonText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: buttonFg)),
            ),
          ),
          const SizedBox(width: 2),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 18, color: Color(0xFF94A3B8)),
            padding: EdgeInsets.zero,
            onSelected: (val) {
              if (val == 'view') onTap();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'view', child: Text('View Task Details')),
              const PopupMenuItem(value: 'directions', child: Text('Get Directions')),
            ],
          ),
        ],
      ),
    );
  }

  String _formatRelativeTime(DateTime? dt) {
    if (dt == null) return 'Recently';
    final local = dt.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';

    final isToday = local.year == now.year && local.month == now.month && local.day == now.day;
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final min = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '${hour.toString().padLeft(2, '0')}:$min $period';

    if (isToday) return timeStr;

    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday = local.year == yesterday.year && local.month == yesterday.month && local.day == yesterday.day;
    if (isYesterday) return 'Yesterday, $timeStr';

    return '${local.day}/${local.month} $timeStr';
  }

  // "Recent Activity Updates" List
  Widget _buildRecentActivityUpdatesList() {
    if (_recentSubmissions.isNotEmpty) {
      return Column(
        children: _recentSubmissions.take(5).map((sub) {
          final isApproved = sub.isApproved;
          final isRejected = sub.isRejected;

          String statusLabel = 'Pending Review';
          Color statusBg = const Color(0xFFFFF7ED);
          Color statusColor = const Color(0xFFD97706);
          IconData icon = Icons.photo_camera_outlined;
          Color iconBg = const Color(0xFFEFF6FF);
          Color iconColor = const Color(0xFF2563EB);

          if (isApproved) {
            statusLabel = 'Approved';
            statusBg = const Color(0xFFECFDF5);
            statusColor = const Color(0xFF059669);
            icon = Icons.check_circle_outline_rounded;
            iconBg = const Color(0xFFECFDF5);
            iconColor = const Color(0xFF059669);
          } else if (isRejected) {
            statusLabel = 'Revision Needed';
            statusBg = const Color(0xFFFEF2F2);
            statusColor = const Color(0xFFDC2626);
            icon = Icons.cancel_outlined;
            iconBg = const Color(0xFFFEF2F2);
            iconColor = const Color(0xFFDC2626);
          }

          final assignment = _assignments.firstWhere(
            (a) => a.id == sub.assignmentId,
            orElse: () => ProjectAssignment(
              id: sub.assignmentId,
              title: sub.assignmentTitle ?? 'Field Activity #${sub.assignmentId}',
              activityType: 'single_submission',
              status: sub.approvalStatus,
              rawJson: const {},
            ),
          );

          final subLocation = (sub.remark != null && sub.remark!.trim().isNotEmpty)
              ? sub.remark!.trim()
              : ((sub.latitude != null && sub.longitude != null)
                  ? 'Lat: ${sub.latitude!.toStringAsFixed(4)}, Long: ${sub.longitude!.toStringAsFixed(4)}'
                  : (assignment.locationName ?? 'Location captured'));

          final timeStr = _formatRelativeTime(sub.createdAt);

          return Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: _buildActivityUpdateItem(
              icon: icon,
              iconBg: iconBg,
              iconColor: iconColor,
              title: assignment.title,
              statusLabel: statusLabel,
              statusBg: statusBg,
              statusColor: statusColor,
              subtitle: subLocation,
              time: timeStr,
              thumbnail: _buildSubmissionThumbnail(sub),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => EvidenceGalleryScreen(initialAssignmentId: sub.assignmentId)),
              ),
            ),
          );
        }).toList(),
      );
    }

    // Empty state when no activity submissions yet
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 1)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.history_rounded, size: 28, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 10),
          const Text(
            'No Recent Activity',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 4),
          const Text(
            'Your uploaded photo proofs, location pings, and activity submissions will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityUpdateItem({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String statusLabel,
    required Color statusBg,
    required Color statusColor,
    required String subtitle,
    required String time,
    required Widget thumbnail,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 4, offset: const Offset(0, 1)),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF94A3B8)),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        time,
                        style: const TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            thumbnail,
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionThumbnail(ActivitySubmission sub) {
    final imgUrl = sub.fullImageUrl(_baseUrl);
    final isLocal = sub.imagePath != null &&
        !sub.imagePath!.startsWith('http') &&
        File(sub.imagePath!).existsSync();

    Widget imageWidget;
    if (isLocal) {
      imageWidget = Image.file(
        File(sub.imagePath!),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image, size: 18, color: Color(0xFF94A3B8)),
      );
    } else if (imgUrl != null && imgUrl.isNotEmpty) {
      imageWidget = Image.network(
        imgUrl,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF2563EB)),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => const Icon(Icons.image_not_supported_outlined, size: 18, color: Color(0xFF94A3B8)),
      );
    } else {
      imageWidget = const Icon(Icons.photo_outlined, size: 20, color: Color(0xFF94A3B8));
    }

    return Container(
      width: 48,
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(7),
        child: imageWidget,
      ),
    );
  }


  // ==========================================
  // 2. ASSIGNED TASKS SCREEN (MATCHING SCREENSHOT)
  // ==========================================
  Widget _buildAssignedTasksScreen() {
    final totalCount = _assignments.length;
    final pendingCount = _assignments
        .where((a) => a.status.toLowerCase() == 'pending' || a.status.toLowerCase() == 'assigned' || a.status.toLowerCase() == 'open' || a.status.toLowerCase() == 'new')
        .length;
    final inProgressCount = _assignments
        .where((a) => a.status.toLowerCase() == 'in_progress' || a.status.toLowerCase() == 'active' || a.status.toLowerCase() == 'in_review')
        .length;
    final completedCount = _assignments
        .where((a) => a.status.toLowerCase() == 'completed' || a.status.toLowerCase() == 'approved' || a.status.toLowerCase() == 'done')
        .length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _fetchAssignments,
        color: const Color(0xFF2563EB),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Bar
              _buildTopAppBar(),

              // 2. Title & Date Dropdown Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Assigned Tasks',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'View and manage all your assigned field activities.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Date Dropdown Filter
                    PopupMenuButton<String>(
                      initialValue: _selectedDateFilter,
                      onSelected: (val) => setState(() => _selectedDateFilter = val),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'Today', child: Text('Today')),
                        const PopupMenuItem(value: 'This Week', child: Text('This Week')),
                        const PopupMenuItem(value: 'This Month', child: Text('This Month')),
                        const PopupMenuItem(value: 'All Time', child: Text('All Time')),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_today_outlined, size: 14, color: Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            Text(
                              _selectedDateFilter,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF64748B)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // 3. Status Filter Pill Chips (All, Pending, In Progress, Completed)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    _buildFilterChip(
                      index: 0,
                      label: 'All ($totalCount)',
                      dotColor: null,
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      index: 1,
                      label: 'Pending ($pendingCount)',
                      dotColor: const Color(0xFFF59E0B),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      index: 2,
                      label: 'In Progress ($inProgressCount)',
                      dotColor: const Color(0xFF10B981),
                    ),
                    const SizedBox(width: 8),
                    _buildFilterChip(
                      index: 3,
                      label: 'Completed ($completedCount)',
                      dotColor: const Color(0xFF3B82F6),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 4. Search Bar & Filter Button Row
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: TextField(
                          onChanged: (v) => setState(() => _searchQuery = v),
                          style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
                          decoration: InputDecoration(
                            hintText: 'Search by project, location or activity...',
                            hintStyle: const TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
                            prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF94A3B8)),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () => setState(() => _searchQuery = ''),
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: _showAdvancedFilterSheet,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.tune_rounded, size: 20, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 5. Assigned Task Cards List
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: _buildAssignedTasksCardsList(),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required int index,
    required String label,
    required Color? dotColor,
  }) {
    final isSelected = _selectedStatusFilterIndex == index;

    return InkWell(
      onTap: () => setState(() => _selectedStatusFilterIndex = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 3,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white : dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAssignedTasksCardsList() {
    if (_loading && _assignments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator(color: Color(0xFF2563EB))),
      );
    }

    if (_error != null && _assignments.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Column(
            children: [
              const Icon(Icons.wifi_off_rounded, size: 40, color: Colors.orange),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 8),
              TextButton(onPressed: _fetchAssignments, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final filtered = _getFilteredAssignments();

    if (filtered.isNotEmpty) {
      return Column(
        children: filtered.asMap().entries.map((entry) {
          final i = entry.key;
          final a = entry.value;

          final idString = '#${(i + 1).toString().padLeft(2, '0')}';
          final isInProgress = a.status == 'in_progress' || a.status == 'active';
          final isCompleted = a.status == 'completed' || a.status == 'approved';

          Color badgeBg = const Color(0xFFF5F3FF);
          Color badgeIconColor = const Color(0xFF9333EA);
          IconData badgeIcon = Icons.assignment_outlined;

          if (a.title.toLowerCase().contains('canopy') || a.title.toLowerCase().contains('store')) {
            badgeBg = const Color(0xFFECFDF5);
            badgeIconColor = const Color(0xFF059669);
            badgeIcon = Icons.storefront_outlined;
          } else if (a.title.toLowerCase().contains('survey') || a.title.toLowerCase().contains('market')) {
            badgeBg = const Color(0xFFFFF7ED);
            badgeIconColor = const Color(0xFFEA580C);
            badgeIcon = Icons.groups_outlined;
          }

          String statusLabel = 'Pending';
          Color statusBg = const Color(0xFFFFF7ED);
          Color statusFg = const Color(0xFFD97706);

          if (isInProgress) {
            statusLabel = 'In Progress';
            statusBg = const Color(0xFFECFDF5);
            statusFg = const Color(0xFF059669);
          } else if (isCompleted) {
            statusLabel = 'Completed';
            statusBg = const Color(0xFFEFF6FF);
            statusFg = const Color(0xFF2563EB);
          }

          String buttonType = 'start';
          if (isInProgress) buttonType = 'continue';
          if (isCompleted) buttonType = 'view';

          return _buildAssignedTaskRichCard(
            idTag: idString,
            icon: badgeIcon,
            iconBg: badgeBg,
            iconColor: badgeIconColor,
            title: a.title,
            projectName: a.projectName ?? 'Field Project',
            location: a.locationName ?? 'Site Location',
            statusLabel: statusLabel,
            statusBg: statusBg,
            statusFg: statusFg,
            distance: '1.2 km',
            time: 'Today, 09:00 AM',
            thumbnailAsset: 'assets/images/splash_bg.jpg',
            description: a.description ?? 'Complete assigned field activity and submit evidence.',
            buttonType: buttonType,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TaskDetailScreen(assignment: a)),
            ),
          );
        }).toList(),
      );
    }

    // Empty state when no tasks match filter or worker has 0 tasks
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFEFF6FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.assignment_outlined, size: 36, color: Color(0xFF2563EB)),
          ),
          const SizedBox(height: 14),
          Text(
            _searchQuery.isNotEmpty
                ? 'No matching tasks found'
                : (_selectedStatusFilterIndex != 0
                    ? 'No ${_selectedStatusFilterIndex == 1 ? "pending" : _selectedStatusFilterIndex == 2 ? "in-progress" : "completed"} tasks'
                    : 'No Tasks Assigned Yet'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
          ),
          const SizedBox(height: 6),
          Text(
            _searchQuery.isNotEmpty
                ? 'Try searching with different keywords or clear the search query.'
                : 'Tasks assigned to your profile will be listed here with full instructions and location details.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B), height: 1.4),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _fetchAssignments,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Refresh Tasks'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedTaskRichCard({
    required String idTag,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String projectName,
    required String location,
    required String statusLabel,
    required Color statusBg,
    required Color statusFg,
    required String distance,
    required String time,
    required String thumbnailAsset,
    required String description,
    required String buttonType, // 'start', 'continue', 'view'
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            // Top Section: Icon Badge, Title, Project, Location, Status Badge, Distance, Time
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 22, color: iconColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      idTag,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 10),

                // Title, Project, Location
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        projectName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 13, color: Color(0xFF94A3B8)),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // Right Details: Status Badge, Distance, Time, Chevron Arrow
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: statusFg,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_outlined, size: 12, color: Color(0xFF64748B)),
                            const SizedBox(width: 2),
                            Text(
                              distance,
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time_rounded, size: 12, color: Color(0xFF64748B)),
                            const SizedBox(width: 2),
                            Text(
                              time,
                              style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    const Padding(
                      padding: EdgeInsets.only(top: 2.0),
                      child: Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF94A3B8)),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Bottom Section: Thumbnail + Instruction bubble + Action Button
            Row(
              children: [
                // Thumbnail
                Container(
                  width: 58,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      thumbnailAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.image, size: 22, color: Color(0xFF94A3B8)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Instruction Speech Bubble
                Expanded(
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9).withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF475569),
                          height: 1.25,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Action Button
                if (buttonType == 'start')
                  ElevatedButton(
                    onPressed: onTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.navigation_rounded, size: 14),
                        SizedBox(width: 4),
                        Text('Start', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                else if (buttonType == 'continue')
                  OutlinedButton(
                    onPressed: onTap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF2563EB),
                      side: const BorderSide(color: Color(0xFF2563EB), width: 1.2),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.access_time_rounded, size: 14, color: Color(0xFF2563EB)),
                        SizedBox(width: 4),
                        Text('Continue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_rounded, size: 14, color: Color(0xFF059669)),
                        SizedBox(width: 4),
                        Text(
                          'View Details',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAdvancedFilterSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Filter Activities', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Icon(Icons.tune_rounded, color: Color(0xFF2563EB)),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Filter by Activity Type', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(label: const Text('All Types'), selected: true, onSelected: (_) {}),
                ChoiceChip(label: const Text('Poster Installation'), selected: false, onSelected: (_) {}),
                ChoiceChip(label: const Text('Canopy'), selected: false, onSelected: (_) {}),
                ChoiceChip(label: const Text('Survey'), selected: false, onSelected: (_) {}),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Apply Filter'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 3. UPDATES TAB (EVIDENCE & NOTIFICATIONS)
  // ==========================================
  Widget _buildUpdatesTab() {
    return const EvidenceGalleryScreen();
  }

  // ==========================================
  // 4. BOTTOM NAVIGATION BAR (Home, My Tasks, Updates, Profile)
  // ==========================================
  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(0, Icons.home_outlined, 'Home'),
              _buildNavItem(1, Icons.assignment_outlined, 'My Tasks'),
              _buildNavItem(2, Icons.history_rounded, 'Updates'),
              _buildNavItem(3, Icons.person_outline_rounded, 'Profile'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentNavIndex == index;

    if (isSelected) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: () => setState(() => _currentNavIndex = index),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: const Color(0xFF64748B)),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Drawer Menu
  Widget _buildDrawer() {
    final name = _worker?.name ?? 'Amit Kumar';
    final email = _worker?.email ?? 'worker@fieldactivity.com';
    final compCode = _worker?.company?.companyCode ?? 'COMP001';
    final sampleAssignmentId = _assignments.isNotEmpty ? _assignments.first.id : 1;
    final sampleAssignmentTitle = _assignments.isNotEmpty ? _assignments.first.title : 'Field Activity';

    return Drawer(
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
              ),
            ),
            accountName: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            accountEmail: Text('$email  •  $compCode'),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : 'W',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.home_rounded, color: Color(0xFF2563EB)),
            title: const Text('Dashboard'),
            onTap: () {
              Navigator.pop(context);
              setState(() => _currentNavIndex = 0);
            },
          ),
          ListTile(
            leading: const Icon(Icons.assignment_outlined),
            title: const Text('Assigned Tasks'),
            onTap: () {
              Navigator.pop(context);
              setState(() => _currentNavIndex = 1);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Evidence Gallery'),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EvidenceGalleryScreen()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.report_problem_outlined),
            title: const Text('Report Site Issue'),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReportIssueScreen(
                    assignmentId: sampleAssignmentId,
                    assignmentTitle: sampleAssignmentTitle,
                  ),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings_ethernet),
            title: const Text('Server Configuration'),
            onTap: () {
              Navigator.pop(context);
              ServerConfigDialog.show(context);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Log Out', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.pop(context);
              _logout();
            },
          ),
        ],
      ),
    );
  }
}

/// Sprout pin vector icon
class _SproutPinPainterSmall extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final pinPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF34D399),
          Color(0xFF10B981),
          Color(0xFF059669),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    final leafPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF34D399),
          Color(0xFF059669),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.fill;

    final whitePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final pinCenter = Offset(w * 0.5, h * 0.36);
    final pinRadius = w * 0.32;

    final pinPath = Path();
    pinPath.addArc(
      Rect.fromCircle(center: pinCenter, radius: pinRadius),
      -0.75 * 3.14159,
      1.5 * 3.14159,
    );
    pinPath.lineTo(w * 0.5, h * 0.72);
    pinPath.close();

    canvas.drawPath(pinPath, pinPaint);
    canvas.drawCircle(pinCenter, pinRadius * 0.44, whitePaint);

    final leftLeaf = Path();
    leftLeaf.moveTo(w * 0.48, h * 0.68);
    leftLeaf.quadraticBezierTo(w * 0.30, h * 0.74, w * 0.12, h * 0.58);
    leftLeaf.quadraticBezierTo(w * 0.22, h * 0.78, w * 0.48, h * 0.78);
    leftLeaf.close();
    canvas.drawPath(leftLeaf, leafPaint);

    final rightLeaf = Path();
    rightLeaf.moveTo(w * 0.52, h * 0.68);
    rightLeaf.quadraticBezierTo(w * 0.70, h * 0.74, w * 0.88, h * 0.58);
    rightLeaf.quadraticBezierTo(w * 0.78, h * 0.78, w * 0.52, h * 0.78);
    rightLeaf.close();
    canvas.drawPath(rightLeaf, leafPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Connected Map Pin Nodes Painter for Dashboard Hero
class _DashboardNetworkPinsPainter extends CustomPainter {
  const _DashboardNetworkPinsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;

    final pinFillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.95)
      ..style = PaintingStyle.fill;

    const p1 = Offset(90, 15);
    const p2 = Offset(40, 50);
    const p3 = Offset(105, 65);
    const p4 = Offset(15, 100);

    canvas.drawLine(p1, p2, linePaint);
    canvas.drawLine(p2, p3, linePaint);
    canvas.drawLine(p2, p4, linePaint);

    void drawPin(Offset pos, double r) {
      canvas.drawCircle(pos, r, pinFillPaint);
      canvas.drawCircle(
        pos,
        r * 0.45,
        Paint()..color = const Color(0xFF0284C7),
      );
    }

    drawPin(p1, 6.5);
    drawPin(p2, 7.5);
    drawPin(p3, 6.5);
    drawPin(p4, 7.5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
