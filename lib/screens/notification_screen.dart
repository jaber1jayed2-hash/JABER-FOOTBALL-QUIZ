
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
  static const Color background = Color(0xFF080D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color red = Color(0xFFF04444);

  final SupabaseClient db = Supabase.instance.client;

  List<Map<String, dynamic>> notifications = [];

  bool isLoading = true;
  bool isRefreshing = false;
  bool isMarkingAllRead = false;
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

    if (user == null || unreadCount == 0 || isMarkingAllRead) {
      return;
    }

    setState(() {
      isMarkingAllRead = true;
    });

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

        isMarkingAllRead = false;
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

      setState(() {
        isMarkingAllRead = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update Error: $error'),
          backgroundColor: Colors.red.shade800,
        ),
      );
    }
  }

  // 12-hour date and time format.
  // Example: 14 Dec 2026 · 01:00 PM
  String _dateText(dynamic value) {
    if (value == null) return 'তারিখ নেই';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'তারিখ নেই';

    final localDate = date.toLocal();

    const months = [
      'Jan', 'Feb', 'Mar', 'Apr',
      'May', 'Jun', 'Jul', 'Aug',
      'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final hour = localDate.hour % 12 == 0
        ? 12
        : localDate.hour % 12;

    final minute = localDate.minute.toString().padLeft(2, '0');

    final hourText = hour.toString().padLeft(2, '0');

    final period = localDate.hour >= 12 ? 'PM' : 'AM';

    return '${localDate.day} ${months[localDate.month - 1]} '
        '${localDate.year} · $hourText:$minute $period';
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

  Color _notificationIconColor(String type) {
    if (type == 'tournament') {
      return const Color(0xFFF4C84A);
    }

    if (type == 'user') {
      return const Color(0xFF54B8FF);
    }

    return green;
  }

  String _typeLabel(String type) {
    if (type == 'tournament') return 'TOURNAMENT';
    if (type == 'user') return 'PERSONAL';
    return 'GENERAL';
  }

  void _openNotification(int index) async {
    if (index < 0 || index >= notifications.length) return;

    await _markAsRead(index);

    if (!mounted) return;

    final item = Map<String, dynamic>.from(notifications[index]);

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Center(
                  child: Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: green.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      _notificationIcon(item['type'].toString()),
                      color: _notificationIconColor(
                        item['type'].toString(),
                      ),
                      size: 34,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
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
                    letterSpacing: 1,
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
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      color: Colors.white38,
                      size: 15,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _dateText(item['date']),
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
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
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'NOTIFICATIONS',
              style: TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'STAY UPDATED · NEVER MISS OUT',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 9,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: isRefreshing ? null : _refresh,
            tooltip: 'Refresh',
            icon: const Icon(
              Icons.refresh_rounded,
              color: green,
            ),
          ),
          const SizedBox(width: 5),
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

    return RefreshIndicator(
      onRefresh: _refresh,
      color: green,
      backgroundColor: surface,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _buildNotificationHeader(),
          ),
          if (notifications.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _emptyState(),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = notifications[index];
                    final isRead = item['is_read'] == true;

                    return _notificationCard(
                      item: item,
                      isRead: isRead,
                      onTap: () => _openNotification(index),
                    );
                  },
                  childCount: notifications.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotificationHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 18),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: green.withOpacity(0.20),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: green.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.notifications_active_rounded,
                    color: green,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 13),
                const Expanded(
                  child: Text(
                    'Your Notifications',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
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
          const SizedBox(height: 17),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'All Notifications',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (unreadCount > 0)
                TextButton(
                  onPressed:
                      isMarkingAllRead ? null : _markAllAsRead,
                  style: TextButton.styleFrom(
                    foregroundColor: green,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                    ),
                  ),
                  child: isMarkingAllRead
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            color: green,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'MARK ALL READ',
                          style: TextStyle(
                            color: green,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
            ],
          ),
          const SizedBox(height: 5),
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
    final iconColor = _notificationIconColor(type);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isRead
              ? Colors.white10
              : red.withOpacity(0.35),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _notificationIcon(type),
                    color: iconColor,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: isRead
                                    ? FontWeight.w600
                                    : FontWeight.w900,
                              ),
                            ),
                          ),
                          if (!isRead) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 9,
                              height: 9,
                              decoration: const BoxDecoration(
                                color: red,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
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
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          Text(
                            _typeLabel(type),
                            style: TextStyle(
                              color: iconColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              _dateText(item['date']),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'VIEW DETAILS  →',
                          style: TextStyle(
                            color: isRead
                                ? Colors.white38
                                : green,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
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
                letterSpacing: 1,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'নতুন নোটিফিকেশন এখানে দেখা যাবে।',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white54,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
