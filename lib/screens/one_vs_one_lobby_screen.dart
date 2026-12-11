
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  StreamSubscription? _roomSubscription;
  StreamSubscription? _playersSubscription;

  Map<String, dynamic>? _room;
  List<Map<String, dynamic>> _players = [];

  bool _loading = true;
  bool _updatingReady = false;
  String? _error;

  static const Color bg = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);

  String get currentUserId => supabase.auth.currentUser!.id;

  bool get myReady {
    final me = _players.where(
      (p) => p['user_id'] == currentUserId,
    );
    return me.isNotEmpty && me.first['is_ready'] == true;
  }

  bool get bothPlayersReady =>
      _players.length == 2 &&
      _players.every((p) => p['is_ready'] == true);

  @override
  void initState() {
    super.initState();
    _loadLobby();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    _playersSubscription?.cancel();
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
        _room = room;
        _players = List<Map<String, dynamic>>.from(players);
        _loading = false;
      });

      _checkRoomStatus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'রুমের তথ্য লোড করা যায়নি।';
      });
    }
  }

  void _subscribeRealtime() {
    _roomSubscription = supabase
        .from('one_vs_one_rooms')
        .stream(primaryKey: ['id'])
        .eq('id', widget.roomId)
        .listen((rows) {
      if (!mounted || rows.isEmpty) return;

      setState(() {
        _room = rows.first;
      });

      _checkRoomStatus();
    });

    _playersSubscription = supabase
        .from('one_vs_one_players')
        .stream(primaryKey: ['id'])
        .eq('room_id', widget.roomId)
        .order('joined_at')
        .listen((rows) {
      if (!mounted) return;

      setState(() {
        _players = List<Map<String, dynamic>>.from(rows);
      });

      _checkRoomStatus();
    });
  }

  void _checkRoomStatus() {
    if (!mounted || _room == null) return;

    if (_room!['status'] == 'in_progress') {
      // Quiz Screen পরবর্তী ধাপে যুক্ত করা হবে।
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('দুজন প্রস্তুত! ম্যাচ শুরু হয়েছে।'),
        ),
      );
    } else if (_room!['status'] == 'expired') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('এই রুমের মেয়াদ শেষ হয়েছে।'),
        ),
      );
    }
  }

  Future<void> _toggleReady() async {
    if (_updatingReady) return;

    setState(() => _updatingReady = true);

    try {
      await supabase.rpc(
        'set_one_vs_one_ready',
        params: {
          'p_room_id': widget.roomId,
          'p_is_ready': !myReady,
        },
      );

      if (!mounted) return;
    } on PostgrestException catch (e) {
      if (mounted) {
        _showMessage('READY পরিবর্তন করা যায়নি: ${e.message}');
      }
    } catch (_) {
      if (mounted) {
        _showMessage('সমস্যা হয়েছে। আবার চেষ্টা করুন।');
      }
    } finally {
      if (mounted) {
        setState(() => _updatingReady = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _playerCard(Map<String, dynamic>? player, int number) {
    final isMe = player?['user_id'] == currentUserId;
    final ready = player?['is_ready'] == true;

    final nickname = player?['nickname']?.toString() ??
        'অপেক্ষা করা হচ্ছে';

    final avatar = player?['avatar_url']?.toString();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ready ? green : Colors.white12,
          width: ready ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 35,
            backgroundColor: green.withOpacity(0.15),
            backgroundImage:
                avatar != null && avatar.isNotEmpty
                    ? NetworkImage(avatar)
                    : null,
            child: avatar == null || avatar.isEmpty
                ? const Icon(
                    Icons.person,
                    color: green,
                    size: 36,
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            nickname,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            player == null
                ? 'WAITING FOR PLAYER'
                : isMe
                    ? 'YOU'
                    : 'OPPONENT',
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 10,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: ready
                  ? green.withOpacity(0.15)
                  : Colors.white10,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              player == null
                  ? 'WAITING'
                  : ready
                      ? 'READY'
                      : 'NOT READY',
              style: TextStyle(
                color: ready ? green : Colors.white54,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final creator = _players.isNotEmpty ? _players[0] : null;
    final opponent = _players.length > 1 ? _players[1] : null;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: const Text(
          'ONLINE 1VS1',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: green),
              )
            : _error != null
                ? Center(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),
                        const Text(
                          'MATCH LOBBY',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: green,
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                        const SizedBox(height: 7),
                        const Text(
                          'আপনার বন্ধুর জন্য অপেক্ষা করুন',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white60,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 25),

                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              const Text(
                                'ROOM CODE',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                  letterSpacing: 2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SelectableText(
                                widget.roomCode,
                                style: const TextStyle(
                                  color: green,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 8,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(
                                      text: widget.roomCode,
                                    ),
                                  );
                                  _showMessage('Room Code কপি হয়েছে।');
                                },
                                icon: const Icon(
                                  Icons.copy,
                                  size: 16,
                                  color: green,
                                ),
                                label: const Text(
                                  'COPY ROOM CODE',
                                  style: TextStyle(color: green),
                                ),
                              ),
                              const Text(
                                'Room তৈরির ৩০ মিনিট পর মেয়াদ শেষ হবে।',
                                style: TextStyle(
                                  color: Colors.orangeAccent,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 25),

                        Row(
                          children: [
                            Expanded(child: _playerCard(creator, 1)),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 9),
                              child: Text(
                                'VS',
                                style: TextStyle(
                                  color: green,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Expanded(child: _playerCard(opponent, 2)),
                          ],
                        ),

                        const SizedBox(height: 25),

                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: surface,
                            borderRadius: BorderRadius.circular(14),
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
                              const SizedBox(height: 12),
                              _rule(
                                'Questions',
                                '${_room?['question_count'] ?? '-'}',
                              ),
                              _rule(
                                'Time per question',
                                '${_room?['seconds_per_question'] ?? '-'} seconds',
                              ),
                              _rule(
                                'Selected modes',
                                (_room?['selected_modes'] as List?)
                                        ?.join(', ') ??
                                    '-',
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 25),

                        SizedBox(
                          height: 55,
                          child: ElevatedButton(
                            onPressed: _players.any(
                                      (p) => p['user_id'] == currentUserId,
                                    ) &&
                                    _room?['status'] != 'in_progress' &&
                                    !_updatingReady
                                ? _toggleReady
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  myReady ? Colors.orange : green,
                              foregroundColor: bg,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: _updatingReady
                                ? const CircularProgressIndicator(
                                    color: bg,
                                  )
                                : Text(
                                    myReady ? 'CANCEL READY' : 'START',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        Text(
                          bothPlayersReady
                              ? 'দুজনই প্রস্তুত। ম্যাচ শুরু হচ্ছে!'
                              : 'ম্যাচ শুরু করতে দুজনকেই START চাপতে হবে।',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _rule(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: Colors.white60),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
