
import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://cuvfoltgtopchiugrbuf.supabase.co',
    anonKey: 'sb_publishable_9Ap4_wNTgEujxZy8wq4sKg_x1IsQd8D',
  );

  runApp(const JaberFootballQuizApp());
}

class JaberFootballQuizApp extends StatelessWidget {
  const JaberFootballQuizApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF27D66B);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'JABER FOOTBALL QUIZ',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF090D0B),
        colorScheme: const ColorScheme.dark(
          primary: green,
          secondary: green,
          surface: Color(0xFF151D18),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF090D0B),
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF151D18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        useMaterial3: true,
      ),
      home: const StartupScreen(),
    );
  }
}

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen>
    with TickerProviderStateMixin {
  bool _showLoading = false;
  bool _finished = false;
  int _progress = 0;

  late AnimationController _blurController;

  String? _image1Url;
  String? _image2Url;

  int _blurSeconds = 2;
  int _clearSeconds = 4;
  int _progressSeconds = 30;
  int _finishSeconds = 2;

  static const String _image1Fallback =
      'assets/splash/file_00000000c4b4821187bb08373b0fdbb8.png';

  static const String _image2Fallback =
      'assets/splash/1795784598864.jpg';

  @override
  void initState() {
    super.initState();

    _blurController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _initializeStartup();
  }

  Future<void> _initializeStartup() async {
    await _loadSettings();

    if (!mounted) return;

    _blurController.duration = Duration(seconds: _blurSeconds);

    await _startSequence();
  }

  Future<void> _loadSettings() async {
    try {
      final response = await Supabase.instance.client
          .from('app_settings')
          .select('key,value')
          .inFilter('key', [
        'loading_image_1_url',
        'loading_image_2_url',
        'loading_blur_seconds',
        'loading_clear_seconds',
        'loading_progress_seconds',
        'loading_finish_seconds',
      ]);

      for (final row in response) {
        final key = row['key']?.toString();
        final value = row['value']?.toString().trim();

        if (key == 'loading_image_1_url') {
          _image1Url = (value != null && value.isNotEmpty)
              ? value
              : null;
        } else if (key == 'loading_image_2_url') {
          _image2Url = (value != null && value.isNotEmpty)
              ? value
              : null;
        } else if (key == 'loading_blur_seconds') {
          _blurSeconds = _parseSeconds(value, 2);
        } else if (key == 'loading_clear_seconds') {
          _clearSeconds = _parseSeconds(value, 4);
        } else if (key == 'loading_progress_seconds') {
          _progressSeconds = _parseSeconds(value, 30);
        } else if (key == 'loading_finish_seconds') {
          _finishSeconds = _parseSeconds(value, 2);
        }
      }
    } catch (e) {
      debugPrint('Loading screen settings error: $e');
    }

    debugPrint('Image 1 URL: $_image1Url');
    debugPrint('Image 2 URL: $_image2Url');
  }

  int _parseSeconds(dynamic value, int fallback) {
    final parsed = int.tryParse(value.toString());

    if (parsed == null || parsed < 0) {
      return fallback;
    }

    return parsed;
  }

  Future<void> _startSequence() async {
    if (_blurSeconds > 0) {
      await _blurController.forward();
    } else {
      _blurController.value = 1;
    }

    if (_clearSeconds > 0) {
      await Future.delayed(
        Duration(seconds: _clearSeconds),
      );
    }

    if (!mounted) return;

    setState(() {
      _showLoading = true;
    });

    await _startProgress();
  }

  Future<void> _startProgress() async {
    if (_progressSeconds <= 0) {
      if (!mounted) return;

      setState(() {
        _progress = 100;
      });
    } else {
      final interval = Duration(
        milliseconds: (_progressSeconds * 1000 / 100).round(),
      );

      for (int value = 1; value <= 100; value++) {
        await Future.delayed(interval);

        if (!mounted) return;

        setState(() {
          _progress = value;
        });
      }
    }

    if (_finishSeconds > 0) {
      await Future.delayed(
        Duration(seconds: _finishSeconds),
      );
    }

    if (!mounted) return;

    setState(() {
      _finished = true;
    });
  }

  Widget _buildImage1() {
    final url = _image1Url;

    if (url == null || url.isEmpty) {
      return Image.asset(
        _image1Fallback,
        key: const ValueKey('image1_fallback'),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      );
    }

    return Image.network(
      url,
      key: ValueKey('admin_image1_$url'),
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: false,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }

        return const Center(
          child: CircularProgressIndicator(
            color: Color(0xFF27D66B),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        debugPrint('Image 1 loading error: $error');

        return Image.asset(
          _image1Fallback,
          fit: BoxFit.contain,
          width: double.infinity,
          height: double.infinity,
        );
      },
    );
  }

  Widget _buildImage2() {
    final url = _image2Url;

    if (url == null || url.isEmpty) {
      return Image.asset(
        _image2Fallback,
        fit: BoxFit.cover,
      );
    }

    return Image.network(
      url,
      key: ValueKey('admin_image2_$url'),
      fit: BoxFit.cover,
      gaplessPlayback: false,
      errorBuilder: (context, error, stackTrace) {
        debugPrint('Image 2 loading error: $error');

        return Image.asset(
          _image2Fallback,
          fit: BoxFit.cover,
        );
      },
    );
  }

  @override
  void dispose() {
    _blurController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      return const AppShell();
    }

    if (_showLoading) {
      return _loadingScreen();
    }

    return _jaberTechScreen();
  }

  Widget _jaberTechScreen() {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SizedBox.expand(
        child: AnimatedBuilder(
          animation: _blurController,
          builder: (context, child) {
            final blur = 12 * (1 - _blurController.value);

            return ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: blur,
                sigmaY: blur,
              ),
              child: Opacity(
                opacity: _blurController.value,
                child: child,
              ),
            );
          },
          child: _buildImage1(),
        ),
      ),
    );
  }

  Widget _loadingScreen() {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _buildImage2(),

          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 35),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Color(0xCC000000),
                    Colors.black,
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Loading...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                    ),
                  ),

                  const SizedBox(height: 12),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      height: 12,
                      width: double.infinity,
                      color: Colors.white.withOpacity(0.18),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          width: MediaQuery.of(context).size.width *
                              (_progress / 100),
                          height: 12,
                          decoration: BoxDecoration(
                            color: const Color(0xFF27D66B),
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xFF27D66B),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    '$_progress%',
                    style: const TextStyle(
                      color: Color(0xFF27D66B),
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
