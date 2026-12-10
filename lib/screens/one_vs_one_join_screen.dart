
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OneVsOneJoinScreen extends StatefulWidget {
  const OneVsOneJoinScreen({super.key});

  @override
  State<OneVsOneJoinScreen> createState() =>
      _OneVsOneJoinScreenState();
}

class _OneVsOneJoinScreenState extends State<OneVsOneJoinScreen> {
  final TextEditingController _roomCodeController =
      TextEditingController();

  final FocusNode _roomCodeFocus = FocusNode();

  bool _isJoining = false;

  static const Color backgroundColor = Color(0xFF090D0B);
  static const Color surfaceColor = Color(0xFF151D18);
  static const Color accentColor = Color(0xFF27D66B);

  @override
  void dispose() {
    _roomCodeController.dispose();
    _roomCodeFocus.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool success = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            success ? const Color(0xFF176B3A) : Colors.red.shade800,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _joinRoom() async {
    final roomCode = _roomCodeController.text.trim();

    if (roomCode.length != 6) {
      _showMessage('সঠিক ৬ সংখ্যার Room Code লিখুন।');
      _roomCodeFocus.requestFocus();
      return;
    }

    if (_isJoining) return;

    setState(() => _isJoining = true);

    try {
      final user = Supabase.instance.client.auth.currentUser;

      if (user == null) {
        _showMessage('রুমে যোগ দিতে প্রথমে লগইন করুন।');
        return;
      }

      final response = await Supabase.instance.client.rpc(
        'join_one_vs_one_room',
        params: {
          'p_room_code': roomCode,
        },
      );

      if (!mounted) return;

      final result = Map<String, dynamic>.from(response as Map);

      if (result['success'] != true) {
        _showMessage(
          result['message']?.toString() ??
              'রুমে যোগ দেওয়া সম্ভব হয়নি।',
        );
        return;
      }

      _showMessage(
        'রুমে সফলভাবে যোগ দিয়েছেন!',
        success: true,
      );

      // Lobby Screen তৈরি হলে এই ফলাফল ব্যবহার করে সেখানে যাওয়া হবে।
      Navigator.pop(context, result);
    } on PostgrestException catch (error) {
      if (!mounted) return;

      final message = error.message.toLowerCase();

      if (message.contains('expired')) {
        _showMessage('এই Room Code-এর মেয়াদ শেষ হয়ে গেছে।');
      } else if (message.contains('not found') ||
          message.contains('invalid')) {
        _showMessage('Room Code সঠিক নয়। আবার পরীক্ষা করুন।');
      } else if (message.contains('own')) {
        _showMessage('নিজের তৈরি রুমে যোগ দেওয়া যাবে না।');
      } else if (message.contains('full') ||
          message.contains('unavailable')) {
        _showMessage('এই রুমে আর যোগ দেওয়া সম্ভব নয়।');
      } else {
        _showMessage('রুমে যোগ দেওয়া যায়নি: ${error.message}');
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage('সমস্যা হয়েছে। ইন্টারনেট সংযোগ পরীক্ষা করুন।');
    } finally {
      if (mounted) {
        setState(() => _isJoining = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        backgroundColor: backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'ONLINE 1VS1',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 18),

                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accentColor.withOpacity(0.4),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.meeting_room_rounded,
                    color: accentColor,
                    size: 43,
                  ),
                ),

                const SizedBox(height: 25),

                const Text(
                  'JOIN ROOM',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'বন্ধুর দেওয়া ৬ সংখ্যার Room Code লিখুন',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 35),

                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white10,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'ROOM CODE',
                        style: TextStyle(
                          color: accentColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 1.5,
                        ),
                      ),

                      const SizedBox(height: 13),

                      TextField(
                        controller: _roomCodeController,
                        focusNode: _roomCodeFocus,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 12,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '000000',
                          hintStyle: TextStyle(
                            color: Colors.white.withOpacity(0.25),
                            letterSpacing: 12,
                          ),
                          filled: true,
                          fillColor: backgroundColor,
                          contentPadding:
                              const EdgeInsets.symmetric(
                            vertical: 19,
                            horizontal: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Colors.white12,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Colors.white12,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: accentColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      SizedBox(
                        height: 53,
                        child: ElevatedButton(
                          onPressed: _isJoining ? null : _joinRoom,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: accentColor,
                            disabledBackgroundColor:
                                accentColor.withOpacity(0.4),
                            foregroundColor: backgroundColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: _isJoining
                              ? const SizedBox(
                                  width: 23,
                                  height: 23,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: backgroundColor,
                                  ),
                                )
                              : const Text(
                                  'JOIN ROOM',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: const Color(0xFF241F12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: Colors.orange.withOpacity(0.25),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        color: Colors.orangeAccent,
                        size: 23,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Room-এর মেয়াদ ৩০ মিনিট',
                              style: TextStyle(
                                color: Colors.orangeAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'Room Code তৈরি হওয়ার ৩০ মিনিট পর '
                              'রুমটি মেয়াদোত্তীর্ণ (Expired) হবে। '
                              'তাই সময়ের মধ্যে যোগ দিন।',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                const Text(
                  'আপনার বন্ধুর কাছ থেকে Room Code সংগ্রহ করুন।',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
