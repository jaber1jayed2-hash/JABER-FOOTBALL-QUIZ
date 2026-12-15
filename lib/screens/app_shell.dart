import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'home_screen.dart';
import 'tournament_screen.dart';
import 'profile_screen.dart';
import 'contact_developer_screen.dart';
import 'nickname_screen.dart';
import 'country_screen.dart';
import 'profile_photo_screen.dart';
import 'leaderboard_screen.dart';
import 'one_vs_one_main_screen.dart';
import 'notification_screen.dart';
import 'entry_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final supabase = Supabase.instance.client;

  StreamSubscription<AuthState>? _authSubscription;

  int index = 0;
  int _unreadNotificationCount = 0;

  bool _checking = true;
  bool _isBanned = false;
  bool _hasNickname = false;
  bool _hasCountry = false;
  bool _onboardingCompleted = false;

  String _banReason = '';
  String? _checkedUserId;

  late final List<Widget> pages = [
    const HomeScreen(),
    TournamentScreen(),
    const OneVsOneMainScreen(),
    const LeaderboardScreen(),
    const ProfileScreen(),
    NotificationScreen(
      onUnreadCountChanged: _updateUnreadNotificationCount,
    ),
    const ContactDeveloperScreen(),
  ];

  void _updateUnreadNotificationCount(int count) {
    if (!mounted) return;

    if (_unreadNotificationCount == count) return;

    setState(() {
      _unreadNotificationCount = count;
    });
  }

  @override
  void initState() {
    super.initState();

    _checkProfile();

    _authSubscription =
        supabase.auth.onAuthStateChange.listen((data) {
      _checkedUserId = null;
      _checkProfile();
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _checkProfile() async {
    final user = supabase.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _checking = false;
        _hasNickname = false;
        _hasCountry = false;
        _onboardingCompleted = false;
        _isBanned = false;
        _banReason = '';
        _checkedUserId = null;
        _unreadNotificationCount = 0;
      });

      return;
    }

    if (_checkedUserId == user.id && !_checking) {
      return;
    }

    setState(() {
      _checking = true;
    });

    try {
      final profile = await supabase
          .from('profiles')
          .select(
            'display_name, country, is_banned, ban_reason, onboarding_completed',
          )
          .eq('id', user.id)
          .maybeSingle();

      final nickname =
          profile?['display_name']?.toString().trim() ?? '';

      final country =
          profile?['country']?.toString().trim() ?? '';

      final banned = profile?['is_banned'] == true;

      final reason =
          profile?['ban_reason']?.toString() ?? '';

      final completed =
          profile?['onboarding_completed'] == true;

      if (!mounted) return;

      setState(() {
        _hasNickname = nickname.isNotEmpty;
        _hasCountry = country.isNotEmpty;
        _onboardingCompleted = completed;
        _isBanned = banned;
        _banReason = reason;
        _checkedUserId = user.id;
        _checking = false;
        index = 0;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _checking = false;
        _hasNickname = false;
        _hasCountry = false;
        _onboardingCompleted = false;
        _isBanned = false;
        _checkedUserId = null;
      });
    }
  }

  Future<void> _refreshProfile() async {
    _checkedUserId = null;
    await _checkProfile();
  }

  void _nicknameSaved() {
    _refreshProfile();
  }

  void _countrySaved() {
    _refreshProfile();
  }

  Future<void> _photoSaved() async {
    final user = supabase.auth.currentUser;

    if (user == null) return;

    try {
      await supabase
          .from('profiles')
          .update({
        'onboarding_completed': true,
      }).eq('id', user.id);

      if (!mounted) return;

      setState(() {
        _onboardingCompleted = true;
        index = 0;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'তথ্য সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: Color(0xFF090D0B),
        body: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF27D66B),
          ),
        ),
      );
    }

    if (supabase.auth.currentUser == null) {
      return const LoginRequiredScreen();
    }

    if (_isBanned) {
      return BanScreen(reason: _banReason);
    }

    if (_onboardingCompleted) {
      return _buildMainApp();
    }

    if (!_hasNickname) {
      return NicknameScreen(
        onSaved: _nicknameSaved,
      );
    }

    if (!_hasCountry) {
      return CountryScreen(
        onSaved: _countrySaved,
      );
    }

    return ProfilePhotoScreen(
      onSaved: _photoSaved,
    );
  }

  Widget _buildMainApp() {
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: pages,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 68,
          decoration: const BoxDecoration(
            color: Color(0xFF111914),
            border: Border(
              top: BorderSide(
                color: Color(0xFF26352B),
                width: 0.7,
              ),
            ),
          ),
          child: Row(
            children: [
              _buildNavItem(
                itemIndex: 0,
                icon: Icons.home_outlined,
                selectedIcon: Icons.home_rounded,
                label: 'HOME',
              ),
              _buildNavItem(
                itemIndex: 1,
                icon: Icons.emoji_events_outlined,
                selectedIcon: Icons.emoji_events_rounded,
                label: 'TOURNAMENT',
              ),
              _buildNavItem(
                itemIndex: 2,
                isVsButton: true,
                label: '1vs1',
              ),
              _buildNavItem(
                itemIndex: 3,
                icon: Icons.stacked_bar_chart_rounded,
                selectedIcon: Icons.trending_up_rounded,
                label: 'LEADERBOARD',
              ),
              _buildNavItem(
                itemIndex: 4,
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                label: 'PROFILE',
              ),
              _buildNavItem(
                itemIndex: 5,
                icon: Icons.notifications_none_rounded,
                selectedIcon: Icons.notifications_active_rounded,
                label: 'NOTIFY',
                showBadge: _unreadNotificationCount > 0,
              ),
              _buildNavItem(
                itemIndex: 6,
                icon: Icons.contact_support_outlined,
                selectedIcon: Icons.contact_support_rounded,
                label: 'DEVELOPER',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int itemIndex,
    required String label,
    IconData? icon,
    IconData? selectedIcon,
    bool isVsButton = false,
    bool showBadge = false,
  }) {
    final selected = index == itemIndex;
    const green = Color(0xFF27D66B);

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            index = itemIndex;
          });
        },
        splashColor: green.withOpacity(0.12),
        highlightColor: green.withOpacity(0.06),
        child: SizedBox(
          height: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isVsButton)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: green,
                    shape: BoxShape.circle,
                    border: selected
                        ? Border.all(
                            color: Colors.white,
                            width: 1.5,
                          )
                        : null,
                  ),
                  child: const Text(
                    'VS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                    ),
                  ),
                )
              else
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      selected ? selectedIcon : icon,
                      size: 21,
                      color: selected ? green : Colors.white60,
                    ),
                    if (showBadge)
                      Positioned(
                        right: -5,
                        top: -4,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF111914),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.redAccent.withOpacity(0.5),
                                blurRadius: 5,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

              const SizedBox(height: 4),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? green : Colors.white60,
                    fontSize: 7,
                    fontWeight:
                        selected ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: 0,
                    height: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =====================================================
