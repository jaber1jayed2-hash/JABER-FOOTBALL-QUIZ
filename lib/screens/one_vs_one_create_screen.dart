
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Color appBackground = Color(0xFF090D0B);
const Color appSurface = Color(0xFF151D18);
const Color appGreen = Color(0xFF27D66B);

class OneVsOneCreateScreen extends StatefulWidget {
  const OneVsOneCreateScreen({super.key});

  @override
  State<OneVsOneCreateScreen> createState() =>
      _OneVsOneCreateScreenState();
}

class _OneVsOneCreateScreenState
    extends State<OneVsOneCreateScreen> {
  final supabase = Supabase.instance.client;

  int questionCount = 10;
  int secondsPerQuestion = 20;

  bool creatingRoom = false;

  final List<Map<String, dynamic>> modes = [
    {
      'id': 'general_mcq',
      'title': 'General MCQ',
      'subtitle': 'সাধারণ ফুটবল বিষয়ক প্রশ্ন',
      'icon': Icons.quiz_rounded,
    },
    {
      'id': 'player_quiz',
      'title': 'Player Quiz',
      'subtitle': 'ফুটবল খেলোয়াড় সম্পর্কিত কুইজ',
      'icon': Icons.person_rounded,
    },
    {
      'id': 'club_quiz',
      'title': 'Club Quiz',
      'subtitle': 'বিভিন্ন ফুটবল ক্লাব সম্পর্কিত কুইজ',
      'icon': Icons.shield_rounded,
    },
    {
      'id': 'country_quiz',
      'title': 'Country Quiz',
      'subtitle': 'দেশভিত্তিক ফুটবল কুইজ',
      'icon': Icons.flag_rounded,
    },
    {
      'id': 'guess_player',
      'title': 'Guess the Player',
      'subtitle': 'ছবি দেখে খেলোয়াড় চিনুন',
      'icon': Icons.person_search_rounded,
    },
    {
      'id': 'guess_club',
      'title': 'Guess the Club',
      'subtitle': 'লোগো দেখে ক্লাব চিনুন',
      'icon': Icons.sports_soccer_rounded,
    },
    {
      'id': 'guess_country',
      'title': 'Guess the Country',
      'subtitle': 'পতাকা দেখে দেশ চিনুন',
      'icon': Icons.public_rounded,
    },
    {
      'id': 'guess_jersey',
      'title': 'Guess the Jersey',
      'subtitle': 'জার্সি দেখে দল বা খেলোয়াড় চিনুন',
      'icon': Icons.checkroom_rounded,
    },
    {
      'id': 'guess_stadium',
      'title': 'Guess the Stadium',
      'subtitle': 'স্টেডিয়াম দেখে চিনুন',
      'icon': Icons.stadium_rounded,
    },
    {
      'id': 'guess_silhouette',
      'title': 'Guess the Silhouette',
      'subtitle': 'ছায়ার ছবি দেখে খেলোয়াড় চিনুন',
      'icon': Icons.visibility_rounded,
    },
    {
      'id': 'guess_clues',
      'title': 'Guess the Clues',
      'subtitle': 'ইঙ্গিত থেকে সঠিক উত্তর খুঁজুন',
      'icon': Icons.lightbulb_outline_rounded,
    },
  ];

  final Set<String> selectedModes = {};

  final List<int> questionOptions = [
    5, 10, 15, 20, 25, 30, 40, 50
  ];

  final List<int> timerOptions = [
    10, 15, 20, 25, 30, 45, 60, 90
  ];

  Future<void> createRoom() async {
    if (selectedModes.isEmpty) {
      showMessage('কমপক্ষে একটি Quiz Mode নির্বাচন করুন।');
      return;
    }

    if (creatingRoom) return;

    setState(() {
      creatingRoom = true;
    });

    try {
      final result = await supabase.rpc(
        'create_one_vs_one_room',
        params: {
          'p_question_count': questionCount,
          'p_seconds_per_question': secondsPerQuestion,
          'p_selected_modes': selectedModes.toList(),
        },
      );

      final data = Map<String, dynamic>.from(result as Map);

      if (data['success'] != true ||
          data['room_code'] == null ||
          data['room_id'] == null) {
        throw Exception('Room তৈরি করা যায়নি।');
      }

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OneVsOneRoomCreatedScreen(
            roomId: data['room_id'].toString(),
            roomCode: data['room_code'].toString(),
            questionCount: questionCount,
            secondsPerQuestion: secondsPerQuestion,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      String message = e.toString();

      message = message
          .replaceFirst('Exception: ', '')
          .replaceFirst('PostgrestException(message: ', '');

      showMessage('Room তৈরি করা যায়নি:\n$message');
    } finally {
      if (mounted) {
        setState(() {
          creatingRoom = false;
        });
      }
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF26352B),
      ),
    );
  }

  Widget sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        children: [
          Icon(icon, color: appGreen, size: 22),
          const SizedBox(width: 9),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget buildNumberOptions({
    required List<int> options,
    required int selected,
    required ValueChanged<int> onSelected,
    required String suffix,
  }) {
    return Wrap(
      spacing: 9,
      runSpacing: 10,
      children: options.map((number) {
        final active = selected == number;

        return InkWell(
          onTap: () => onSelected(number),
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 65,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: active
                  ? appGreen.withOpacity(0.16)
                  : const Color(0xFF101813),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: active ? appGreen : Colors.white12,
                width: active ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Text(
                  '$number',
                  style: TextStyle(
                    color: active ? appGreen : Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  suffix,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget buildModeCard(Map<String, dynamic> mode) {
    final id = mode['id'] as String;
    final isSelected = selectedModes.contains(id);

    return InkWell(
      onTap: () {
        setState(() {
          if (isSelected) {
            selectedModes.remove(id);
          } else {
            selectedModes.add(id);
          }
        });
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 13,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? appGreen.withOpacity(0.10)
              : appSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? appGreen : Colors.white10,
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: isSelected
                    ? appGreen.withOpacity(0.18)
                    : const Color(0xFF202C23),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                mode['icon'] as IconData,
                color: appGreen,
                size: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mode['title'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    mode['subtitle'] as String,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              color: isSelected ? appGreen : Colors.white38,
              size: 23,
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSummary() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF10251A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: appGreen.withOpacity(0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.summarize_rounded,
                color: appGreen,
                size: 21,
              ),
              SizedBox(width: 9),
              Text(
                'MATCH SUMMARY',
                style: TextStyle(
                  color: appGreen,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          summaryRow(
            'Selected Quiz Modes',
            '${selectedModes.length} টি',
          ),
          summaryRow(
            'Total Questions',
            '$questionCount টি',
          ),
          summaryRow(
            'Time per Question',
            '$secondsPerQuestion সেকেন্ড',
          ),
          const Divider(color: Colors.white12, height: 22),
          const Text(
            'নির্বাচিত Mode-গুলো থেকে প্রশ্ন মিশিয়ে ম্যাচের '
            'মোট প্রশ্নসংখ্যা পূরণ করা হবে।',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget summaryRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: appBackground,
      appBar: AppBar(
        backgroundColor: appBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'CREATE ROOM',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            fontSize: 17,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(17, 8, 17, 22),
          children: [
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFF164B2C),
                    Color(0xFF102018),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: appGreen.withOpacity(0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.sports_soccer_rounded,
                    color: appGreen,
                    size: 39,
                  ),
                  SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SET UP YOUR BATTLE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'আপনার পছন্দ অনুযায়ী 1vs1 ম্যাচ তৈরি করুন।',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 23),

            sectionTitle(
              'Question Count',
              Icons.format_list_numbered_rounded,
            ),

            buildNumberOptions(
              options: questionOptions,
              selected: questionCount,
              suffix: 'QUESTIONS',
              onSelected: (value) {
                setState(() => questionCount = value);
              },
            ),

            const SizedBox(height: 25),

            sectionTitle(
              'Seconds per MCQ',
              Icons.timer_rounded,
            ),

            buildNumberOptions(
              options: timerOptions,
              selected: secondsPerQuestion,
              suffix: 'SECONDS',
              onSelected: (value) {
                setState(() => secondsPerQuestion = value);
              },
            ),

            const SizedBox(height: 25),

            Row(
              children: [
                Expanded(
                  child: sectionTitle(
                    'Select Quiz Modes',
                    Icons.category_rounded,
                  ),
                ),
                Text(
                  '${selectedModes.length}/11',
                  style: const TextStyle(
                    color: appGreen,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ],
            ),

            const Text(
              'এক বা একাধিক Mode নির্বাচন করতে পারবেন।',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),

            const SizedBox(height: 13),

            ...modes.map(buildModeCard),

            const SizedBox(height: 14),

            buildSummary(),

            const SizedBox(height: 22),

            SizedBox(
              height: 55,
              child: ElevatedButton(
                onPressed: creatingRoom ? null : createRoom,
                style: ElevatedButton.styleFrom(
                  backgroundColor: appGreen,
                  disabledBackgroundColor:
                      appGreen.withOpacity(0.4),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: creatingRoom
                    ? const SizedBox(
                        width: 23,
                        height: 23,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_circle_outline_rounded),
                          SizedBox(width: 9),
                          Text(
                            'CREATE ROOM',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Room তৈরি হলে আপনার বন্ধুকে Room Code পাঠাতে পারবেন।',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white38,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// ROOM CREATED SCREEN
// =====================================================

class OneVsOneRoomCreatedScreen extends StatelessWidget {
  final String roomId;
  final String roomCode;
  final int questionCount;
  final int secondsPerQuestion;

  const OneVsOneRoomCreatedScreen({
    super.key,
    required this.roomId,
    required this.roomCode,
    required this.questionCount,
    required this.secondsPerQuestion,
  });

  Future<void> copyRoomCode(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: roomCode),
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Room Code কপি হয়েছে।'),
        backgroundColor: Color(0xFF26352B),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: appBackground,
      appBar: AppBar(
        backgroundColor: appBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'ROOM CREATED',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(23),
              decoration: BoxDecoration(
                color: appSurface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: appGreen.withOpacity(0.35),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: appGreen,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 43,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'YOUR ROOM IS READY!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'বন্ধুকে নিচের Room Code পাঠান।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 19,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D2818),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: appGreen.withOpacity(0.5),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'ROOM CODE',
                          style: TextStyle(
                            color: appGreen,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          roomCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 35,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 7,
                          ),
                        ),
                        const SizedBox(height: 15),
                        OutlinedButton.icon(
                          onPressed: () => copyRoomCode(context),
                          icon: const Icon(Icons.copy_rounded),
                          label: const Text('COPY ROOM CODE'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: appGreen,
                            side: const BorderSide(color: appGreen),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  summaryItem(
                    Icons.quiz_rounded,
                    'Questions',
                    '$questionCount টি',
                  ),
                  summaryItem(
                    Icons.timer_rounded,
                    'Time per question',
                    '$secondsPerQuestion seconds',
                  ),
                  summaryItem(
                    Icons.hourglass_top_rounded,
                    'Room Status',
                    'Waiting for opponent',
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'বন্ধু Room Code দিয়ে Join করলে '
                    'আপনারা Match Lobby-তে যেতে পারবেন।',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 49,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(
                          color: Colors.white24,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'BACK TO SETTINGS',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                        ),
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

  Widget summaryItem(
    IconData icon,
    String title,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        children: [
          Icon(icon, color: appGreen, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 12,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
