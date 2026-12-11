
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
    if (questions.isEmpty ||
        currentIndex >= questions.length) {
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

  // Load room time and match questions.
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
          (room['seconds_per_question'] as num?)?.toInt() ?? 20;

      final result = await supabase.rpc(
        'get_one_vs_one_match_questions',
        params: {
          'p_room_id': widget.roomId,
        },
      );

      final loaded = List<Map<String, dynamic>>.from(
        (result as List).map(
          (item) => Map<String, dynamic>.from(item),
        ),
      );

      if (!mounted) return;

      if (loaded.isEmpty) {
        setState(() {
          loading = false;
        });
        _showMessage('এই ম্যাচে কোনো প্রশ্ন পাওয়া যায়নি।');
        return;
      }

      setState(() {
        questionTime = configuredTime > 0 ? configuredTime : 20;
        questions = loaded;
        loading = false;
      });

      _startTimer();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
      });

      _showMessage('প্রশ্ন লোড করা যায়নি: $e');
    }
  }

  // Start timer using the time selected in Create Room.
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

  // Submit answer through secure Supabase RPC.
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
          'p_question_id':
              question['question_id'].toString(),
          'p_selected_option': option ?? '',
        },
      );

      final response =
          Map<String, dynamic>.from(result as Map);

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
    }
  }

  // Move to next question.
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

  // Navigate to result screen after all questions.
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
          totalPoints: totalPoints,
          totalQuestions: questions.length,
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

  List<String> _getOptions(dynamic rawOptions) {
    if (rawOptions is! Map) return [];

    final options = <String>[];

    for (final key in ['A', 'B', 'C', 'D']) {
      final value = rawOptions[key];

      if (value != null) {
        options.add('$key. $value');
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
              const Icon(
                Icons.check_circle,
                color: green,
              ),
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

// Temporary completion screen.
// Full two-player match result will be connected in the next step.

class OneVsOneQuizCompleteScreen extends StatelessWidget {
  final String roomId;
  final int totalPoints;
  final int totalQuestions;

  const OneVsOneQuizCompleteScreen({
    super.key,
    required this.roomId,
    required this.totalPoints,
    required this.totalQuestions,
  });

  static const Color bg = Color(0xFF090D0B);
  static const Color green = Color(0xFF27D66B);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.emoji_events,
                  color: green,
                  size: 85,
                ),
                const SizedBox(height: 22),
                const Text(
                  'QUIZ COMPLETED',
                  style: TextStyle(
                    color: green,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 22),
                _resultRow('Total Questions', '$totalQuestions'),
                _resultRow('Your Points', '$totalPoints'),
                const SizedBox(height: 30),
                const Text(
                  'আপনার উত্তর জমা হয়েছে। '
                  'প্রতিপক্ষের ফলাফলের জন্য অপেক্ষা করুন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.popUntil(
                        context,
                        (route) => route.isFirst,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: bg,
                    ),
                    child: const Text(
                      'BACK TO HOME',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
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

  Widget _resultRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white60),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
