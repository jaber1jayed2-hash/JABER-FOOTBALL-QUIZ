
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'one_vs_one_quiz_screen.dart';

class OneVsOneLobbyScreen extends StatefulWidget {
  final String roomId;
  final String roomCode;

  const OneVsOneLobbyScreen({
    super.key,
    required this.roomId,
    required this.roomCode,
  });

  @override
  State<OneVsOneLobbyScreen> createState() =>
      _OneVsOneLobbyScreenState();
}

class _OneVsOneLobbyScreenState
    extends State<OneVsOneLobbyScreen> {
  final supabase = Supabase.instance.client;

  static const Color bg = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);

  RealtimeChannel? _roomChannel;
  RealtimeChannel? _playersChannel;

  Map<String, dynamic>? _room;
  List<Map<String, dynamic>> _players = [];

  bool _loading = true;
  bool _updatingReady = false;
  bool _navigatedToQuiz = false;
  bool _expiredMessageShown = false;

  String? _error;

  String get currentUserId {
    return supabase.auth.currentUser!.id;
  }

  Map<String, dynamic>? get myPlayer {
    for (final player in _players) {
      if (player['user_id']?.toString() == currentUserId) {
        return player;
      }
    }
    return null;
  }

  bool get myReady {
    return myPlayer?['is_ready'] == true;
  }

  bool get bothPlayersReady {
    return _players.length == 2 &&
        _players.every((player) => player['is_ready'] == true);
  }

  @override
  void initState() {
    super.initState();
    _loadLobby();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    if (_roomChannel != null) {
      supabase.removeChannel(_roomChannel!);
    }

    if (_playersChannel != null) {
      supabase.removeChannel(_playersChannel!);
    }

    super.dispose();
  }

  Future<void> _loadLobby() async {
    try {
      final room = await supabase
          .from('one_vs_one_rooms')
          .select()
          .eq('id', widget.roomId)
          .single();

      final players = await supabase
          .from('one_vs_one_players')
          .select()
          .eq('room_id', widget.roomId)
          .order('joined_at');

      if (!mounted) return;

      setState(() {
        _room = Map<String, dynamic>.from(room);
        _players = List<Map<String, dynamic>>.from(
          players.map(
            (item) => Map<String, dynamic>.from(item),
          ),
        );
        _loading = false;
        _error = null;
      });

      _checkRoomStatus();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Lobby লোড করা যায়নি: $e';
      });
    }
  }

  void _subscribeRealtime() {
    _roomChannel = supabase
        .channel('one_vs_one_room_${widget.roomId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'one_vs_one_rooms',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.roomId,
          ),
          callback: (payload) {
            if (!mounted) return;

            final updated = payload.newRecord;

            if (updated.isNotEmpty) {
              setState(() {
                _room = Map<String, dynamic>.from(updated);
              });
              _checkRoomStatus();
            } else {
              _loadLobby();
            }
          },
        )
        .subscribe();

    _playersChannel = supabase
        .channel('one_vs_one_players_${widget.roomId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'one_vs_one_players',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'room_id',
            value: widget.roomId,
          ),
          callback: (payload) {
            _loadPlayers();
          },
        )
        .subscribe();
  }

  Future<void> _loadPlayers() async {
    try {
      final players = await supabase
          .from('one_vs_one_players')
          .select()
          .eq('room_id', widget.roomId)
          .order('joined_at');

      if (!mounted) return;

      setState(() {
        _players = List<Map<String, dynamic>>.from(
          players.map(
            (item) => Map<String, dynamic>.from(item),
          ),
        );
      });

      _checkRoomStatus();
    } catch (_) {
      // Realtime refresh can retry on the next event.
    }
  }

  void _checkRoomStatus() {
    if (!mounted || _room == null || _navigatedToQuiz) {
      return;
    }

    final status = _room!['status']?.toString();

    if (status == 'in_progress') {
      _openQuizScreen();
      return;
    }

    if (status == 'expired' && !_expiredMessageShown) {
      _expiredMessageShown = true;
      _showMessage('এই Room-এর মেয়াদ শেষ হয়েছে।');
    }

    if (status == 'cancelled') {
      _showMessage('এই ম্যাচটি বাতিল করা হয়েছে।');
    }
  }

  void _openQuizScreen() {
    if (!mounted || _navigatedToQuiz) return;

    _navigatedToQuiz = true;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OneVsOneQuizScreen(
          roomId: widget.roomId,
        ),
      ),
    );
  }

  Future<void> _toggleReady() async {
    if (_updatingReady || _room == null) return;

    final status = _room!['status']?.toString();

    if (status != 'lobby' && status != 'ready') {
      _showMessage('এই Room-এ এখন READY দেওয়া যাবে না।');
      return;
    }

    if (_players.length != 2) {
      _showMessage('দুইজন খেলোয়াড় যুক্ত হওয়ার পর READY দিন।');
      return;
    }

    setState(() {
      _updatingReady = true;
    });

    try {
      final result = await supabase.rpc(
        'set_one_vs_one_ready',
        params: {
          'p_room_id': widget.roomId,
          'p_is_ready': !myReady,
        },
      );

      if (!mounted) return;

      if (result is Map && result['success'] == false) {
        _showMessage(
          result['message']?.toString() ??
              'READY আপডেট করা যায়নি।',
        );
      } else {
        _showMessage(
          myReady
              ? 'আপনি READY দিয়েছেন!'
              : 'আপনি READY বাতিল করেছেন।',
        );
      }

      await _loadLobby();
    } catch (e) {
      if (mounted) {
        _showMessage('সমস্যা হয়েছে: $e');
      }
    } finally {
      if (mounted) {
        setState(() {
          _updatingReady = false;
        });
      }
    }
  }

  void _copyRoomCode() {
    Clipboard.setData(
      ClipboardData(text: widget.roomCode),
    );

    _showMessage('Room Code কপি হয়েছে!');
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: surface,
        ),
      );
  }

  Future<void> _leaveLobby() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: surface,
        title: const Text(
          'Lobby থেকে বের হবেন?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'আপনি Lobby থেকে বের হতে চান?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('না'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'বের হন',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (shouldLeave == true && mounted) {
      Navigator.pop(context);
    }
  }

  String _modeName(String mode) {
    const names = {
      'general_mcq': 'General MCQ',
      'guess_player': 'Guess the Player',
      'guess_club': 'Guess the Club',
      'guess_country': 'Guess the Country',
      'guess_jersey': 'Guess the Jersey',
      'guess_stadium': 'Guess the Stadium',
      'guess_silhouette': 'Guess the Silhouette',
      'guess_clues': 'Guess by Clues',
    };

    return names[mode] ?? mode;
  }

  Widget _playerCard(Map<String, dynamic>? player, int number) {
    final isMe =
        player?['user_id']?.toString() == currentUserId;

    final ready = player?['is_ready'] == true;

    final nickname =
        player?['nickname']?.toString() ?? 'Waiting...';

    final avatarUrl = player?['avatar_url']?.toString();

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 18,
        ),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ready ? green : Colors.white12,
            width: ready ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 35,
              backgroundColor: Colors.white10,
              backgroundImage:
                  avatarUrl != null && avatarUrl.isNotEmpty
                      ? NetworkImage(avatarUrl)
                      : null,
              child: avatarUrl == null || avatarUrl.isEmpty
                  ? const Icon(
                      Icons.person,
                      color: Colors.white70,
                      size: 35,
                    )
                  : null,
            ),
            const SizedBox(height: 12),
            Text(
              nickname,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            if (isMe)
              const Text(
                'YOU',
                style: TextStyle(
                  color: green,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: ready
                    ? green.withOpacity(0.15)
                    : Colors.white10,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                ready ? 'READY' : 'NOT READY',
                style: TextStyle(
                  color: ready ? green : Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomCodeCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: green.withOpacity(0.4)),
      ),
      child: Column(
        children: [
          const Text(
            'ROOM CODE',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              letterSpacing: 2,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.roomCode,
                style: const TextStyle(
                  color: green,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                onPressed: _copyRoomCode,
                icon: const Icon(
                  Icons.copy,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
          const Text(
            'বন্ধুকে এই কোডটি দিয়ে Join করতে বলুন',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _matchRules() {
    final room = _room ?? {};

    final count =
        (room['question_count'] as num?)?.toInt() ?? 0;

    final seconds =
        (room['seconds_per_question'] as num?)?.toInt() ?? 0;

    final modes = List<String>.from(
      room['selected_modes'] ?? [],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MATCH RULES',
            style: TextStyle(
              color: green,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 16),
          _ruleRow(
            Icons.quiz_outlined,
            'Total Questions',
            '$count',
          ),
          const SizedBox(height: 12),
          _ruleRow(
            Icons.timer_outlined,
            'Time Per Question',
            '$seconds Seconds',
          ),
          const SizedBox(height: 12),
          _ruleRow(
            Icons.category_outlined,
            'Selected Modes',
            '${modes.length}',
          ),
          if (modes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: modes.map((mode) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: green.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _modeName(mode),
                    style: const TextStyle(
                      color: green,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ruleRow(
    IconData icon,
    String title,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, color: green, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _readyStatus() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.people_alt_outlined,
            color: green,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _players.length < 2
                  ? 'বন্ধুর Join করার অপেক্ষায়...'
                  : bothPlayersReady
                      ? 'দুজনই READY! ম্যাচ শুরু হচ্ছে...'
                      : 'দুজন খেলোয়াড় READY হলে ম্যাচ শুরু হবে।',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLobby() {
    final firstPlayer =
        _players.isNotEmpty ? _players[0] : null;

    final secondPlayer =
        _players.length > 1 ? _players[1] : null;

    return RefreshIndicator(
      color: green,
      backgroundColor: surface,
      onRefresh: _loadLobby,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            const Text(
              'ONLINE 1VS1',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: green,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'MATCH LOBBY',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 24),

            _roomCodeCard(),

            const SizedBox(height: 22),

            const Text(
              'PLAYERS',
              style: TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                _playerCard(firstPlayer, 1),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'VS',
                    style: TextStyle(
                      color: green,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                _playerCard(secondPlayer, 2),
              ],
            ),

            const SizedBox(height: 22),

            _readyStatus(),

            const SizedBox(height: 22),

            _matchRules(),

            const SizedBox(height: 24),

            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: _players.length == 2 &&
                        !_updatingReady
                    ? _toggleReady
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      myReady ? Colors.orangeAccent : green,
                  foregroundColor: bg,
                  disabledBackgroundColor: Colors.white12,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _updatingReady
                    ? const CircularProgressIndicator(
                        color: bg,
                      )
                    : Text(
                        myReady ? 'CANCEL READY' : 'I AM READY',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: _leaveLobby,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Colors.white24),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: const Text('LEAVE LOBBY'),
              ),
            ),

            const SizedBox(height: 18),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'JABER FOOTBALL QUIZ',
          style: TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: green,
                ),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 15),
                          ElevatedButton(
                            onPressed: _loadLobby,
                            child: const Text('RETRY'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _buildLobby(),
      ),
    );
  }
}
