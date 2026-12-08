import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PlayerProfileScreen extends StatefulWidget {
  final String playerId;
  final int leaderboardPosition;

  const PlayerProfileScreen({
    super.key,
    required this.playerId,
    required this.leaderboardPosition,
  });

  @override
  State<PlayerProfileScreen> createState() =>
      _PlayerProfileScreenState();
}

class _PlayerProfileScreenState extends State<PlayerProfileScreen> {
  static const Color background = Color(0xFF080D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);
  static const Color yellow = Color(0xFFFFD600);
  static const Color muted = Color(0xFFABB5AF);

  final SupabaseClient supabase = Supabase.instance.client;

  bool loading = true;
  String? error;

  Map<String, dynamic>? player;
  Map<String, dynamic>? currentRank;
  List<Map<String, dynamic>> earnedBadges = [];

  @override
  void initState() {
    super.initState();
    loadPlayerProfile();
  }

  Future<void> loadPlayerProfile() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final profileResponse = await supabase
          .from('profiles')
          .select(
            'id, display_name, avatar_url, xp, total_points, is_banned',
          )
          .eq('id', widget.playerId)
          .maybeSingle();

      if (profileResponse == null) {
        throw Exception('এই খেলোয়াড়ের প্রোফাইল পাওয়া যায়নি।');
      }

      final int xp =
          (profileResponse['xp'] as num?)?.toInt() ?? 0;

      final rankResponse = await supabase
          .from('quiz_ranks')
          .select('rank_name, min_xp, image_url, sort_order')
          .lte('min_xp', xp)
          .order('min_xp', ascending: false)
          .limit(1)
          .maybeSingle();

      final badgeResponse = await supabase
          .from('user_badges')
          .select(
            'id, badge:badges(name, description, rarity, image_url)',
          )
          .eq('user_id', widget.playerId)
          .isFilter('revoked_at', null)
          .order('gifted_at', ascending: false);

      final loadedBadges = <Map<String, dynamic>>[];

      for (final item in badgeResponse) {
        final badgeData = item['badge'];

        if (badgeData is Map<String, dynamic>) {
          loadedBadges.add(badgeData);
        } else if (badgeData is Map) {
          loadedBadges.add(
            Map<String, dynamic>.from(badgeData),
          );
        }
      }

      if (!mounted) return;

