import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class ContactDeveloperScreen extends StatefulWidget {
  const ContactDeveloperScreen({super.key});

  @override
  State<ContactDeveloperScreen> createState() =>
      _ContactDeveloperScreenState();
}

class _ContactDeveloperScreenState extends State<ContactDeveloperScreen> {
  static const Color _background = Color(0xFF080D0B);
  static const Color _surface = Color(0xFF151D18);
  static const Color _green = Color(0xFF27D66B);
  static const Color _border = Color(0xFF294735);

  Map<String, dynamic> _profile = {};
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }

    try {
      final rows = await Supabase.instance.client
          .from('app_settings')
          .select('key, value')
          .inFilter('key', [
        'developer_photo_url',
        'developer_name',
        'developer_phone',
        'whatsapp_link',
        'developer_profile_content',
      ]);

      final values = <String, String>{};
      for (final row in rows) {
        values[row['key'].toString()] = row['value']?.toString() ?? '';
      }

      Map<String, dynamic> profile = {};
      final rawProfile = values['developer_profile_content'];
      if (rawProfile != null && rawProfile.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawProfile);
          if (decoded is Map) {
            profile = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {
          // Older or malformed profile JSON should not prevent basic contact
          // settings from appearing.
        }
      }

      // Keep compatibility with the original four app_settings keys.
      profile['name'] = _prefer(values['developer_name'], profile['name']);
      profile['photo_url'] =
          _prefer(values['developer_photo_url'], profile['photo_url']);
      profile['phone'] = _prefer(values['developer_phone'], profile['phone']);
      profile['whatsapp'] =
          _prefer(values['whatsapp_link'], profile['whatsapp']);

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = e.toString();
      });
    }
  }

  String _prefer(dynamic primary, dynamic fallback) {
    final first = primary?.toString().trim() ?? '';
    if (first.isNotEmpty) return first;
    return fallback?.toString().trim() ?? '';
  }

  String _text(String key) => _profile[key]?.toString().trim() ?? '';

  bool _visible(String key) {
    final visibility = _profile['visibility'];
    if (visibility is Map && visibility.containsKey(key)) {
      return visibility[key] != false;
    }
    return true;
  }

  bool _hasText(String key) => _text(key).isNotEmpty;

  List<Map<String, dynamic>> _mapList(String key) {
    final value = _profile[key];
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  List<String> _stringList(String key) {
    final value = _profile[key];
    if (value is! List) return [];
    return value
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<void> _openPhone() async {
    final phone = _text('phone');
    if (phone.isEmpty) {
      _message('ফোন নম্বর যোগ করা হয়নি।');
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final opened = await launchUrl(uri);
      if (!opened && mounted) _message('ফোন অ্যাপ খোলা যায়নি।');
    } catch (_) {
      if (mounted) _message('ফোন অ্যাপ খোলার সময় সমস্যা হয়েছে।');
    }
  }

  Future<void> _openWhatsApp() async {
    final link = _text('whatsapp');
    if (link.isEmpty) {
      _message('WhatsApp লিংক যোগ করা হয়নি।');
      return;
    }
    final uri = Uri.tryParse(link);
    if (uri == null ||
        uri.scheme != 'https' ||
        !(uri.host == 'wa.me' || uri.host == 'api.whatsapp.com')) {
      _message('Admin Panel-এ দেওয়া WhatsApp লিংকটি সঠিক নয়।');
      return;
    }
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _message('WhatsApp লিংক খোলা যায়নি।');
    } catch (_) {
      if (mounted) _message('WhatsApp খুলতে সমস্যা হয়েছে।');
    }
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF203629),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'DEVELOPER PROFILE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            color: _surface,
            onSelected: (value) {
              if (value == 'refresh') _loadSettings();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'refresh',
                child: Text('Refresh', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _green))
          : _errorMessage != null
              ? _errorView()
              : RefreshIndicator(
                  color: _green,
                  backgroundColor: _surface,
                  onRefresh: _loadSettings,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                    children: _buildProfileContent(),
                  ),
                ),
    );
  }

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: Colors.redAccent, size: 44),
            const SizedBox(height: 12),
            const Text(
              'তথ্য লোড করা যায়নি',
              style: TextStyle(color: Colors.white, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadSettings,
              child: const Text('আবার চেষ্টা করুন'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildProfileContent() {
    final widgets = <Widget>[];
    final name = _text('name');
    final photo = _text('photo_url');

    // Profile header is always present, even if the Admin has not added a photo.
    widgets.add(
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 22),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _border),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [_green, Color(0xFF9CFFBD)],
                ),
              ),
              child: CircleAvatar(
                radius: 53,
                backgroundColor: const Color(0xFF24382B),
                backgroundImage: photo.isNotEmpty ? NetworkImage(photo) : null,
                child: photo.isEmpty
                    ? const Icon(Icons.person_rounded, size: 54, color: Colors.white70)
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              name.isNotEmpty ? name : 'Developer Name',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: _green.withOpacity(0.12),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: _green.withOpacity(0.5)),
              ),
              child: const Text(
                'STUDENT  •  APP DEVELOPER',
                style: TextStyle(
                  color: _green,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (_visible('about') && _hasText('about')) {
      widgets.add(_sectionCard(
        title: 'ABOUT ME',
        icon: Icons.person_outline_rounded,
        child: Text(_text('about'), style: _bodyStyle),
      ));
    }

    final studentItems = <Widget>[];
    if (_hasText('student_status')) {
      studentItems.add(_detailRow('Current Status', _text('student_status')));
    }
    if (_hasText('student_class')) {
      studentItems.add(_detailRow('Class', _text('student_class')));
    }
    if (_hasText('school')) {
      studentItems.add(_detailRow('School Name', _text('school')));
    }
    if (_visible('student_life') && studentItems.isNotEmpty) {
      widgets.add(_sectionCard(
        title: 'STUDENT LIFE',
        icon: Icons.school_outlined,
        child: Column(children: studentItems),
      ));
    }

    final projects = _mapList('projects');
    if (_visible('journey') && projects.isNotEmpty) {
      widgets.add(_sectionCard(
        title: 'DEVELOPER JOURNEY',
        icon: Icons.rocket_launch_outlined,
        child: Column(
          children: projects.map((project) {
            final title = project['title']?.toString().trim() ?? '';
            final description = project['description']?.toString().trim() ?? '';
            final status = project['status']?.toString().trim() ?? '';
            if (title.isEmpty && description.isEmpty && status.isEmpty) {
              return const SizedBox.shrink();
            }
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1711),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: _border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title.isNotEmpty)
                    Text(title, style: const TextStyle(color: _green, fontSize: 15, fontWeight: FontWeight.w800)),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(description, style: _bodyStyle),
                  ],
                  if (status.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: _green.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                        child: Text(status, style: const TextStyle(color: _green, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ),
      ));
    }

    if (_visible('goal') && _hasText('goal')) {
      widgets.add(_sectionCard(
        title: 'FUTURE GOAL',
        icon: Icons.flag_outlined,
        child: Text(_text('goal'), style: _bodyStyle),
      ));
    }

    final hobbies = _stringList('hobbies');
    if (_visible('hobbies') && hobbies.isNotEmpty) {
      widgets.add(_sectionCard(
        title: 'INTERESTS & HOBBIES',
        icon: Icons.interests_rounded,
        child: Wrap(
          spacing: 8,
          runSpacing: 9,
          children: hobbies.map((hobby) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1711),
              border: Border.all(color: _border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(hobby, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          )).toList(),
        ),
      ));
    }

    final footballItems = <Widget>[];
    if (_hasText('favourite_player')) {
      footballItems.add(_detailRow('Favourite Player', _text('favourite_player')));
    }
    if (_hasText('favourite_team')) {
      footballItems.add(_detailRow('Favourite Team / Club', _text('favourite_team')));
    }
    if (_visible('football') && footballItems.isNotEmpty) {
      widgets.add(_sectionCard(
        title: 'FOOTBALL INTERESTS',
        icon: Icons.sports_soccer_rounded,
        child: Column(children: footballItems),
      ));
    }

    final phone = _text('phone');
    final whatsapp = _text('whatsapp');
    if (_visible('contact') && (phone.isNotEmpty || whatsapp.isNotEmpty)) {
      widgets.add(_sectionCard(
        title: 'CONTACT DEVELOPER',
        icon: Icons.contact_support_outlined,
        child: Column(
          children: [
            if (phone.isNotEmpty)
              _contactTile(
                icon: Icons.phone_rounded,
                title: 'Phone Number',
                subtitle: phone,
                onTap: _openPhone,
              ),
            if (phone.isNotEmpty && whatsapp.isNotEmpty)
              const Divider(color: _border, height: 18),
            if (whatsapp.isNotEmpty)
              _contactTile(
                icon: Icons.chat_rounded,
                title: 'WhatsApp',
                subtitle: 'Contact through WhatsApp',
                onTap: _openWhatsApp,
              ),
          ],
        ),
      ));
    }

    if (widgets.length == 1) {
      widgets.add(
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: Text(
            'বাকি তথ্য Admin Panel থেকে যোগ করা হলে এখানে দেখা যাবে।',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white54, fontSize: 12, height: 1.5),
          ),
        ),
      );
    }

    return widgets;
  }

  static const TextStyle _bodyStyle = TextStyle(
    color: Colors.white70,
    fontSize: 13,
    height: 1.65,
  );

  Widget _sectionCard({required String title, required IconData icon, required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: _green, size: 19),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: _green, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _contactTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: _green.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: _green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.open_in_new_rounded, color: Colors.white38, size: 17),
          ],
        ),
      ),
    );
  }
}
