
import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'screens/app_shell.dart';
import 'screens/entry_screen.dart';

// =========================================
// FIREBASE BACKGROUND NOTIFICATION HANDLER
// =========================================

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await Firebase.initializeApp();

  debugPrint(
    'BACKGROUND NOTIFICATION RECEIVED: ${message.messageId}',
  );

  debugPrint('TITLE: ${message.notification?.title}');
  debugPrint('BODY: ${message.notification?.body}');
}

// =========================================
// SAVE FCM TOKEN TO SUPABASE
// =========================================

Future<void> saveFcmTokenToSupabase(String token) async {
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      debugPrint('FCM TOKEN SAVE SKIPPED: USER NOT LOGGED IN');
      return;
    }

    await client.from('device_tokens').upsert(
      {
        'user_id': user.id,
        'fcm_token': token,
        'platform': 'android',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'fcm_token',
    );

    debugPrint('FCM TOKEN SAVED TO SUPABASE');
    debugPrint('USER ID: ${user.id}');
  } catch (e, stackTrace) {
    debugPrint('FCM TOKEN SAVE ERROR: $e');
    debugPrint('$stackTrace');
  }
}

// =========================================
// REGISTER CURRENT USER FCM TOKEN
// =========================================

Future<void> registerCurrentUserFcmToken() async {
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      debugPrint('FCM REGISTRATION: NO LOGGED IN USER');
      return;
    }

    final token = await FirebaseMessaging.instance.getToken();

    if (token == null || token.isEmpty) {
      debugPrint('FCM TOKEN IS EMPTY');
      return;
    }

    await saveFcmTokenToSupabase(token);
  } catch (e, stackTrace) {
    debugPrint('FCM REGISTRATION ERROR: $e');
    debugPrint('$stackTrace');
  }
}

// =========================================
// FIREBASE NOTIFICATION LISTENERS
// =========================================

StreamSubscription<String>? _tokenRefreshSubscription;
StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;
StreamSubscription<RemoteMessage>? _openedMessageSubscription;

// =========================================
// FIREBASE NOTIFICATION INITIALIZATION
// =========================================

Future<void> initializeFirebaseNotifications({
  bool requestPermission = false,
}) async {
  try {
    final messaging = FirebaseMessaging.instance;

    // Permission is requested after the first screen is displayed.
    if (requestPermission) {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      debugPrint(
        'NOTIFICATION PERMISSION: '
        '${settings.authorizationStatus}',
      );

      if (settings.authorizationStatus ==
          AuthorizationStatus.authorized) {
        debugPrint('NOTIFICATIONS ARE AUTHORIZED');
      } else if (settings.authorizationStatus ==
          AuthorizationStatus.denied) {
        debugPrint('NOTIFICATION PERMISSION DENIED');
      } else {
        debugPrint('NOTIFICATION PERMISSION NOT DETERMINED');
      }
    }

    // Register token for logged-in user.
    await registerCurrentUserFcmToken();

    // Listen for token refresh.
    await _tokenRefreshSubscription?.cancel();

    _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
      (newToken) async {
        debugPrint('FCM TOKEN UPDATED');
        await saveFcmTokenToSupabase(newToken);
      },
      onError: (error) {
        debugPrint('FCM TOKEN REFRESH ERROR: $error');
      },
    );

    // Foreground notification listener.
    await _foregroundMessageSubscription?.cancel();

    _foregroundMessageSubscription =
        FirebaseMessaging.onMessage.listen(
      (RemoteMessage message) {
        debugPrint('FOREGROUND NOTIFICATION RECEIVED');
        debugPrint('TITLE: ${message.notification?.title}');
        debugPrint('BODY: ${message.notification?.body}');
        debugPrint('DATA: ${message.data}');
      },
    );

    // Notification opened from background.
    await _openedMessageSubscription?.cancel();

    _openedMessageSubscription =
        FirebaseMessaging.onMessageOpenedApp.listen(
      (RemoteMessage message) {
        debugPrint('NOTIFICATION OPENED FROM BACKGROUND');
        debugPrint('DATA: ${message.data}');
      },
    );

    // Notification opened from terminated state.
    final initialMessage = await messaging.getInitialMessage();

    if (initialMessage != null) {
      debugPrint('APP OPENED FROM TERMINATED NOTIFICATION');
      debugPrint('DATA: ${initialMessage.data}');
    }
  } catch (e, stackTrace) {
    debugPrint('FIREBASE NOTIFICATION ERROR: $e');
    debugPrint('$stackTrace');
  }
}