// 1VS1 PLACEHOLDER SCREEN
// =====================================================

class OneVsOnePlaceholderScreen extends StatelessWidget {
  const OneVsOnePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D0B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111914),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          '1vs1 MATCH',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 34,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF151D18),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF27D66B).withOpacity(0.3),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 92,
                    height: 92,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Color(0xFF27D66B),
                      shape: BoxShape.circle,
                    ),
                    child: const Text(
                      'VS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    '1vs1 ONLINE MATCH',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'বন্ধুর সাথে সরাসরি ফুটবল কুইজে '
                    'প্রতিযোগিতা করুন।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF27D66B).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'COMING SOON',
                      style: TextStyle(
                        color: Color(0xFF27D66B),
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '1vs1 Multiplayer ব্যবস্থা পরবর্তী ধাপে '
                    'তৈরি করা হবে।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white54,
                      fontSize: 13,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// LEADERBOARD PLACEHOLDER
// =====================================================

class LeaderboardPlaceholderScreen extends StatelessWidget {
  const LeaderboardPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D0B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 22,
                vertical: 32,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF151D18),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: const Color(0xFF27D66B).withOpacity(0.28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.leaderboard_rounded,
                    size: 76,
                    color: Color(0xFF27D66B),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'LEADERBOARD',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'CLIMB THE RANKS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF27D66B),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'লিডারবোর্ডের সম্পূর্ণ ব্যবস্থা পরবর্তী ধাপে তৈরি করা হবে।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================
// BAN SCREEN
// =====================================================

class BanScreen extends StatefulWidget {
  final String reason;

  const BanScreen({
    super.key,
    required this.reason,
  });

  @override
  State<BanScreen> createState() => _BanScreenState();
}

class _BanScreenState extends State<BanScreen> {
  final supabase = Supabase.instance.client;

  bool loading = true;

  String developerName = '';
  String developerPhone = '';
  String whatsappLink = '';

  String appName = 'JABER FOOTBALL QUIZ';

  @override
  void initState() {
    super.initState();
    _loadDeveloperInfo();
  }

  Future<void> _loadDeveloperInfo() async {
    try {
      try {
        final packageInfo = await PackageInfo.fromPlatform();

        if (packageInfo.appName.trim().isNotEmpty) {
          appName = packageInfo.appName.trim();
        }
      } catch (_) {
        appName = 'JABER FOOTBALL QUIZ';
      }

      final rows = await supabase
          .from('app_settings')
          .select('*');

      final settings = <String, String>{};

      for (final row in rows) {
        final map = Map<String, dynamic>.from(row);

        final key = map['key']?.toString();
        final value = map['value']?.toString();

        if (key != null && value != null) {
          settings[key.toLowerCase()] = value;
        }
      }

      String getSetting(List<String> keys) {
        for (final key in keys) {
          final value = settings[key.toLowerCase()];

          if (value != null && value.trim().isNotEmpty) {
            return value.trim();
          }
        }

        return '';
      }

      if (!mounted) return;

      setState(() {
        developerName = getSetting([
          'developer_name',
          'dev_name',
          'contact_developer_name',
        ]);

        developerPhone = getSetting([
          'developer_phone',
          'dev_phone',
          'contact_developer_phone',
          'phone',
        ]);

        whatsappLink = getSetting([
          'developer_whatsapp',
          'whatsapp_link',
          'developer_whatsapp_link',
          'contact_developer_whatsapp',
        ]);

        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });
    }
  }

  Future<void> _openWhatsApp() async {
    if (whatsappLink.trim().isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WhatsApp লিংক পাওয়া যায়নি'),
        ),
      );

      return;
    }

    final uri = Uri.tryParse(whatsappLink.trim());

    if (uri == null) return;

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('WhatsApp লিংক খোলা যায়নি'),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('WhatsApp লিংক খোলা যায়নি'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D0B),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF151D18),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: Colors.redAccent.withOpacity(0.45),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.block_rounded,
                    color: Colors.redAccent,
                    size: 90,
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'আপনার অ্যাকাউন্টটি ব্যান করা হয়েছে',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    'আপনি বর্তমানে $appName অ্যাপ '
                    'ব্যবহার করতে পারবেন না। '
                    'বিস্তারিত জানতে Developer-এর সাথে যোগাযোগ করুন।',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      height: 1.6,
                    ),
                  ),
                  if (widget.reason.trim().isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.redAccent.withOpacity(0.3),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'ব্যান করার কারণ',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.reason,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  const Divider(
                    color: Colors.white12,
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Developer-এর সাথে যোগাযোগ',
                    style: TextStyle(
                      color: Color(0xFF27D66B),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (loading)
                    const CircularProgressIndicator(
                      color: Color(0xFF27D66B),
                    )
                  else ...[
                    if (developerName.isNotEmpty)
                      _infoRow(
                        Icons.person,
                        developerName,
                      ),
                    if (developerPhone.isNotEmpty)
                      _infoRow(
                        Icons.phone,
                        developerPhone,
                      ),
                    if (developerName.isEmpty &&
                        developerPhone.isEmpty &&
                        whatsappLink.isEmpty)
                      const Text(
                        'Developer-এর যোগাযোগের তথ্য পাওয়া যায়নি।',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white70,
                        ),
                      ),
                  ],
                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: loading ? null : _openWhatsApp,
                      icon: const Icon(Icons.chat),
                      label: const Text(
                        'WhatsApp-এ যোগাযোগ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF27D66B),
                        foregroundColor: Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(
            icon,
            color: const Color(0xFF27D66B),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// LOGIN REQUIRED SCREEN
// =====================================================

class LoginRequiredScreen extends StatelessWidget {
  const LoginRequiredScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D0B),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.sports_soccer,
                  size: 85,
                  color: Color(0xFF27D66B),
                ),
                const SizedBox(height: 25),
                const Text(
                  'JABER FOOTBALL QUIZ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'অ্যাপে প্রবেশ করতে হলে প্রথমে '
                  'লগইন অথবা নতুন অ্যাকাউন্ট তৈরি করুন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (_) => AuthDialog(),
                      );
                    },
                    icon: const Icon(Icons.login),
                    label: const Text(
                      'লগইন / অ্যাকাউন্ট তৈরি',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF27D66B),
                      foregroundColor: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
