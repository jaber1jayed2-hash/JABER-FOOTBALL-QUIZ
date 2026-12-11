
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'one_vs_one_create_screen.dart';
import 'one_vs_one_lobby_screen.dart';

class OneVsOneMainScreen extends StatelessWidget {
  const OneVsOneMainScreen({super.key});

  static const Color backgroundColor = Color(0xFF090D0B);
  static const Color surfaceColor = Color(0xFF151D18);
  static const Color greenColor = Color(0xFF27D66B);
  static const Color mutedColor = Color(0xFF9AA69D);

  void _openCreateRoom(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const OneVsOneCreateScreen(),
      ),
    );
  }

  Future<void> _openJoinRoom(BuildContext context) async {
    final controller = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        bool loading = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: surfaceColor,
              title: const Text(
                'বন্ধুর রুমে যোগ দিন',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'আপনার বন্ধুর দেওয়া ৬ সংখ্যার Room Code লিখুন।',
                    style: TextStyle(color: mutedColor),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 25,
                      letterSpacing: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: '000000',
                      hintStyle: const TextStyle(
                        color: Colors.white30,
                        letterSpacing: 8,
                      ),
                      filled: true,
                      fillColor: backgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: loading
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text(
                    'CANCEL',
                    style: TextStyle(color: mutedColor),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: greenColor,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: loading
                      ? null
                      : () async {
                          final code = controller.text.trim();

                          if (code.length != 6) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'সঠিক ৬ সংখ্যার Room Code লিখুন।',
                                ),
                              ),
                            );
                            return;
                          }

                          setDialogState(() => loading = true);

                          try {
                            final result =
                                await Supabase.instance.client.rpc(
                              'join_one_vs_one_room',
                              params: {'p_room_code': code},
                            );

                            if (!context.mounted) return;

                            if (result is Map &&
                                result['success'] == true) {
                              final roomId =
                                  result['room_id']?.toString() ?? '';
                              final roomCode =
                                  result['room_code']?.toString() ?? code;

                              if (roomId.isEmpty) {
                                setDialogState(() => loading = false);

                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'রুমে যোগ হয়েছে, কিন্তু Room ID পাওয়া যায়নি।',
                                    ),
                                  ),
                                );
                                return;
                              }

                              Navigator.pop(dialogContext);

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => OneVsOneLobbyScreen(
                                    roomId: roomId,
                                    roomCode: roomCode,
                                  ),
                                ),
                              );
                            } else {
                              setDialogState(() => loading = false);

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    result is Map
                                        ? (result['message']?.toString() ??
                                            'রুমে যোগ দেওয়া যায়নি।')
                                        : 'রুমে যোগ দেওয়া যায়নি।',
                                  ),
                                ),
                              );
                            }
                          } catch (error) {
                            if (!context.mounted) return;

                            setDialogState(() => loading = false);

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'সমস্যা হয়েছে: $error',
                                ),
                              ),
                            );
                          }
                        },
                  child: loading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : const Text(
                          'JOIN ROOM',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _buildHeader(context),
            ),
            SliverToBoxAdapter(
              child: _buildHero(context),
            ),
            SliverToBoxAdapter(
              child: _buildActionButtons(context),
            ),
            SliverToBoxAdapter(
              child: _buildHowToPlay(),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(height: 28),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Row(
        children: [
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white10),
            ),
            child: const Icon(
              Icons.sports_soccer,
              color: greenColor,
              size: 25,
            ),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'JABER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  'FOOTBALL QUIZ',
                  style: TextStyle(
                    color: greenColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white10),
            ),
            child: IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Notifications পরবর্তী ধাপে যুক্ত হবে।',
                    ),
                  ),
                );
              },
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 17, 16, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            colors: [
              Color(0xFF17291D),
              Color(0xFF101813),
              Color(0xFF111A14),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: greenColor.withOpacity(0.25),
          ),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: greenColor.withOpacity(0.13),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: greenColor.withOpacity(0.35),
                ),
              ),
              child: const Text(
                'ONLINE MULTIPLAYER',
                style: TextStyle(
                  color: greenColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 17),
            const Text(
              '1 VS 1 BATTLE',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'বন্ধুকে চ্যালেঞ্জ করুন!',
              style: TextStyle(
                color: greenColor,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'আপনার ফুটবল জ্ঞান দিয়ে প্রমাণ করুন\nকে সেরা!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: mutedColor,
                fontSize: 13,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 25),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _playerAvatar(
                  icon: Icons.person,
                  label: 'YOU',
                  color: greenColor,
                ),
                const SizedBox(width: 17),
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black.withOpacity(0.35),
                    border: Border.all(
                      color: greenColor.withOpacity(0.5),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'VS',
                      style: TextStyle(
                        color: greenColor,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 17),
                _playerAvatar(
                  icon: Icons.person_outline,
                  label: 'OPPONENT',
                  color: Colors.orangeAccent,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _playerAvatar({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          height: 76,
          width: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.12),
            border: Border.all(
              color: color,
              width: 2,
            ),
          ),
          child: Icon(
            icon,
            size: 43,
            color: color,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 57,
            child: ElevatedButton.icon(
              onPressed: () => _openCreateRoom(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: greenColor,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline, size: 23),
              label: const Text(
                'CREATE ROOM',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 13),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: OutlinedButton.icon(
              onPressed: () => _openJoinRoom(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: greenColor,
                side: const BorderSide(
                  color: greenColor,
                  width: 1.4,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              icon: const Icon(Icons.login_rounded, size: 22),
              label: const Text(
                'JOIN ROOM',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHowToPlay() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 27, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.help_outline_rounded,
                color: greenColor,
                size: 21,
              ),
              SizedBox(width: 9),
              Text(
                'কীভাবে খেলবেন?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _stepCard(
            number: '01',
            icon: Icons.add_box_outlined,
            title: 'Create or Join Room',
            description:
                'রুম তৈরি করুন অথবা বন্ধুর Room Code দিয়ে যোগ দিন।',
          ),
          const SizedBox(height: 10),
          _stepCard(
            number: '02',
            icon: Icons.people_outline_rounded,
            title: 'Get Ready',
            description:
                'দুইজন খেলোয়াড় প্রস্তুত হলে ম্যাচ শুরু হবে।',
          ),
          const SizedBox(height: 10),
          _stepCard(
            number: '03',
            icon: Icons.emoji_events_outlined,
            title: 'Win the Battle',
            description:
                'প্রশ্নের সঠিক উত্তর দিয়ে প্রতিপক্ষকে হারান।',
          ),
        ],
      ),
    );
  }

  Widget _stepCard({
    required String number,
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.white.withOpacity(0.06),
        ),
      ),
      child: Row(
        children: [
          Text(
            number,
            style: const TextStyle(
              color: greenColor,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 13),
          Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: greenColor.withOpacity(0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: greenColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    color: mutedColor,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