// =========================================
// SUPABASE AUTH LISTENER
// =========================================

StreamSubscription<AuthState>? _authSubscription;

void initializeAuthTokenListener() {
  _authSubscription?.cancel();

  _authSubscription =
      Supabase.instance.client.auth.onAuthStateChange.listen(
    (data) async {
      if (data.event == AuthChangeEvent.signedIn) {
        debugPrint('USER SIGNED IN: REGISTERING FCM TOKEN');

        await registerCurrentUserFcmToken();
      }
    },
    onError: (error) {
      debugPrint('AUTH TOKEN LISTENER ERROR: $error');
    },
  );
}

// =========================================
// MAIN
// =========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Supabase initialization.
  await Supabase.initialize(
    url: 'https://cuvfoltgtopchiugrbuf.supabase.co',
    anonKey: 'sb_publishable_9Ap4_wNTgEujxZy8wq4sKg_x1IsQd8D',
  );

  // Firebase initialization.
  try {
    await Firebase.initializeApp();

    FirebaseMessaging.onBackgroundMessage(
      firebaseMessagingBackgroundHandler,
    );

    // Listen for login events.
    initializeAuthTokenListener();
  } catch (e, stackTrace) {
    debugPrint('FIREBASE INITIALIZATION FAILED: $e');
    debugPrint('$stackTrace');
  }

  runApp(const JaberFootballQuizApp());
}

// =========================================
// MAIN APP
// =========================================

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

