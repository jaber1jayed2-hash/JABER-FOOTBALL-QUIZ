import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'one_vs_one_lobby_screen.dart';

class OneVsOneQuizScreen extends StatefulWidget {
  final String roomId;

  const OneVsOneQuizScreen({
    super.key,
    required this.roomId,
  });

  @override
  State<OneVsOneQuizScreen> createState() =>
      _OneVsOneQuizScreenState();
}

class _OneVsOneQuizScreenState
    extends State<OneVsOneQuizScreen> {
  final supabase = Supabase.instance.client;

  static const Color bg = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);

  List<Map<String, dynamic>> questions = [];

  int currentIndex = 0;
  int remainingSeconds = 0;
  int questionTime = 20;
  int totalPoints = 0;
  int lastQuestionPoints = 0;

  String? selectedOption;

  bool loading = true;
  bool submitting = false;
  bool answered = false;
  bool finished = false;

  Timer? _timer;

  Map<String, dynamic>? get currentQuestion {
    if (questions.isEmpty || currentIndex >= questions.length) {
      return null;
    }
    return questions[currentIndex];
  }

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final room = await supabase
          .from('one_vs_one_rooms')
          .select('seconds_per_question, status')
          .eq('id', widget.roomId)
          .single();

      if (room['status'] != 'in_progress') {
        throw Exception('ম্যাচ এখনো শুরু হয়নি।');
      }

      final configuredTime =
          (room['seconds_per_question'] as num?)?.toInt() ?? 0;

      if (configuredTime <= 0) {
        throw Exception('ম্যাচের সময় নির্ধারণ করা নেই।');
      }

      final result = await supabase.rpc(
        'get_one_vs_one_match_questions',
        params: {'p_room_id': widget.roomId},
      );

      final loaded = List<Map<String, dynamic>>.from(
        (result as List).map(
          (item) => Map<String, dynamic>.from(item),
        ),
      );

      if (!mounted) return;

      if (loaded.isEmpty) {
        setState(() => loading = false);
        _showMessage('এই ম্যাচে কোনো প্রশ্ন পাওয়া যায়নি।');
        return;
      }

      setState(() {
        questionTime = configuredTime;
        questions = loaded;
        loading = false;
      });

      _startTimer();
    } catch (e) {
      if (!mounted) return;

      setState(() => loading = false);
      _showMessage('প্রশ্ন লোড করা যায়নি: $e');
    }
  }

  void _startTimer() {
    _timer?.cancel();

    setState(() {
      remainingSeconds = questionTime;
    });

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (timer) {
        if (!mounted || answered || finished || submitting) {
          timer.cancel();
          return;
        }

        if (remainingSeconds <= 1) {
          timer.cancel();

          setState(() {
            remainingSeconds = 0;
          });

          _submitAnswer(null);
        } else {
          setState(() {
            remainingSeconds--;
          });
        }
      },
    );
  }

  void _selectOption(String option) {
    if (answered || submitting || finished) return;

    setState(() {
      selectedOption = option;
    });
  }

  Future<void> _submitAnswer(String? option) async {
    if (answered || submitting || finished) return;

    _timer?.cancel();

    setState(() {
      submitting = true;
    });

    try {
      final question = currentQuestion;

      if (question == null) {
        throw Exception('প্রশ্ন পাওয়া যায়নি।');
      }

      final result = await supabase.rpc(
        'submit_one_vs_one_answer',
        params: {
          'p_room_id': widget.roomId,
          'p_question_id': question['question_id'].toString(),
          'p_selected_option': option ?? '',
        },
      );

      final response = Map<String, dynamic>.from(result as Map);

      if (response['success'] != true) {
        throw Exception(
          response['message'] ?? 'উত্তর জমা দেওয়া যায়নি।',
        );
      }

      final earnedPoints =
          (response['points'] as num?)?.toInt() ?? 0;

      if (!mounted) return;

      setState(() {
        answered = true;
        submitting = false;
        selectedOption = option;
        lastQuestionPoints = earnedPoints;
        totalPoints += earnedPoints;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        submitting = false;
      });

      _showMessage('উত্তর জমা হয়নি: $e');

      // Allow retry after a temporary network/RPC error.
      _startTimer();
    }
  }

  void _nextQuestion() {
    if (!answered || finished) return;

    if (currentIndex + 1 >= questions.length) {
      _finishQuiz();
      return;
    }

    setState(() {
      currentIndex++;
      selectedOption = null;
      answered = false;
      submitting = false;
      lastQuestionPoints = 0;
    });

    _startTimer();
  }

  void _finishQuiz() {
    if (finished) return;

    _timer?.cancel();

    setState(() {
      finished = true;
    });

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OneVsOneQuizCompleteScreen(
          roomId: widget.roomId,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Supports both Supabase JSONB formats:
  // Array:  ["Option 1", "Option 2", "Option 3", "Option 4"]
  // Object: {"A": "Option 1", "B": "Option 2", ...}
  List<String> _getOptions(dynamic rawOptions) {
    final options = <String>[];
    const keys = ['A', 'B', 'C', 'D'];

    // Array format
    if (rawOptions is List) {
      for (var i = 0; i < rawOptions.length && i < keys.length; i++) {
        final value = rawOptions[i];

        if (value == null) continue;

        final text = value.toString().trim();

        if (text.isEmpty) continue;

        options.add('${keys[i]}. $text');
      }

      return options;
    }

    // Object format
    if (rawOptions is Map) {
      for (final key in keys) {
        final dynamic value = rawOptions[key] ??
            rawOptions[key.toLowerCase()] ??
            rawOptions[key.toUpperCase()];

        if (value == null) continue;

        final text = value.toString().trim();

        if (text.isEmpty) continue;

        options.add('$key. $text');
      }
    }

    return options;
  }

  String _optionKey(String option) {
    return option.split('.').first.trim();
  }

  Widget _optionCard(String option) {
    final key = _optionKey(option);
    final isSelected = selectedOption == key;

    return GestureDetector(
      onTap: answered || submitting
          ? null
          : () => _selectOption(key),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? green.withOpacity(0.18)
              : surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? green : Colors.white12,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              height: 34,
              width: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? green : Colors.white10,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                key,
                style: TextStyle(
                  color: isSelected ? bg : Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                option.substring(option.indexOf('.') + 1).trim(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, color: green),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final question = currentQuestion;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'ONLINE 1VS1 QUIZ',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: loading
            ? const Center(
                child: CircularProgressIndicator(color: green),
              )
            : questions.isEmpty
                ? _emptyScreen()
                : _quizBody(question!),
      ),
    );
  }

  Widget _emptyScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.quiz_outlined,
              color: green,
              size: 55,
            ),
            const SizedBox(height: 15),
            const Text(
              'প্রশ্ন পাওয়া যায়নি',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('ফিরে যান'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quizBody(Map<String, dynamic> question) {
    final options = _getOptions(question['options']);
    final imageUrl = question['image_url']?.toString();
    final progress = (currentIndex + 1) / questions.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'QUESTION ${currentIndex + 1}/${questions.length}',
                style: const TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              Text(
                'POINTS: $totalPoints',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation(green),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Text(
                  'TIME LEFT',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$remainingSeconds',
                  style: TextStyle(
                    color: remainingSeconds <= 5
                        ? Colors.orangeAccent
                        : green,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'প্রতি প্রশ্নে $questionTime সেকেন্ড',
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          if (imageUrl != null && imageUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.network(
                imageUrl,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const SizedBox.shrink(),
              ),
            ),
          if (imageUrl != null && imageUrl.isNotEmpty)
            const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(
              question['question_bn']?.toString() ??
                  'প্রশ্ন পাওয়া যায়নি',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ...options.map(_optionCard),
          if (!answered) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: selectedOption == null || submitting
                    ? null
                    : () => _submitAnswer(selectedOption),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: bg,
                  disabledBackgroundColor: Colors.white12,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: submitting
                    ? const CircularProgressIndicator(color: bg)
                    : const Text(
                        'SUBMIT ANSWER',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ],
          if (answered) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: green.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'আপনার উত্তর জমা হয়েছে। '
                'এই প্রশ্নে পেয়েছেন $lastQuestionPoints পয়েন্ট।',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _nextQuestion,
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: bg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  currentIndex + 1 == questions.length
                      ? 'FINISH MATCH'
                      : 'NEXT QUESTION',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --------------------------------------------------
// TWO PLAYER RESULT SCREEN
// --------------------------------------------------

class OneVsOneQuizCompleteScreen extends StatefulWidget {
  final String roomId;

  const OneVsOneQuizCompleteScreen({
    super.key,
    required this.roomId,
  });

  @override
  State<OneVsOneQuizCompleteScreen> createState() =>
      _OneVsOneQuizCompleteScreenState();
}

class _OneVsOneQuizCompleteScreenState
    extends State<OneVsOneQuizCompleteScreen> {
  final supabase = Supabase.instance.client;

  static const Color bg = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);

  Timer? _pollTimer;
  Timer? _rematchTimer;

  Map<String, dynamic>? result;
  bool loading = true;
  bool checking = false;
  String? error;

  bool rematchRequested = false;
  bool rematchLoading = false;
  bool rematchNavigating = false;
  String? rematchMessage;

  String get currentUserId => supabase.auth.currentUser!.id;

  bool get matchCompleted =>
      result?['result_status'] == 'completed' ||
      result?['result_status'] == 'draw';

  List<Map<String, dynamic>> get players {
    final raw = result?['players'];

    if (raw is! List) return [];

    return raw
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadResult();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _loadResult(),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _rematchTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadResult() async {
    if (checking || matchCompleted) return;

    checking = true;

    try {
      final response = await supabase.rpc(
        'get_one_vs_one_match_result',
        params: {'p_room_id': widget.roomId},
      );

      final data = Map<String, dynamic>.from(response as Map);

      if (!mounted) return;

      setState(() {
        result = data;
        loading = false;
        error = null;
      });

      if (matchCompleted) {
        _pollTimer?.cancel();
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        error = e.toString();
      });
    } finally {
      checking = false;
    }
  }

  Map<String, dynamic>? get myResult {
    for (final player in players) {
      if (player['user_id']?.toString() == currentUserId) {
        return player;
      }
    }
    return null;
  }

  Map<String, dynamic>? get opponentResult {
    for (final player in players) {
      if (player['user_id']?.toString() != currentUserId) {
        return player;
      }
    }
    return null;
  }

  String get outcome {
    if (!matchCompleted) return 'WAITING';

    if (result?['result_status'] == 'draw') {
      return 'DRAW';
    }

    if (result?['winner_user_id']?.toString() == currentUserId) {
      return 'VICTORY';
    }

    return 'DEFEAT';
  }

  Future<void> _requestRematch({bool isAutomaticCheck = false}) async {
    if (!matchCompleted || rematchNavigating || rematchLoading) return;

    if (!isAutomaticCheck && !rematchRequested) {
      setState(() {
        rematchLoading = true;
        rematchMessage = null;
      });
    } else {
      rematchLoading = true;
    }

    try {
      final response = await supabase.rpc(
        'request_one_vs_one_rematch',
        params: {'p_room_id': widget.roomId},
      );

      final data = Map<String, dynamic>.from(response as Map);
      if (!mounted) return;

      final status = data['status']?.toString();

      if (status == 'created') {
        final newRoomId = data['new_room_id']?.toString();
        final newRoomCode = data['new_room_code']?.toString();

        if (newRoomId == null || newRoomId.isEmpty ||
            newRoomCode == null || newRoomCode.isEmpty) {
          throw Exception('নতুন Room-এর তথ্য পাওয়া যায়নি।');
        }

        _rematchTimer?.cancel();

        setState(() {
          rematchRequested = true;
          rematchLoading = false;
          rematchNavigating = true;
          rematchMessage = 'দুজনেই রাজি হয়েছেন! নতুন ম্যাচ তৈরি হয়েছে।';
        });

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => OneVsOneLobbyScreen(
              roomId: newRoomId,
              roomCode: newRoomCode,
            ),
          ),
        );
        return;
      }

      if (status == 'waiting') {
        setState(() {
          rematchRequested = true;
          rematchLoading = false;
          rematchMessage =
              'আপনার সম্মতি সংরক্ষিত হয়েছে। প্রতিপক্ষ PLAY AGAIN চাপলে নতুন ম্যাচ শুরু হবে।';
        });

        _rematchTimer ??= Timer.periodic(
          const Duration(seconds: 4),
          (_) => _requestRematch(isAutomaticCheck: true),
        );
        return;
      }

      throw Exception(
        data['message']?.toString() ?? 'Rematch অনুরোধ সম্পন্ন করা যায়নি।',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        rematchLoading = false;
        rematchMessage = 'সমস্যা হয়েছে: $e';
      });

      if (!isAutomaticCheck) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rematch শুরু করা যায়নি: $e')),
        );
      }
    } finally {
      rematchLoading = false;
    }
  }

  Future<void> _copyResult() async {
    final me = myResult;
    final opponent = opponentResult;

    if (me == null || opponent == null) return;

    final text = [
      'JABER FOOTBALL QUIZ - 1VS1 RESULT',
      '',
      '${me['nickname']}: ${me['total_points']} points',
      '${opponent['nickname']}: ${opponent['total_points']} points',
      '',
      'Result: $outcome',
    ].join('\n');

    await Clipboard.setData(ClipboardData(text: text));

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Result কপি হয়েছে! এখন Share করতে পারবেন।'),
      ),
    );
  }

  Widget _statRow(String title, dynamic myValue, dynamic opponentValue) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$myValue',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '$opponentValue',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _playerHeader(Map<String, dynamic>? player) {
    final nickname =
        player?['nickname']?.toString() ?? 'Player';

    final avatar = player?['avatar_url']?.toString();

    final points =
        (player?['total_points'] as num?)?.toInt() ?? 0;

    return Expanded(
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: Colors.white10,
            backgroundImage:
                avatar != null && avatar.isNotEmpty
                    ? NetworkImage(avatar)
                    : null,
            child: avatar == null || avatar.isEmpty
                ? const Icon(
                    Icons.person,
                    color: Colors.white70,
                    size: 35,
                  )
                : null,
          ),
          const SizedBox(height: 10),
          Text(
            nickname,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '$points PTS',
            style: const TextStyle(
              color: green,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _waitingScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.hourglass_top_rounded,
              color: green,
              size: 75,
            ),
            const SizedBox(height: 22),
            const Text(
              'WAITING FOR OPPONENT',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: green,
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 15),
            const Text(
              'আপনার সব উত্তর জমা হয়েছে। '
              'প্রতিপক্ষের ম্যাচ শেষ হওয়ার অপেক্ষা করুন।\n\n'
              'প্রতিপক্ষ শেষ করলেই ফলাফল স্বয়ংক্রিয়ভাবে দেখানো হবে।',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 25),
            const CircularProgressIndicator(color: green),
            const SizedBox(height: 20),
            TextButton(
              onPressed: _loadResult,
              child: const Text(
                'CHECK RESULT',
                style: TextStyle(color: green),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultBody() {
    final me = myResult;
    final opponent = opponentResult;

    if (me == null || opponent == null) {
      return const Center(
        child: Text(
          'খেলোয়াড়ের ফলাফল পাওয়া যায়নি।',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    final totalQuestions =
        (result?['total_questions'] as num?)?.toInt() ?? 0;

    final isDraw = outcome == 'DRAW';
    final isWinner = outcome == 'VICTORY';

    final headline = isDraw
        ? 'MATCH DRAW'
        : isWinner
            ? 'YOU WIN!'
            : 'YOU LOST';

    final headlineColor =
        isDraw ? Colors.orangeAccent : green;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const SizedBox(height: 10),
          const Icon(
            Icons.emoji_events,
            color: green,
            size: 75,
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: TextStyle(
              color: headlineColor,
              fontSize: 29,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'MATCH COMPLETED • $totalQuestions QUESTIONS',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 11,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 28),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: green.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    _playerHeader(me),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        'VS',
                        style: TextStyle(
                          color: green,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    _playerHeader(opponent),
                  ],
                ),
                const SizedBox(height: 24),
                const Divider(color: Colors.white12),
                const SizedBox(height: 8),
                _statRow(
                  'TOTAL POINTS',
                  me['total_points'] ?? 0,
                  opponent['total_points'] ?? 0,
                ),
                _statRow(
                  'CORRECT',
                  me['correct_answers'] ?? 0,
                  opponent['correct_answers'] ?? 0,
                ),
                _statRow(
                  'WRONG',
                  me['wrong_answers'] ?? 0,
                  opponent['wrong_answers'] ?? 0,
                ),
                _statRow(
                  'SKIPPED',
                  me['skipped_answers'] ?? 0,
                  opponent['skipped_answers'] ?? 0,
                ),
                _statRow(
                  'ANSWERED',
                  me['total_answered'] ?? 0,
                  opponent['total_answered'] ?? 0,
                ),
              ],
            ),
          ),

          const SizedBox(height: 25),

          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: rematchRequested || rematchLoading
                  ? null
                  : _requestRematch,
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: bg,
                disabledBackgroundColor: green.withOpacity(0.35),
                disabledForegroundColor: bg.withOpacity(0.7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              child: rematchLoading
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        color: bg,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      rematchRequested ? 'WAITING FOR OPPONENT' : 'PLAY AGAIN',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),

          if (rematchMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: green.withOpacity(0.25)),
              ),
              child: Text(
                rematchMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  height: 1.5,
                  fontSize: 12,
                ),
              ),
            ),
          ],

          const SizedBox(height: 14),

          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _copyResult,
              icon: const Icon(Icons.share),
              label: const Text(
                'SHARE RESULT',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: bg,
              ),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton(
              onPressed: () {
                Navigator.popUntil(
                  context,
                  (route) => route.isFirst,
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
              ),
              child: const Text(
                'BACK TO HOME',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),

          const SizedBox(height: 20),
        ],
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
          '1VS1 MATCH RESULT',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: loading
            ? const Center(
                child: CircularProgressIndicator(color: green),
              )
            : matchCompleted
                ? _resultBody()
                : _waitingScreen(),
      ),
    );
  }
}
