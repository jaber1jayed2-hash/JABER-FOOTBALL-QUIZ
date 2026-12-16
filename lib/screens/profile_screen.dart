import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'quiz_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final supabase = Supabase.instance.client;
  final ImagePicker picker = ImagePicker();

  static const Color green = Color(0xFF27D66B);
  static const Color background = Color(0xFF090D0B);
  static const Color cardColor = Color(0xFF151D18);

  int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static const List<Map<String, dynamic>> ranks = [
    {'name': 'BRONZE I', 'xp': 0},
    {'name': 'BRONZE II', 'xp': 200},
    {'name': 'BRONZE III', 'xp': 350},
    {'name': 'SILVER I', 'xp': 600},
    {'name': 'SILVER II', 'xp': 900},
    {'name': 'SILVER III', 'xp': 1300},
    {'name': 'GOLD I', 'xp': 1800},
    {'name': 'GOLD II', 'xp': 2400},
    {'name': 'GOLD III', 'xp': 3100},
    {'name': 'PLATINUM I', 'xp': 4100},
    {'name': 'PLATINUM II', 'xp': 5300},
    {'name': 'PLATINUM III', 'xp': 6600},
    {'name': 'DIAMOND I', 'xp': 8100},
    {'name': 'DIAMOND II', 'xp': 10100},
    {'name': 'DIAMOND III', 'xp': 12600},
    {'name': 'HEROIC I', 'xp': 15100},
    {'name': 'HEROIC II', 'xp': 18100},
    {'name': 'HEROIC III', 'xp': 22100},
    {'name': 'MASTER I', 'xp': 27100},
    {'name': 'MASTER II', 'xp': 33100},
    {'name': 'MASTER III', 'xp': 40100},
    {'name': 'GRANDMASTER', 'xp': 50100},
  ];

  Future<Map<String, dynamic>?>? _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<void> _refreshProfile() async {
    final future = _loadProfile();
    if (mounted) {
      setState(() {
        _profileFuture = future;
      });
    }
    try {
      await future;
    } catch (_) {
      // FutureBuilder displays the existing error state.
    }
  }

  Map<String, dynamic> _getRank(int xp) {
    int index = 0;

    for (int i = 0; i < ranks.length; i++) {
      if (xp >= ranks[i]['xp']) {
        index = i;
      } else {
        break;
      }
    }

    final current = ranks[index];
    final next = index + 1 < ranks.length ? ranks[index + 1] : null;

    final currentXp = current['xp'] as int;
    final nextXp = next != null ? next['xp'] as int : currentXp;

    double progress = next == null
        ? 1.0
        : (xp - currentXp) / (nextXp - currentXp);

    progress = progress.clamp(0.0, 1.0).toDouble();

    return {
      'name': current['name'],
      'next': next?['name'],
      'currentXp': currentXp,
      'nextXp': nextXp,
      'progress': progress,
    };
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) return null;

    final profile = await supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) return null;

    final attempts = await supabase
        .from('quiz_attempts')
        .select('correct_count,wrong_count')
        .eq('user_id', user.id);

    int correct = 0;
    int wrong = 0;

    for (final attempt in attempts) {
      correct += _toInt(attempt['correct_count']);
      wrong += _toInt(attempt['wrong_count']);
    }

    // শুধুমাত্র সক্রিয় উপহার পাওয়া ব্যাজ
    final userBadges = await supabase
        .from('user_badges')
        .select(
          'id,gifted_at,badges(id,name,description,category,rarity,image_url)',
        )
        .eq('user_id', user.id)
        .isFilter('revoked_at', null)
        .order('gifted_at', ascending: false);

    // Admin-এর Rank Image
    List<dynamic> rankRows = [];

    try {
      rankRows = await supabase
          .from('quiz_ranks')
          .select('*');
    } catch (_) {
      rankRows = [];
    }

    final result = Map<String, dynamic>.from(profile);

    result['played_quizzes'] = attempts.length;
    result['correct_answers'] = correct;
    result['wrong_answers'] = wrong;
    result['user_badges'] = userBadges;
    result['rank_rows'] = rankRows;

    return result;
  }

  String? _getRankImage(
    List<dynamic> rankRows,
    String rankName,
  ) {
    for (final item in rankRows) {
      if (item is! Map) continue;

      final row = Map<String, dynamic>.from(item);

      final possibleNames = [
        row['name'],
        row['rank_name'],
        row['title'],
        row['rank'],
      ];

      final matches = possibleNames.any(
        (value) =>
            value != null &&
            value.toString().trim().toUpperCase() ==
                rankName.trim().toUpperCase(),
      );

      if (matches) {
        final image = row['image_url'] ??
            row['image'] ??
            row['rank_image'] ??
            row['image_path'];

        final url = image?.toString().trim();

        if (url != null && url.isNotEmpty) {
          return url;
        }
      }
    }

    return null;
  }

  Future<void> _changeNickname(String currentNickname) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    final controller = TextEditingController(text: currentNickname);

    final newNickname = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        String? dialogError;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: cardColor,
              title: const Text(
                'নিকনেম পরিবর্তন করুন',
                style: TextStyle(color: Colors.white),
              ),
              content: TextField(
                controller: controller,
                autofocus: true,
                maxLength: 20,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'নতুন নিকনেম',
                  hintText: '২–২০ অক্ষর',
                  errorText: dialogError,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('বাতিল'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () {
                    final nickname = controller.text.trim();

                    if (nickname.length < 2 ||
                        nickname.length > 20) {
                      setDialogState(() {
                        dialogError = 'নিকনেম ২–২০ অক্ষরের হতে হবে।';
                      });
                      return;
                    }

                    Navigator.pop(dialogContext, nickname);
                  },
                  child: const Text('পরিবর্তন করুন'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (!mounted || newNickname == null) return;
    if (newNickname == currentNickname) return;

    try {
      final existing = await supabase
          .from('profiles')
          .select('id')
          .ilike('display_name', newNickname)
          .neq('id', user.id)
          .limit(1)
          .maybeSingle();

      if (!mounted) return;

      if (existing != null) {
        _showMessage('এই নিকনেমটি অন্য একজন ব্যবহার করছেন।');
        return;
      }

      await supabase
          .from('profiles')
          .update({'display_name': newNickname})
          .eq('id', user.id);

      if (!mounted) return;

      await _refreshProfile();

      _showMessage('নিকনেম সফলভাবে পরিবর্তন হয়েছে।');
    } on PostgrestException catch (e) {
      if (!mounted) return;

      _showMessage(
        e.code == '23505'
            ? 'এই নিকনেমটি ইতিমধ্যে ব্যবহৃত হয়েছে।'
            : 'নিকনেম পরিবর্তন করা যায়নি।',
      );
    } catch (_) {
      if (!mounted) return;
      _showMessage('নিকনেম পরিবর্তনে সমস্যা হয়েছে।');
    }
  }

  Future<void> _changePhoto() async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (file == null) return;

      final Uint8List bytes = await file.readAsBytes();

      final path =
          '${user.id}/${DateTime.now().millisecondsSinceEpoch}.jpg';

      await supabase.storage
          .from('profile-photos')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      final url = supabase.storage
          .from('profile-photos')
          .getPublicUrl(path);

      await supabase
          .from('profiles')
          .update({'avatar_url': url})
          .eq('id', user.id);

      if (!mounted) return;

      await _refreshProfile();

      _showMessage('প্রোফাইল ছবি পরিবর্তন হয়েছে।');
    } catch (e) {
      if (!mounted) return;
      _showMessage('ছবি আপলোড করা যায়নি: $e');
    }
  }

  Future<void> _sendPasswordResetLink() async {
    final email = supabase.auth.currentUser?.email?.trim() ?? '';

    if (email.isEmpty) {
      _showMessage('আপনার অ্যাকাউন্টে কোনো ইমেইল পাওয়া যায়নি।');
      return;
    }

    try {
      await supabase.auth.resetPasswordForEmail(email);
      if (!mounted) return;
      _showMessage('পাসওয়ার্ড রিসেট লিংক আপনার ইমেইলে পাঠানো হয়েছে।');
    } on AuthException catch (e) {
      if (!mounted) return;
      _showMessage('রিসেট লিংক পাঠানো যায়নি: ${e.message}');
    } catch (_) {
      if (!mounted) return;
      _showMessage('রিসেট লিংক পাঠাতে সমস্যা হয়েছে। আবার চেষ্টা করুন।');
    }
  }

  Future<void> _openManageAccount() async {
    final email = supabase.auth.currentUser?.email?.trim() ?? 'ইমেইল পাওয়া যায়নি';

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.manage_accounts, color: green, size: 27),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Manage Account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'আপনার অ্যাকাউন্টের ইমেইল',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    email,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: email == 'ইমেইল পাওয়া যায়নি'
                        ? null
                        : () async {
                            Navigator.pop(sheetContext);
                            await _sendPasswordResetLink();
                          },
                    icon: const Icon(Icons.mark_email_unread_outlined),
                    label: const Text('ইমেইলে পাসওয়ার্ড রিসেট লিংক পাঠান'),
                    style: FilledButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'ইমেইলে আসা লিংক খুলে নতুন পাসওয়ার্ড সেট করতে পারবেন। এখানে বর্তমান পাসওয়ার্ড দিতে হবে না।',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _logout() async {
    try {
      await supabase.auth.signOut();
    } catch (_) {
      if (!mounted) return;
      _showMessage('লগআউট করতে সমস্যা হয়েছে।');
    }
  }

  void _openQuizHistory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const QuizHistoryScreen(),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: green,
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    Color valueColor = green,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: green, size: 28),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankCard(int xp, List<dynamic> rankRows) {
    final rank = _getRank(xp);

    final currentXp = rank['currentXp'] as int;
    final nextXp = rank['nextXp'] as int;
    final progress = rank['progress'] as double;
    final nextName = rank['next'];
    final rankName = rank['name'].toString();

    final rankImage = _getRankImage(rankRows, rankName);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF15221A),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: green, width: 1.3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 110,
                height: 120,
                decoration: BoxDecoration(
                  color: const Color(0xFF25372C),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: rankImage != null
                      ? Image.network(
                          rankImage,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const Center(
                            child: Icon(
                              Icons.shield_outlined,
                              color: green,
                              size: 60,
                            ),
                          ),
                        )
                      : const Center(
                          child: Icon(
                            Icons.shield_outlined,
                            color: green,
                            size: 60,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR CURRENT RANK',
                      style: TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      rankName,
                      style: const TextStyle(
                        color: green,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '$xp XP',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Rank Emblem',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(color: Colors.white12),
          const SizedBox(height: 20),
          if (nextName != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Next Rank: $nextName',
                    style: const TextStyle(
                      color: green,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '$xp / $nextXp XP',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 15),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 12,
                backgroundColor: Colors.white12,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(green),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '${(progress * 100).toInt()}% সম্পন্ন',
              style: const TextStyle(color: Colors.white60),
            ),
          ] else ...[
            const Text(
              'আপনি সর্বোচ্চ Rank অর্জন করেছেন!',
              style: TextStyle(
                color: green,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Rank progression will be based on total XP.',
            style: TextStyle(color: Colors.white60),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryPreview() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.bar_chart, color: green, size: 26),
              SizedBox(width: 10),
              Text(
                'Quiz History',
                style: TextStyle(
                  color: green,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Detailed performance of every completed quiz',
            style: TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 20),
          const Divider(color: Colors.white12),
          const SizedBox(height: 10),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history, color: green),
            title: const Text(
              'সম্পূর্ণ কুইজ হিস্টোরি',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'আগের সব কুইজের ফলাফল দেখুন',
              style: TextStyle(color: Colors.white60),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              color: green,
              size: 17,
            ),
            onTap: _openQuizHistory,
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _openQuizHistory,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'View All Quiz History →',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _badgeRarityColor(String rarity) {
    switch (rarity.trim().toLowerCase()) {
      case 'rare':
        return const Color(0xFF42BDEB);
      case 'epic':
        return const Color(0xFFB388FF);
      case 'legendary':
        return const Color(0xFFFFC247);
      case 'mythic':
        return const Color(0xFFFF65B3);
      case 'common':
      default:
        return const Color(0xFF8FD6A5);
    }
  }

  String _normalizeBadgeRarity(String rarity) {
    switch (rarity.trim().toLowerCase()) {
      case 'rare':
        return 'Rare';
      case 'epic':
        return 'Epic';
      case 'legendary':
        return 'Legendary';
      case 'mythic':
        return 'Mythic';
      case 'common':
      default:
        return 'Common';
    }
  }

  Widget _buildBadgeCard({
    required String name,
    required String rarity,
    required String imageUrl,
  }) {
    final normalizedRarity = _normalizeBadgeRarity(rarity);
    final rarityColor = _badgeRarityColor(normalizedRarity);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: rarityColor.withOpacity(0.38), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: rarityColor.withOpacity(0.08),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            height: 85,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFF24372C),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: rarityColor.withOpacity(0.42)),
            ),
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.military_tech,
                      color: rarityColor,
                      size: 42,
                    ),
                  )
                : Icon(
                    Icons.military_tech,
                    color: rarityColor,
                    size: 42,
                  ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: Center(
              child: Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  rarityColor.withOpacity(0.34),
                  rarityColor.withOpacity(0.12),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: rarityColor.withOpacity(0.78)),
              boxShadow: [
                BoxShadow(
                  color: rarityColor.withOpacity(0.12),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Text(
              normalizedRarity.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: rarityColor,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadges(List<dynamic> userBadges) {
    final badgeCards = <Widget>[];

    for (final item in userBadges) {
      if (item is! Map) continue;

      final badge = item['badges'];
      if (badge is! Map) continue;

      final name = badge['name']?.toString() ?? 'Badge';
      final rarity = badge['rarity']?.toString() ?? 'Common';
      final imageUrl = badge['image_url']?.toString() ?? '';

      badgeCards.add(
        _buildBadgeCard(
          name: name,
          rarity: rarity,
          imageUrl: imageUrl,
        ),
      );
    }

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.military_tech, color: green, size: 26),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Badges & Achievements',
                  style: TextStyle(
                    color: green,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (badgeCards.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 22),
                child: Column(
                  children: [
                    Icon(
                      Icons.workspace_premium_outlined,
                      color: Colors.white38,
                      size: 48,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'আপনি এখন পর্যন্ত কোন ব্যাজ পাননি',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'ব্যাজ পাওয়ার জন্য প্রতিদিন এই অ্যাপে কুইজ খেলুন',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: badgeCards.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 0.78,
              ),
              itemBuilder: (context, index) => badgeCards[index],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;

    if (user == null) {
      return const Center(child: Text('লগইন প্রয়োজন।'));
    }

    return SafeArea(
      child: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture ??= _loadProfile(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: green),
            );
          }

          if (snapshot.hasError || snapshot.data == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Profile লোড করা যায়নি।'),
                  const SizedBox(height: 15),
                  ElevatedButton(
                    onPressed: _refreshProfile,
                    child: const Text('আবার চেষ্টা করুন'),
                  ),
                ],
              ),
            );
          }

          final profile = snapshot.data!;

          final nickname =
              profile['display_name']?.toString() ?? 'Player';

          final country =
              profile['country']?.toString() ?? 'Unknown';

          final xp = _toInt(profile['xp']);
          final points = _toInt(profile['total_points']);
          final played = _toInt(profile['played_quizzes']);
          final correct = _toInt(profile['correct_answers']);
          final wrong = _toInt(profile['wrong_answers']);

          final avatarUrl = profile['avatar_url']?.toString();

          final userBadges =
              profile['user_badges'] as List<dynamic>? ?? [];

          final rankRows =
              profile['rank_rows'] as List<dynamic>? ?? [];

          final playerId = user.id.substring(0, 8).toUpperCase();

          return RefreshIndicator(
            onRefresh: _refreshProfile,
            color: green,
            backgroundColor: cardColor,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(18),
              children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'MY PROFILE',
                      style: TextStyle(
                        color: green,
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _openManageAccount,
                    tooltip: 'Manage Account',
                    icon: const Icon(
                      Icons.manage_accounts,
                      color: green,
                      size: 29,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Profile Header
              _card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 58,
                              backgroundColor:
                                  const Color(0xFF25372C),
                              backgroundImage:
                                  avatarUrl != null &&
                                          avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                              child: avatarUrl == null ||
                                      avatarUrl.isEmpty
                                  ? const Icon(
                                      Icons.person_outline,
                                      color: green,
                                      size: 65,
                                    )
                                  : null,
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: green,
                                  shape: BoxShape.circle,
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.black,
                                    size: 19,
                                  ),
                                  onPressed: _changePhoto,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      nickname,
                                      style: const TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'নিকনেম পরিবর্তন করুন',
                                    onPressed: () =>
                                        _changeNickname(nickname),
                                    icon: const Icon(
                                      Icons.edit,
                                      color: green,
                                      size: 21,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '🌍 $country',
                                style: const TextStyle(
                                  color: green,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Player ID: $playerId',
                                style: const TextStyle(
                                  color: Colors.white60,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: _changePhoto,
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.camera_alt_outlined,
                                      color: green,
                                      size: 20,
                                    ),
                                    SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Profile Photo',
                                        style: TextStyle(
                                          color: green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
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

              // Rank Card
              _buildRankCard(xp, rankRows),

              // Statistics
              const Padding(
                padding: EdgeInsets.only(bottom: 15),
                child: Text(
                  'Player Statistics',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  _statCard(
                    icon: Icons.flash_on,
                    title: 'Total XP',
                    value: '$xp',
                  ),
                  _statCard(
                    icon: Icons.monetization_on_outlined,
                    title: 'Total Points',
                    value: '$points',
                  ),
                  _statCard(
                    icon: Icons.emoji_events,
                    title: 'Quizzes Played',
                    value: '$played',
                  ),
                  _statCard(
                    icon: Icons.check_circle_outline,
                    title: 'Correct Answers',
                    value: '$correct',
                  ),
                ],
              ),

              const SizedBox(height: 22),

              _buildHistoryPreview(),

              // Admin-gifted badges
              _buildBadges(userBadges),

              const SizedBox(height: 15),

              FilledButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('লগআউট'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(15),
                ),
              ),

              const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }
}

// Login এবং Register Dialog

class AuthDialog extends StatefulWidget {
  const AuthDialog({super.key});

  @override
  State<AuthDialog> createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final supabase = Supabase.instance.client;

  static const Color green = Color(0xFF27D66B);

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isRegister = false;
  bool isLoading = false;
  bool obscurePassword = true;

  String? errorMessage;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        errorMessage = 'Email এবং Password লিখুন।';
      });
      return;
    }

    if (password.length < 6) {
      setState(() {
        errorMessage = 'Password কমপক্ষে ৬ অক্ষরের হতে হবে।';
      });
      return;
    }

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      if (isRegister) {
        final response = await supabase.auth.signUp(
          email: email,
          password: password,
        );

        if (!mounted) return;

        Navigator.of(context).pop();

        if (response.session == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'অ্যাকাউন্ট তৈরি হয়েছে। Email যাচাই করে লগইন করুন।',
              ),
              duration: Duration(seconds: 5),
            ),
          );
        }
      } else {
        await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );

        if (!mounted) return;
        Navigator.of(context).pop();
      }
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        errorMessage = e.message;
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        errorMessage = 'সমস্যা হয়েছে। আবার চেষ্টা করুন।';
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF151D18),
      title: Text(
        isRegister ? 'নতুন অ্যাকাউন্ট তৈরি' : 'লগইন করুন',
        style: const TextStyle(color: Colors.white),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: passwordController,
              obscureText: obscurePassword,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() {
                      obscurePassword = !obscurePassword;
                    });
                  },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility
                        : Icons.visibility_off,
                  ),
                ),
              ),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                errorMessage!,
                style: const TextStyle(
                  color: Colors.redAccent,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextButton(
              onPressed: isLoading
                  ? null
                  : () {
                      setState(() {
                        isRegister = !isRegister;
                        errorMessage = null;
                      });
                    },
              child: const Text(
                'নতুন অ্যাকাউন্ট তৈরি করুন / Login',
                style: TextStyle(color: green),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isLoading
              ? null
              : () => Navigator.of(context).pop(),
          child: const Text('বন্ধ করুন'),
        ),
        FilledButton(
          onPressed: isLoading ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.black,
          ),
          child: isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : Text(isRegister ? 'Register' : 'Login'),
        ),
      ],
    );
  }
}