// =========================================
// STARTUP SCREEN
// =========================================

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen>
    with TickerProviderStateMixin {
  bool _showLoading = false;
  bool _finished = false;
  bool _notificationPermissionRequested = false;

  int _progress = 0;

  late AnimationController _blurController;

  String? _image1Url;
  String? _image2Url;

  Uint8List? _image1Bytes;

  String _image1Diagnostic = 'STARTING IMAGE 1 DIAGNOSTIC...';

  String? _image1Error;

  int _blurSeconds = 2;
  int _clearSeconds = 4;
  int _progressSeconds = 30;
  int _finishSeconds = 2;

  static const String _image2Fallback =
      'assets/splash/1795784598864.jpg';

  @override
  void initState() {
    super.initState();

    _blurController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    // Ask notification permission after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestNotificationPermission();
    });

    _initializeStartup();
  }

  // =========================================
  // REQUEST NOTIFICATION PERMISSION
  // =========================================

  Future<void> _requestNotificationPermission() async {
    if (_notificationPermissionRequested) return;

    _notificationPermissionRequested = true;

    if (!mounted) return;

    try {
      if (Firebase.apps.isNotEmpty) {
        await initializeFirebaseNotifications(
          requestPermission: true,
        );
      }
    } catch (e, stackTrace) {
      debugPrint('NOTIFICATION PERMISSION REQUEST ERROR: $e');
      debugPrint('$stackTrace');
    }
  }

  Future<void> _initializeStartup() async {
    await _loadSettings();

    if (!mounted) return;

    _blurController.duration = Duration(seconds: _blurSeconds);

    await _startSequence();
  }

  // =========================================
  // IMAGE 1: SUPABASE ROW DIAGNOSTIC
  // =========================================

  Future<void> _loadImage1Setting() async {
    _setDiagnostic('STEP 1: SUPABASE QUERY STARTED');

    try {
      debugPrint('IMAGE 1: Query started');

      final response = await Supabase.instance.client
          .from('app_settings')
          .select('key,value')
          .eq('key', 'loading_image_1_url');

      debugPrint('IMAGE 1 QUERY RESPONSE: $response');

      if (response is List && response.isEmpty) {
        _image1Url = null;
        _image1Error = 'ROW NOT FOUND';

        _setDiagnostic(
          'STEP 1 FAILED: ROW NOT FOUND\n\n'
          'Supabase query সফল হয়েছে, '
          'কিন্তু কোনো Row ফেরত আসেনি.\n\n'
          'Requested key:\n'
          'loading_image_1_url\n\n'
          'Returned rows: 0',
        );

        return;
      }

      if (response is! List) {
        _image1Error = 'UNEXPECTED RESPONSE';

        _setDiagnostic(
          'STEP 1 FAILED: UNEXPECTED RESPONSE\n\n'
          'Supabase থেকে প্রত্যাশিত List পাওয়া যায়নি.\n\n'
          'Response:\n$response',
        );

        return;
      }

      _setDiagnostic(
        'STEP 1 SUCCESS: ROW FOUND\n\n'
        'Returned rows: ${response.length}',
      );

      final row = response.first;

      if (row is! Map) {
        _image1Error = 'ROW FORMAT ERROR';

        _setDiagnostic(
          'STEP 1 FAILED: ROW FORMAT ERROR\n\n'
          'Row Map format-এ নেই.\n\n'
          'Row:\n$row',
        );

        return;
      }

      final returnedKey = row['key'];
      final returnedValue = row['value'];

      debugPrint('IMAGE 1 KEY: $returnedKey');
      debugPrint('IMAGE 1 VALUE: $returnedValue');

      if (returnedKey?.toString() != 'loading_image_1_url') {
        _image1Error = 'KEY MISMATCH';

        _setDiagnostic(
          'STEP 1 FAILED: KEY MISMATCH\n\n'
          'Expected key:\nloading_image_1_url\n\n'
          'Actual key:\n$returnedKey',
        );

        return;
      }

      _setDiagnostic(
        'STEP 1 SUCCESS: ROW FOUND\n\n'
        'Key:\n$returnedKey\n\n'
        'Value type:\n${returnedValue.runtimeType}',
      );

      final value = returnedValue?.toString().trim();

      if (value == null || value.isEmpty) {
        _image1Url = null;
        _image1Error = 'VALUE EMPTY';

        _setDiagnostic(
          'STEP 2 FAILED: VALUE EMPTY\n\n'
          'Row পাওয়া গেছে.\n'
          'Key সঠিক.\n'
          'কিন্তু Value খালি.',
        );

        return;
      }

      final parsedUri = Uri.tryParse(value);

      if (parsedUri == null ||
          !parsedUri.hasScheme ||
          (parsedUri.scheme != 'https' &&
              parsedUri.scheme != 'http')) {
        _image1Url = value;
        _image1Error = 'INVALID URL';

        _setDiagnostic(
          'STEP 2 FAILED: INVALID URL\n\n'
          'Supabase Value পড়া হয়েছে.\n'
          'কিন্তু URL format সঠিক নয়.\n\n'
          'Value:\n$value',
        );

        return;
      }

      _image1Url = value;
      _image1Error = null;

      _setDiagnostic(
        'STEP 2 SUCCESS: URL FOUND\n\n'
        'Supabase Row পাওয়া গেছে.\n'
        'Value পাওয়া গেছে.\n'
        'URL format সঠিক.\n\n'
        'URL:\n$value',
      );

      debugPrint('IMAGE 1 URL SUCCESS: $value');
    } catch (e, stackTrace) {
      _image1Url = null;
      _image1Error = 'SUPABASE QUERY EXCEPTION';

      debugPrint('IMAGE 1 QUERY ERROR: $e');
      debugPrint('$stackTrace');

      _setDiagnostic(
        'STEP 1 FAILED: SUPABASE QUERY EXCEPTION\n\n'
        'Query চালানোর সময় Exception হয়েছে.\n\n'
        'Error:\n$e',
      );
    }
  }

  // =========================================
  // IMAGE 1: DIRECT HTTP DOWNLOAD DIAGNOSTIC
  // =========================================

  Future<void> _downloadImage1() async {
    final url = _image1Url;

    if (url == null || url.isEmpty) {
      _image1Error = 'URL MISSING';

      _setDiagnostic(
        'STEP 3 FAILED: URL MISSING\n\n'
        'Download শুরু করা সম্ভব হয়নি.',
      );

      return;
    }

    HttpClient? client;

    try {
      _setDiagnostic(
        'STEP 3: HTTP REQUEST STARTED\n\n'
        'Request পাঠানো হচ্ছে...\n\n'
        'URL:\n$url',
      );

      debugPrint('IMAGE 1 HTTP REQUEST: $url');

      client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 20);

      final request = await client.getUrl(Uri.parse(url));

      request.headers.set(
        HttpHeaders.acceptHeader,
        'image/*',
      );

      final response = await request.close().timeout(
        const Duration(seconds: 30),
      );

      final statusCode = response.statusCode;

      final contentType =
          response.headers.contentType?.toString() ?? 'Unknown';

      debugPrint('IMAGE 1 HTTP STATUS: $statusCode');
      debugPrint('IMAGE 1 CONTENT TYPE: $contentType');

      _setDiagnostic(
        'STEP 3: HTTP RESPONSE RECEIVED\n\n'
        'HTTP Status: $statusCode\n\n'
        'Content Type:\n$contentType\n\n'
        'Downloading image bytes...',
      );

      if (statusCode < 200 || statusCode >= 300) {
        _image1Error = 'HTTP ERROR $statusCode';

        _setDiagnostic(
          'STEP 3 FAILED: HTTP ERROR\n\n'
          'HTTP Status:\n$statusCode\n\n'
          'Content Type:\n$contentType\n\n'
          'Server থেকে সফল response পাওয়া যায়নি.',
        );

        await response.drain<void>();

        return;
      }

      final bytes = await response.fold<List<int>>(
        <int>[],
        (previous, chunk) => previous..addAll(chunk),
      );

      final imageBytes = Uint8List.fromList(bytes);

      debugPrint('IMAGE 1 BYTE COUNT: ${imageBytes.length}');

      if (imageBytes.isEmpty) {
        _image1Error = 'EMPTY IMAGE RESPONSE';

        _setDiagnostic(
          'STEP 4 FAILED: EMPTY RESPONSE\n\n'
          'HTTP request সফল হয়েছে.\n'
          'কিন্তু কোনো image bytes পাওয়া যায়নি.',
        );

        return;
      }

      if (!mounted) return;

      _image1Bytes = imageBytes;
      _image1Error = null;

      _setDiagnostic(
        'STEP 4 SUCCESS: IMAGE DOWNLOADED\n\n'
        'HTTP Status: $statusCode\n\n'
        'Content Type:\n$contentType\n\n'
        'Bytes Received:\n${imageBytes.length}\n\n'
        'Image bytes পাওয়া গেছে.\n'
        'এখন Flutter image decoder পরীক্ষা করবে.',
      );

      debugPrint('IMAGE 1 DOWNLOAD SUCCESS');
    } catch (e, stackTrace) {
      _image1Bytes = null;
      _image1Error = 'HTTP DOWNLOAD EXCEPTION';

      debugPrint('IMAGE 1 HTTP ERROR: $e');
      debugPrint('$stackTrace');

      _setDiagnostic(
        'STEP 3 FAILED: HTTP DOWNLOAD EXCEPTION\n\n'
        'URL পাওয়া গেছে.\n'
        'কিন্তু HTTP request অথবা download '
        'সম্পন্ন হয়নি.\n\n'
        'Error:\n$e',
      );
    } finally {
      client?.close(force: true);
    }
  }

  // =========================================
  // IMAGE 1 DIAGNOSTIC STATE
  // =========================================

  void _setDiagnostic(String message) {
    _image1Diagnostic = message;

    debugPrint('IMAGE 1 DIAGNOSTIC:\n$message');

    if (mounted) {
      setState(() {});
    }
  }

  // =========================================
  // IMAGE 2 AND TIMING SETTINGS
  // =========================================

  Future<void> _loadOtherSettings() async {
    try {
      final response = await Supabase.instance.client
          .from('app_settings')
          .select('key,value')
          .inFilter('key', [
        'loading_image_2_url',
        'loading_blur_seconds',
        'loading_clear_seconds',
        'loading_progress_seconds',
        'loading_finish_seconds',
      ]);

      for (final row in response) {
        final key = row['key']?.toString();
        final value = row['value']?.toString().trim();

        if (key == 'loading_image_2_url') {
          _image2Url =
              (value != null && value.isNotEmpty) ? value : null;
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
      debugPrint('OTHER SETTINGS ERROR: $e');
    }
  }

  Future<void> _loadSettings() async {
    await _loadImage1Setting();

    await _loadOtherSettings();

    if (_image1Url != null && _image1Error == null) {
      await _downloadImage1();
    }

    debugPrint('FINAL IMAGE 1 URL: $_image1Url');
    debugPrint('IMAGE 1 ERROR: $_image1Error');
    debugPrint('IMAGE 2 URL: $_image2Url');
  }

  int _parseSeconds(dynamic value, int fallback) {
    final parsed = int.tryParse(value?.toString() ?? '');

    if (parsed == null || parsed < 0) {
      return fallback;
    }

    return parsed;
  }

  // =========================================
  // STARTUP ANIMATION
  // =========================================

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

  // =========================================
  // IMAGE 1 DISPLAY
  // =========================================

  Widget _buildImage1() {
    if (_image1Error != null) {
      return _diagnosticScreen(
        title: 'IMAGE 1 DIAGNOSTIC FAILED',
        message:
            'Diagnostic status:\n\n'
            '$_image1Diagnostic\n\n'
            'Error:\n$_image1Error',
      );
    }

    final bytes = _image1Bytes;

    if (bytes == null || bytes.isEmpty) {
      return _diagnosticScreen(
        title: 'IMAGE 1 NOT READY',
        message: _image1Diagnostic,
        showSpinner: true,
      );
    }

    return Image.memory(
      bytes,
      key: const ValueKey('admin_image1_bytes'),
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: false,
      errorBuilder: (context, error, stackTrace) {
        debugPrint('IMAGE 1 DECODE ERROR: $error');
        debugPrint('$stackTrace');

        return _diagnosticScreen(
          title: 'IMAGE 1 DECODING FAILED',
          message:
              'STEP 5 FAILED: FLUTTER IMAGE DECODER\n\n'
              'HTTP download সফল হয়েছে.\n\n'
              'Bytes Received:\n${bytes.length}\n\n'
              'কিন্তু Flutter ছবিটি decode করতে পারেনি.\n\n'
              'Decoder Error:\n$error',
        );
      },
    );
  }

  // =========================================
  // DIAGNOSTIC DISPLAY
  // =========================================

  Widget _diagnosticScreen({
    required String title,
    required String message,
    bool showSpinner = false,
  }) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: const Color(0xFF090D0B),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                showSpinner ? Icons.sync : Icons.error_outline,
                color: showSpinner
                    ? const Color(0xFF27D66B)
                    : const Color(0xFFFF5252),
                size: 60,
              ),

              const SizedBox(height: 20),

              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFFF5252),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 20),

              if (showSpinner) ...[
                const CircularProgressIndicator(
                  color: Color(0xFF27D66B),
                ),
                const SizedBox(height: 20),
              ],

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF151D18),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFF27D66B),
                  ),
                ),
                child: SelectableText(
                  message,
                  textAlign: TextAlign.left,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'JABER FOOTBALL QUIZ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF27D66B),
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================
  // IMAGE 2
  // =========================================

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
        debugPrint('IMAGE 2 NETWORK ERROR: $error');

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

  // =========================================
  // MAIN BUILD
  // =========================================

  @override
  Widget build(BuildContext context) {
    if (_finished) {
  return EntryScreen(
    onAuthenticated: () {
      if (!mounted) return;

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const AppShell(),
        ),
      );
    },
  );
    }

    if (_showLoading) {
      return _loadingScreen();
    }

    return _jaberTechScreen();
  }

  // =========================================
  // IMAGE 1 SPLASH
  // =========================================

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

  // =========================================
  // LOADING SCREEN IMAGE 2
  // =========================================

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
              padding: const EdgeInsets.fromLTRB(
                24,
                40,
                24,
                35,
              ),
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
                          duration: const Duration(
                            milliseconds: 250,
                          ),
                          curve: Curves.easeOut,
                          width:
                              MediaQuery.of(context).size.width *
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
