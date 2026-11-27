import 'package:flutter/material.dart';
import '../models/worker_model.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../widgets/server_config_dialog.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  WorkerUser? _user;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Try local storage first for instant load
      _user = await StorageService.getUser();
      if (_user != null) {
        setState(() {});
      }

      // Fetch fresh profile from /api/me
      final freshUser = await ApiService.getMe();
      if (mounted) {
        setState(() {
          _user = freshUser;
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

  Future<void> _logout({bool allDevices = false}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(allDevices ? 'Logout from All Devices' : 'Logout'),
        content: Text(
          allDevices
              ? 'Are you sure you want to revoke all active sessions?'
              : 'Are you sure you want to log out from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (allDevices) {
        await ApiService.logoutAll();
      } else {
        await ApiService.logout();
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Worker Profile'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh Profile',
            icon: const Icon(Icons.refresh),
            onPressed: _loadProfile,
          ),
        ],
      ),
      body: _loading && _user == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadProfile,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline, color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Profile Header Avatar
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade100,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.indigo, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          _user != null && _user!.name.isNotEmpty
                              ? _user!.name.trim().split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join()
                              : 'W',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _user?.name ?? 'Field Worker',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _user?.email ?? '',
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 8),

                    // Role & Status Badges
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Chip(
                          avatar: const Icon(Icons.badge_outlined, size: 16, color: Colors.indigo),
                          label: Text(
                            'Role: ${_user?.role.toUpperCase() ?? "WORKER"}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          backgroundColor: Colors.indigo.shade50,
                          side: BorderSide(color: Colors.indigo.shade200),
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          avatar: const Icon(Icons.check_circle_outline, size: 16, color: Colors.green),
                          label: Text(
                            _user?.status.toUpperCase() ?? 'ACTIVE',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                          backgroundColor: Colors.green.shade50,
                          side: BorderSide(color: Colors.green.shade200),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Info Card
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildInfoTile(
                              icon: Icons.phone_android,
                              title: 'Mobile',
                              value: _user?.mobile ?? 'Not specified',
                            ),
                            const Divider(),
                            _buildInfoTile(
                              icon: Icons.business,
                              title: 'Company Code',
                              value: _user?.company?.companyCode ?? 'N/A',
                            ),
                            const Divider(),
                            _buildInfoTile(
                              icon: Icons.corporate_fare,
                              title: 'Company Name',
                              value: _user?.company?.name ?? 'Assigned Company',
                            ),
                            const Divider(),
                            _buildInfoTile(
                              icon: Icons.fingerprint,
                              title: 'Worker ID',
                              value: '#${_user?.id ?? 0}',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Settings & Actions
                    ListTile(
                      leading: const Icon(Icons.dns_outlined, color: Colors.indigo),
                      title: const Text('Server Configuration'),
                      subtitle: const Text('Change backend URL & test network'),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      tileColor: Colors.grey.shade100,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      onTap: () => ServerConfigDialog.show(context),
                    ),
                    const SizedBox(height: 16),

                    // Logout buttons
                    OutlinedButton.icon(
                      onPressed: () => _logout(allDevices: false),
                      icon: const Icon(Icons.logout, color: Colors.red),
                      label: const Text('Log Out', style: TextStyle(color: Colors.red)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () => _logout(allDevices: true),
                      icon: const Icon(Icons.power_settings_new, color: Colors.grey),
                      label: const Text('Logout From All Devices', style: TextStyle(color: Colors.grey)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildInfoTile({required IconData icon, required String title, required String value}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.indigo),
          const SizedBox(width: 12),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Colors.black54)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ],
      ),
    );
  }
}
