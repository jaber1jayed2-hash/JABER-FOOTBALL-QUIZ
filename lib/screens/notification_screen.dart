
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationScreen extends StatefulWidget {
  final ValueChanged<int>? onUnreadCountChanged;

  const NotificationScreen({
    super.key,
    this.onUnreadCountChanged,
  });

  @override
  State<NotificationScreen> createState() =>
      _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static const Color green = Color(0xFF27D66B);
  static const Color background = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);

  final SupabaseClient db = Supabase.instance.client;

  List<Map<String, dynamic>> notifications = [];

  bool isLoading = true;
  bool isRefreshing = false;
  String? errorMessage;

  int get unreadCount =>
      notifications.where((item) => item['is_read'] == false).length;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  void _notifyUnreadCount() {
    widget.onUnreadCountChanged?.call(unreadCount);
  }

  Future<void> _loadNotifications({bool refresh = false}) async {
    final user = db.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        isRefreshing = false;
        errorMessage = 'নোটিফিকেশন দেখতে Login করুন।';
        notifications = [];
      });

      _notifyUnreadCount();
      return;
    }

    if (mounted) {
      setState(() {
        if (refresh) {
          isRefreshing = true;
        } else {
          isLoading = true;
        }

        errorMessage = null;
      });
    }

    try {
      final response = await db
          .from('notification_recipients')
          .select(
            'id,is_read,created_at,'
            'notifications!inner(id,title,message,target_type,created_at)',
          )
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      final List<Map<String, dynamic>> loaded = [];

      for (final row in response) {
        final notificationData = row['notifications'];

        if (notificationData == null) continue;

        final notification = notificationData is Map
            ? Map<String, dynamic>.from(notificationData)
            : <String, dynamic>{};

        loaded.add({
          'recipient_id': row['id'],
          'is_read': row['is_read'] == true,
          'title': notification['title'] ?? 'Notification',
          'message': notification['message'] ?? '',
          'type': notification['target_type'] ?? 'all',
          'date': row['created_at'],
        });
      }

      if (!mounted) return;

      setState(() {
        notifications = loaded;
        isLoading = false;
        isRefreshing = false;
        errorMessage = null;
      });

      _notifyUnreadCount();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        isRefreshing = false;
        errorMessage = 'Notification Load Error: $error';
      });

      _notifyUnreadCount();
    }
  }

  Future<void> _markAsRead(int index) async {
    if (index < 0 || index >= notifications.length) return;
    if (notifications[index]['is_read'] == true) return;

    final recipientId = notifications[index]['recipient_id'];

    try {
      await db
          .from('notification_recipients')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', recipientId);

      if (!mounted) return;

      setState(() {
        notifications[index]['is_read'] = true;
      });

      _notifyUnreadCount();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Read Status Update Error: $error'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  Future<void> _markAllAsRead() async {
    final user = db.auth.currentUser;

    if (user == null || unreadCount == 0) return;

    try {
      await db
          .from('notification_recipients')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('user_id', user.id)
          .eq('is_read', false);

      if (!mounted) return;

      setState(() {
        for (final item in notifications) {
          item['is_read'] = true;
        }
      });

      _notifyUnreadCount();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সব Notification Read করা হয়েছে।'),
          backgroundColor: green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update Error: $error'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  String _dateText(dynamic value) {
    if (value == null) return 'তারিখ নেই';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'তারিখ নেই';

    return date.toLocal().toString().substring(0, 16);
  }

  IconData _notificationIcon(String type) {
    if (type == 'tournament') {
      return Icons.emoji_events_rounded;
    }

    if (type == 'user') {
      return Icons.person_rounded;
    }

    return Icons.notifications_active_rounded;
  }

  String _typeLabel(String type) {
    if (type == 'tournament') return 'TOURNAMENT';
    if (type == 'user') return 'PERSONAL';
    return 'GENERAL';
  }

  void _openNotification(int index) async {
    await _markAsRead(index);

    if (!mounted) return;

    final item = notifications[index];

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Icon(
                    _notificationIcon(item['type'].toString()),
                    color: green,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  item['title'].toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _typeLabel(item['type'].toString()),
                  style: const TextStyle(
                    color: green,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  item['message'].toString(),
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  _dateText(item['date']),
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _refresh() async {
    await _loadNotifications(refresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        title: const Text(
          'NOTIFICATIONS',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          if (unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text(
                'সব Read করুন',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          IconButton(
            onPressed: isRefreshing ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded, color: green),
          ),
        ],
      ),
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: green),
      );
    }

    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Colors.redAccent,
                size: 55,
              ),
              const SizedBox(height: 15),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _refresh,
                child: const Text('আবার চেষ্টা করুন'),
              ),
            ],
          ),
        ),
      );
    }

    if (notifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        color: green,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.65,
              child: _emptyState(),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      color: green,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: green.withOpacity(0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_rounded,
                    color: green,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'আপনার নোটিফিকেশন',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$unreadCount UNREAD',
                      style: const TextStyle(
                        color: green,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final item = notifications[index];
                final isRead = item['is_read'] == true;

                return _notificationCard(
                  item: item,
                  isRead: isRead,
                  onTap: () => _openNotification(index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _notificationCard({
    required Map<String, dynamic> item,
    required bool isRead,
    required VoidCallback onTap,
  }) {
    final type = item['type'].toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: isRead
              ? Colors.white10
              : green.withOpacity(0.55),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: green.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _notificationIcon(type),
                  color: green,
                  size: 24,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item['title'].toString(),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: isRead
                                  ? FontWeight.w600
                                  : FontWeight.w900,
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: green,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item['message'].toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Text(
                          _typeLabel(type),
                          style: const TextStyle(
                            color: green,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _dateText(item['date']),
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white38,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(
            Icons.notifications_off_outlined,
            color: green,
            size: 75,
          ),
          SizedBox(height: 18),
          Text(
            'NO NOTIFICATIONS',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'নতুন নোটিফিকেশন এখানে দেখা যাবে।',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