      setState(() {
        player = Map<String, dynamic>.from(profileResponse);
        currentRank = rankResponse == null
            ? null
            : Map<String, dynamic>.from(rankResponse);
        earnedBadges = loadedBadges;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  String formatNumber(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
  }

  String normalizeRarity(dynamic value) {
    final rarity = (value ?? 'Common')
        .toString()
        .trim()
        .toLowerCase();

    switch (rarity) {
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

  Color rarityColor(String rarity) {
    switch (rarity) {
      case 'Rare':
        return const Color(0xFF42BDEB);

      case 'Epic':
        return const Color(0xFFB388FF);

      case 'Legendary':
        return const Color(0xFFFFC247);

      case 'Mythic':
        return const Color(0xFFFF65B3);

      case 'Common':
      default:
        return const Color(0xFF8FD6A5);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: loading
            ? const Center(
                child: CircularProgressIndicator(color: green),
              )
            : error != null
                ? _errorView()
                : _profileContent(),
      ),
    );
  }

  Widget _profileContent() {
    final data = player!;

    final String name =
        (data['display_name'] ?? 'Player').toString();

    final String avatarUrl =
        (data['avatar_url'] ?? '').toString();

    final int xp =
        (data['xp'] as num?)?.toInt() ?? 0;

    final int points =
        (data['total_points'] as num?)?.toInt() ?? 0;

    final String rankName =
        (currentRank?['rank_name'] ?? 'Beginner').toString();

    return RefreshIndicator(
      color: green,
      backgroundColor: surface,
      onRefresh: loadPlayerProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
        children: [
          _header(),

          const SizedBox(height: 26),

          _playerIdentity(
            name: name,
            avatarUrl: avatarUrl,
            rankName: rankName,
          ),

          const SizedBox(height: 26),

          _divider(),

          const SizedBox(height: 26),

          _sectionTitle('PLAYER STATISTICS'),

          const SizedBox(height: 20),

          _statistics(xp, points),

          const SizedBox(height: 22),

          _currentRankCard(rankName),

          const SizedBox(height: 26),

          _divider(),

          const SizedBox(height: 26),

          _sectionTitle('EARNED BADGES'),

          const SizedBox(height: 20),

          const Text(
            'ADMIN-UPLOADED BADGE IMAGES',
            style: TextStyle(
              color: muted,
              fontSize: 15,
              letterSpacing: 0.3,
            ),
          ),

          const SizedBox(height: 18),

          if (earnedBadges.isEmpty)
            _emptyBadges()
          else
            _badgeGrid(),

          const SizedBox(height: 22),
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.white,
            size: 25,
          ),
        ),
        const SizedBox(width: 5),
        const Text(
          'PLAYER PROFILE',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _playerIdentity({
    required String name,
    required String avatarUrl,
    required String rankName,
  }) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFF17231C),
        borderRadius: BorderRadius.circular(25),
      ),
      child: Row(
        children: [
          Container(
            width: 118,
            height: 118,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: yellow,
                width: 4,
              ),
            ),
            child: _playerAvatar(avatarUrl, 48),
          ),

          const SizedBox(width: 17),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 16),

                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                    children: [
                      const TextSpan(text: 'Rank: '),
                      TextSpan(
                        text: rankName,
                        style: const TextStyle(color: yellow),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                    children: [
                      const TextSpan(text: 'Leaderboard: '),
                      TextSpan(
                        text: '#${widget.leaderboardPosition}',
                        style: const TextStyle(color: green),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _playerAvatar(String url, double iconSize) {
    final imageUrl = url.trim();

    return ClipOval(
      child: Container(
        color: const Color(0xFF202C25),
        child: imageUrl.isEmpty
            ? Icon(
                Icons.person_outline,
                color: Colors.white,
                size: iconSize,
              )
            : Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) {
                  return Icon(
                    Icons.person_outline,
                    color: Colors.white,
                    size: iconSize,
                  );
                },
              ),
      ),
    );
  }

  Widget _divider() {
    return Container(
      height: 2,
      color: green.withOpacity(0.8),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: green,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _statistics(int xp, int points) {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            icon: Icons.bolt,
            iconColor: green,
            title: 'TOTAL XP',
            value: formatNumber(xp),
            valueColor: green,
          ),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: _statCard(
            icon: Icons.monetization_on_outlined,
            iconColor: yellow,
            title: 'TOTAL POINTS',
            value: formatNumber(points),
            valueColor: yellow,
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required Color valueColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 165),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: iconColor,
            size: 35,
          ),

          const SizedBox(height: 16),

          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: muted,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 13),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: valueColor,
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _currentRankCard(String rankName) {
    final String rankImage =
        (currentRank?['image_url'] ?? '').toString();

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('CURRENT RANK'),

          const SizedBox(height: 20),

          Row(
            children: [
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: const Color(0xFF24372C),
                  borderRadius: BorderRadius.circular(21),
                ),
                child: rankImage.trim().isEmpty
                    ? const Icon(
                        Icons.image_outlined,
                        color: yellow,
                        size: 48,
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(21),
                        child: Image.network(
                          rankImage,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) {
                            return const Icon(
                              Icons.image_outlined,
                              color: yellow,
                              size: 48,
                            );
                          },
                        ),
                      ),
              ),

              const SizedBox(width: 16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rankName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 12),

                    const Text(
                      'Admin Uploaded Rank Image',
                      style: TextStyle(
                        color: muted,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 9),

                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF55351D),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'CURRENT RANK',
                        style: TextStyle(
                          color: Color(0xFFFF873E),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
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

  // =========================
  // EARNED BADGES GRID
  // =========================

  Widget _badgeGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: earnedBadges.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.78,
      ),
      itemBuilder: (context, index) {
        return _badgeCard(earnedBadges[index]);
      },
    );
  }

  Widget _badgeCard(Map<String, dynamic> badge) {
    final String name =
        (badge['name'] ?? 'Badge').toString();

    final String imageUrl =
        (badge['image_url'] ?? '').toString();

    final String rarity =
        normalizeRarity(badge['rarity']);

    final Color color = rarityColor(rarity);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: color.withOpacity(0.22),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: double.infinity,
            height: 85,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF24372C),
              borderRadius: BorderRadius.circular(40),
              border: Border.all(
                color: color.withOpacity(0.35),
                width: 1,
              ),
            ),
            child: imageUrl.trim().isEmpty
                ? Icon(
                    Icons.image_outlined,
                    color: color,
                    size: 42,
                  )
                : Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) {
                      return Icon(
                        Icons.image_outlined,
                        color: color,
                        size: 42,
                      );
                    },
                  ),
          ),

          const SizedBox(height: 10),

          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),

          const SizedBox(height: 9),

          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 13,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  color.withOpacity(0.35),
                  color.withOpacity(0.15),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: color.withOpacity(0.75),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.12),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Text(
              rarity.toUpperCase(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyBadges() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 35,
      ),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.workspace_premium_outlined,
            color: muted,
            size: 45,
          ),
          SizedBox(height: 12),
          Text(
            'এখনো কোনো Badge অর্জন করেনি',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: muted,
              fontSize: 15,
            ),
          ),
        ],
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
            const Icon(
              Icons.cloud_off_outlined,
              color: Colors.orangeAccent,
              size: 48,
            ),
            const SizedBox(height: 15),
            const Text(
              'Player Profile লোড করা যায়নি',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              error ?? 'Unknown error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: muted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: loadPlayerProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('আবার চেষ্টা করুন'),
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
