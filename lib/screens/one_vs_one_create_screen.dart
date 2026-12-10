
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OneVsOneCreateScreen extends StatefulWidget {
  const OneVsOneCreateScreen({super.key});

  @override
  State<OneVsOneCreateScreen> createState() =>
      _OneVsOneCreateScreenState();
}

class _OneVsOneCreateScreenState extends State<OneVsOneCreateScreen> {
  static const Color background = Color(0xFF090D0B);
  static const Color surface = Color(0xFF151D18);
  static const Color green = Color(0xFF27D66B);
  static const Color muted = Color(0xFF9AA69D);

  final List<Map<String, dynamic>> quizModes = [
    {
      'id': 'general_mcq',
      'name': 'General MCQ',
      'icon': Icons.quiz_outlined,
    },
    {
      'id': 'guess_player',
      'name': 'Guess the Player',
      'icon': Icons.person_search_outlined,
    },
    {
      'id': 'guess_club',
      'name': 'Guess the Club',
      'icon': Icons.shield_outlined,
    },
    {
      'id': 'guess_country',
      'name': 'Guess the Country',
      'icon': Icons.flag_outlined,
    },
    {
      'id': 'guess_jersey',
      'name': 'Guess the Jersey',
      'icon': Icons.checkroom_outlined,
    },
    {
      'id': 'guess_stadium',
      'name': 'Guess the Stadium',
      'icon': Icons.stadium_outlined,
    },
    {
      'id': 'guess_silhouette',
      'name': 'Guess the Silhouette',
      'icon': Icons.person_outline,
    },
    {
      'id': 'guess_clues',
      'name': 'Guess by Clues',
      'icon': Icons.lightbulb_outline,
    },
  ];

  final List<int> questionCounts = [
    5, 10, 15, 20, 25, 30, 40, 50
  ];

  final List<int> timerOptions = [
    10, 15, 20, 25, 30, 45, 60, 90
  ];

  final Set<String> selectedModes = {'general_mcq'};

  int selectedQuestionCount = 10;
  int selectedTimer = 20;

  bool isCreating = false;

  Future<void> _createRoom() async {
    if (selectedModes.isEmpty) {
      _showMessage('কমপক্ষে একটি Quiz Mode নির্বাচন করুন।');
      return;
    }

    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      _showMessage('রুম তৈরি করতে প্রথমে লগইন করুন।');
      return;
    }

    setState(() => isCreating = true);

