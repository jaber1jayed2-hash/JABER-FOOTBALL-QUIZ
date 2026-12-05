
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
            return (row['display_name'] ?? '')
                .toString()
                .trim()
                .isNotEmpty;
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

  String formatPoints(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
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
                : RefreshIndicator(
                    color: green,
                    backgroundColor: surface,
                    onRefresh: loadLeaderboard,
                    child: _mainContent(),
                  ),
      ),
    );
  }

  Widget _mainContent() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 28),
      children: [
        _header(),

        const SizedBox(height: 30),

        _sectionDivider(),

        const SizedBox(height: 26),

        _championsTitle(),

        const SizedBox(height: 22),

        if (players.isEmpty)
          _emptyPlayers()
        else
          _championsSection(),

        const SizedBox(height: 28),

        _sectionDivider(),

        const SizedBox(height: 24),

        _rankingHeading(),

        const SizedBox(height: 22),

        if (players.isNotEmpty)
          ...List.generate(players.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _playerRow(
                players[index],
                index + 1,
              ),
            );
          }),

        const SizedBox(height: 14),

        if (players.isNotEmpty)
          Center(
            child: Text(
              'মোট ${players.length} জন খেলোয়াড়',
              style: const TextStyle(
                color: muted,
                fontSize: 14,
              ),
            ),
          ),
      ],
    );
  }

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

  Widget _sectionDivider() {
    return Container(
      height: 1,
      color: const Color(0xFF29352E),
    );
  }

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

  Widget _championsSection() {
    if (players.length < 3) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(players.length, (index) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _championCard(
                players[index],
                index + 1,
              ),
            ),
          );
        }),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        constraints: const BoxConstraints(minHeight: 300),
        padding: const EdgeInsets.fromLTRB(9, 14, 9, 15),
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
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  medal,
                  style: TextStyle(
                    fontSize: isFirst ? 30 : 24,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$position',
                  style: TextStyle(
                    color: medalColor,
                    fontSize: isFirst ? 32 : 27,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Container(
              width: isFirst ? 104 : 90,
              height: isFirst ? 104 : 90,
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
                iconSize: 42,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              player.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 12),

            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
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
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: 10),

            _rankImage(
              player.rank.imageUrl,
              medalColor,
            ),

            const SizedBox(height: 10),

            Text(
              formatPoints(player.points),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 6),

            const Text(
              'Points',
              style: TextStyle(
                color: muted,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rankImage(String url, Color color) {
    if (url.trim().isEmpty) {
      return Text(
        'Rank Image',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontSize: 14,
        ),
      );
    }

    return SizedBox(
      height: 42,
      width: 64,
      child: Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) {
          return Text(
            'Rank Image',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color,
              fontSize: 13,
            ),
          );
        },
      ),
    );
  }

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
            fontSize: 14,
          ),
        ),
      ],
    );
  }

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
                size: 65,
                iconSize: 29,
                backgroundColor: const Color(0xFF263D31),
              ),

              const SizedBox(width: 13),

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
                        fontSize: 18,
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
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPoints(player.points),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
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
            ],
          ),
        ),
      ),
    );
  }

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

  Widget _emptyPlayers() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 60),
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
