
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'player_profile_screen.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  static const Color background = Color(0xFF080D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);
  static const Color muted = Color(0xFFABB5AF);

  final SupabaseClient supabase = Supabase.instance.client;

  bool loading = true;
  String? error;

  List<LeaderboardPlayer> players = [];
  List<RankInfo> ranks = [];

  @override
  void initState() {
    super.initState();
    loadLeaderboard();
  }

  // =========================================
  // LOAD LEADERBOARD
  // =========================================

  Future<void> loadLeaderboard() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final results = await Future.wait([
        supabase
            .from('profiles')
            .select(
              'id, display_name, avatar_url, xp, total_points, is_banned',
            )
            .eq('is_banned', false)
            .order('total_points', ascending: false)
            .order('xp', ascending: false)
            .order('display_name', ascending: true),

        supabase
            .from('quiz_ranks')
            .select('rank_name, min_xp, image_url, sort_order')
            .order('sort_order', ascending: true),
      ]);

      final profileRows =
          List<Map<String, dynamic>>.from(results[0] as List);

      final rankRows =
          List<Map<String, dynamic>>.from(results[1] as List);

      final loadedRanks = rankRows.map((row) {
        return RankInfo(
          name: (row['rank_name'] ?? 'Beginner').toString(),
          minXp: (row['min_xp'] as num?)?.toInt() ?? 0,
          imageUrl: (row['image_url'] ?? '').toString(),
          sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
        );
      }).toList();

      final loadedPlayers = profileRows
          .where((row) {
            // ব্যান করা অ্যাকাউন্ট কখনো দেখানো হবে না।
            final banned = row['is_banned'] == true;

            final name =
                (row['display_name'] ?? '').toString().trim();

            return !banned && name.isNotEmpty;
          })
          .map((row) {
            final xp = (row['xp'] as num?)?.toInt() ?? 0;

            return LeaderboardPlayer(
              id: row['id'].toString(),
              name: row['display_name'].toString(),
              avatarUrl: (row['avatar_url'] ?? '').toString(),
              xp: xp,
              points: (row['total_points'] as num?)?.toInt() ?? 0,
              rank: findRank(xp, loadedRanks),
            );
          })
          .toList();

      if (!mounted) return;

      setState(() {
        ranks = loadedRanks;
        players = loadedPlayers;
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

  // =========================================
  // FIND PLAYER RANK
  // =========================================

  RankInfo findRank(int xp, List<RankInfo> rankList) {
    RankInfo? selected;

    for (final rank in rankList) {
      if (xp >= rank.minXp) {
        if (selected == null || rank.minXp > selected.minXp) {
          selected = rank;
        }
      }
    }

    return selected ??
        const RankInfo(
          name: 'Beginner',
          minXp: 0,
          imageUrl: '',
          sortOrder: 0,
        );
  }

  // =========================================
  // OPEN PLAYER PROFILE
  // =========================================

  void openPlayer(LeaderboardPlayer player, int position) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerProfileScreen(
          playerId: player.id,
          leaderboardPosition: position,
        ),
      ),
    );
  }

  // =========================================
  // FORMAT POINTS
  // =========================================

  String formatPoints(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
  }

  // =========================================
  // MAIN BUILD
  // =========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: green,
                ),
              )
            : error != null
                ? _errorView()
                : RefreshIndicator(
                    color: green,
                    backgroundColor: surface,
                    onRefresh: loadLeaderboard,
                    child: _mainContent(),
                  ),
      ),
    );
  }

  // =========================================
  // MAIN SCROLL CONTENT
  // =========================================

  Widget _mainContent() {
    return CustomScrollView(
      key: const PageStorageKey<String>('leaderboard_scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [

        // HEADER
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
          sliver: SliverToBoxAdapter(
            child: _header(),
          ),
        ),

        // DIVIDER
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 30, 16, 26),
          sliver: SliverToBoxAdapter(
            child: _sectionDivider(),
          ),
        ),

        // TOP 3 TITLE
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: _championsTitle(),
          ),
        ),

        // TOP 3 CARDS
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 22, 12, 28),
          sliver: SliverToBoxAdapter(
            child: players.isEmpty
                ? _emptyPlayers()
                : _championsSection(),
          ),
        ),

        // DIVIDER
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverToBoxAdapter(
            child: _sectionDivider(),
          ),
        ),

        // ALL PLAYERS HEADING
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverToBoxAdapter(
            child: _rankingHeading(),
          ),
        ),

        // ALL PLAYERS LIST
        if (players.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 22, 12, 0),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _playerRow(
                      players[index],
                      index + 1,
                    ),
                  );
                },
                childCount: players.length,
              ),
            ),
          ),

        // EMPTY LIST MESSAGE
        if (players.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _emptyRanking(),
            ),
          ),

        // TOTAL PLAYERS
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: Text(
                'মোট ${players.length} জন খেলোয়াড়',
                style: const TextStyle(
                  color: muted,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================
  // HEADER
  // =========================================

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'LEADERBOARD',
                style: TextStyle(
                  color: green,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'TOP PLAYERS · ALL TIME',
                style: TextStyle(
                  color: muted,
                  fontSize: 16,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: green.withOpacity(0.12),
            borderRadius: BorderRadius.circular(30),
          ),
          child: const Text(
            'ALL TIME',
            style: TextStyle(
              color: green,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // =========================================
  // DIVIDER
  // =========================================

  Widget _sectionDivider() {
    return Container(
      height: 1,
      color: const Color(0xFF29352E),
    );
  }

  // =========================================
  // TOP 3 TITLE
  // =========================================

  Widget _championsTitle() {
    return const Row(
      children: [
        Text(
          '🏆',
          style: TextStyle(fontSize: 25),
        ),
        SizedBox(width: 9),
        Text(
          'TOP 3 CHAMPIONS',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // =========================================
  // TOP 3 SECTION
  // =========================================

  Widget _championsSection() {
    final count = players.length >= 3 ? 3 : players.length;

    if (count == 1) {
      return Row(
        children: [
          const Spacer(),
          SizedBox(
            width: 170,
            child: _championCard(players[0], 1),
          ),
          const Spacer(),
        ],
      );
    }

    if (count == 2) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _championCard(players[0], 1),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _championCard(players[1], 2),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _championCard(players[1], 2),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _championCard(players[0], 1),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: _championCard(players[2], 3),
        ),
      ],
    );
  }

  // =========================================
  // CHAMPION CARD
  // =========================================

  Widget _championCard(
    LeaderboardPlayer player,
    int position,
  ) {
    final bool isFirst = position == 1;

    final Color medalColor = position == 1
        ? const Color(0xFFFFD600)
        : position == 2
            ? const Color(0xFFC0C0C0)
            : const Color(0xFFCD7F32);

    final String medal = position == 1
        ? '👑'
        : position == 2
            ? '🥈'
            : '🥉';

    return GestureDetector(
      onTap: () => openPlayer(player, position),
      child: Container(
        constraints: const BoxConstraints(
          minHeight: 270,
        ),
        padding: const EdgeInsets.fromLTRB(7, 14, 7, 15),
        decoration: BoxDecoration(
          color: isFirst
              ? const Color(0xFF252F20)
              : const Color(0xFF17211B),
          borderRadius: BorderRadius.circular(23),
          border: isFirst
              ? Border.all(
                  color: const Color(0xFFFFD600).withOpacity(0.22),
                  width: 1,
                )
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  medal,
                  style: TextStyle(
                    fontSize: isFirst ? 27 : 23,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '$position',
                  style: TextStyle(
                    color: medalColor,
                    fontSize: isFirst ? 30 : 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Container(
              width: isFirst ? 96 : 84,
              height: isFirst ? 96 : 84,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: medalColor,
                  width: 4,
                ),
              ),
              child: _avatar(
                player.avatarUrl,
                iconSize: 38,
              ),
            ),

            const SizedBox(height: 13),

            Text(
              player.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 12),

            // শুধু Rank Name, Rank Image নয়।
            Container(
              constraints: const BoxConstraints(
                maxWidth: double.infinity,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: medalColor.withOpacity(0.13),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Text(
                player.rank.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: medalColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: 13),

            Text(
              formatPoints(player.points),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 5),

            const Text(
              'Points',
              style: TextStyle(
                color: muted,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================
  // ALL PLAYERS HEADING
  // =========================================

  Widget _rankingHeading() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            'ALL PLAYERS RANKING',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: green,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        SizedBox(width: 8),
        Text(
          'ALL PLAYERS',
          style: TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // =========================================
  // INDIVIDUAL PLAYER ROW
  // =========================================

  Widget _playerRow(
    LeaderboardPlayer player,
    int position,
  ) {
    return Material(
      color: const Color(0xFF151E18),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => openPlayer(player, position),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 13,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 25,
                child: Text(
                  '$position',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),

              const SizedBox(width: 9),

              _avatar(
                player.avatarUrl,
                size: 58,
                iconSize: 28,
                backgroundColor: const Color(0xFF263D31),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      player.rank.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: green,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 7),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPoints(player.points),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 5),

                  const Text(
                    'Points',
                    style: TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================
  // PLAYER AVATAR
  // =========================================

  Widget _avatar(
    String url, {
    double size = 80,
    double iconSize = 38,
    Color backgroundColor = const Color(0xFF202C25),
  }) {
    final imageUrl = url.trim();

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: backgroundColor,
        child: imageUrl.isNotEmpty
            ? Image.network(
                imageUrl,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) {
                  return _avatarFallback(iconSize);
                },
              )
            : _avatarFallback(iconSize),
      ),
    );
  }

  Widget _avatarFallback(double iconSize) {
    return Center(
      child: Icon(
        Icons.person_outline,
        color: const Color(0xFFE6EEE9),
        size: iconSize,
      ),
    );
  }

  // =========================================
  // EMPTY TOP 3
  // =========================================

  Widget _emptyPlayers() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 35),
      child: Column(
        children: [
          Icon(
            Icons.emoji_events_outlined,
            color: green,
            size: 55,
          ),
          SizedBox(height: 15),
          Text(
            'এখনো কোনো খেলোয়াড় নেই',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // =========================================
  // EMPTY RANKING
  // =========================================

  Widget _emptyRanking() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 25),
      child: Center(
        child: Text(
          'Ranking দেখানোর মতো কোনো খেলোয়াড় নেই।',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: muted,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  // =========================================
  // ERROR VIEW
  // =========================================

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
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
              'Leaderboard লোড করা যায়নি',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 9),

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
              onPressed: loadLeaderboard,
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

// =============================================
// LEADERBOARD PLAYER MODEL
// =============================================

class LeaderboardPlayer {
  final String id;
  final String name;
  final String avatarUrl;
  final int xp;
  final int points;
  final RankInfo rank;

  const LeaderboardPlayer({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.xp,
    required this.points,
    required this.rank,
  });
}

// =============================================
// RANK MODEL
// =============================================

class RankInfo {
  final String name;
  final int minXp;
  final String imageUrl;
  final int sortOrder;

  const RankInfo({
    required this.name,
    required this.minXp,
    required this.imageUrl,
    required this.sortOrder,
  });
}