    try {
      final response = await Supabase.instance.client.rpc(
        'create_one_vs_one_room',
        params: {
          'p_question_count': selectedQuestionCount,
          'p_seconds_per_question': selectedTimer,
          'p_selected_modes': selectedModes.toList(),
        },
      );

      if (!mounted) return;

      if (response is Map && response['success'] == true) {
        final roomCode = response['room_code']?.toString() ?? '';
        final roomId = response['room_id']?.toString() ?? '';

        setState(() => isCreating = false);

        _showRoomCreatedDialog(
          roomCode: roomCode,
          roomId: roomId,
        );
      } else {
        setState(() => isCreating = false);

        final message = response is Map
            ? response['message']?.toString() ??
                'রুম তৈরি করা যায়নি।'
            : 'রুম তৈরি করা যায়নি।';

        _showMessage(message);
      }
    } catch (error) {
      if (!mounted) return;

      setState(() => isCreating = false);
      _showMessage('সমস্যা হয়েছে: $error');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF26352B),
      ),
    );
  }

  void _showRoomCreatedDialog({
    required String roomCode,
    required String roomId,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Column(
            children: [
              Icon(
                Icons.check_circle,
                color: green,
                size: 48,
              ),
              SizedBox(height: 12),
              Text(
                'ROOM CREATED!',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'আপনার Room Code বন্ধুর সঙ্গে শেয়ার করুন।',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: green.withOpacity(0.5),
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      'ROOM CODE',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      roomCode,
                      style: const TextStyle(
                        color: green,
                        fontSize: 31,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 7,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'পরবর্তী ধাপে Match Lobby যুক্ত করা হবে।',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                Navigator.pop(context);
              },
              icon: const Icon(
                Icons.check,
                color: green,
              ),
              label: const Text(
                'DONE',
                style: TextStyle(
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _toggleMode(String modeId) {
    setState(() {
      if (selectedModes.contains(modeId)) {
        selectedModes.remove(modeId);
      } else {
        selectedModes.add(modeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildModeSection(),
                    const SizedBox(height: 27),
                    _buildQuestionCountSection(),
                    const SizedBox(height: 27),
                    _buildTimerSection(),
                    const SizedBox(height: 25),
                    _buildSummary(),
                    const SizedBox(height: 25),
                    _buildCreateButton(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white10),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.pop(context),
            child: Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          const Text(
            'ONLINE 1VS1',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 17,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Quiz Mode',
          'আপনি যে ধরনের কুইজ খেলতে চান নির্বাচন করুন।',
        ),
        const SizedBox(height: 15),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: quizModes.length,
          gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 11,
            crossAxisSpacing: 11,
            childAspectRatio: 2.45,
          ),
          itemBuilder: (context, index) {
            final mode = quizModes[index];
            final id = mode['id'] as String;
            final isSelected = selectedModes.contains(id);

            return InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => _toggleMode(id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? green.withOpacity(0.13)
                      : surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: isSelected ? green : Colors.white10,
                    width: isSelected ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      mode['icon'] as IconData,
                      color: isSelected ? green : muted,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        mode['name'] as String,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : muted,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_circle,
                        color: green,
                        size: 16,
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 9),
        Text(
          '${selectedModes.length} mode(s) selected',
          style: const TextStyle(
            color: green,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionCountSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Question Count',
          'ম্যাচে মোট কতটি প্রশ্ন থাকবে?',
        ),
        const SizedBox(height: 15),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: questionCounts.map((count) {
            final selected = selectedQuestionCount == count;

            return _choiceButton(
              label: '$count',
              selected: selected,
              onTap: () {
                setState(() {
                  selectedQuestionCount = count;
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTimerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Time per Question',
          'প্রতিটি প্রশ্নের উত্তর দেওয়ার সময় নির্বাচন করুন।',
        ),
        const SizedBox(height: 15),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: timerOptions.map((seconds) {
            final selected = selectedTimer == seconds;

            return _choiceButton(
              label: '${seconds}s',
              selected: selected,
              onTap: () {
                setState(() {
                  selectedTimer = seconds;
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _choiceButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 65,
        height: 43,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? green : surface,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? green : Colors.white12,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  Widget _buildSummary() {
    final selectedNames = quizModes
        .where((mode) => selectedModes.contains(mode['id']))
        .map((mode) => mode['name'] as String)
        .join(', ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white10,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.summarize_outlined,
                color: green,
                size: 20,
              ),
              SizedBox(width: 9),
              Text(
                'MATCH SUMMARY',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _summaryRow(
            'Quiz Mode',
            selectedModes.isEmpty
                ? 'Not selected'
                : '${selectedModes.length} selected',
          ),
          const SizedBox(height: 11),
          _summaryRow(
            'Question Count',
            '$selectedQuestionCount Questions',
          ),
          const SizedBox(height: 11),
          _summaryRow(
            'Time per Question',
            '$selectedTimer Seconds',
          ),
          if (selectedNames.isNotEmpty) ...[
            const SizedBox(height: 13),
            const Divider(color: Colors.white12),
            const SizedBox(height: 7),
            const Text(
              'Selected Modes',
              style: TextStyle(
                color: muted,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              selectedNames,
              style: const TextStyle(
                color: green,
                fontSize: 12,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(String title, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: const TextStyle(
            color: muted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  Widget _buildCreateButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: isCreating ? null : _createRoom,
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          disabledBackgroundColor: green.withOpacity(0.4),
          foregroundColor: Colors.black,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: isCreating
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.black,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline, size: 22),
                  SizedBox(width: 10),
                  Text(
                    'CREATE ROOM',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
