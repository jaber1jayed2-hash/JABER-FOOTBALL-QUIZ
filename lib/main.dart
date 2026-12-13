
import 'dart:async';
import 'dart:ui';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/app_shell.dart';

// =========================================
// GLOBAL ERROR DIAGNOSTIC SYSTEM
// =========================================

class JaberDiagnostic {
  static final ValueNotifier<DiagnosticReport?> error =
      ValueNotifier<DiagnosticReport?>(null);

  static String? lastError;

  static void capture(
    Object exception,
    StackTrace stackTrace, {
    required String location,
    String type = 'UNKNOWN ERROR',
  }) {
    final report = DiagnosticReport(
      type: type,
      location: location,
      message: exception.toString(),
      stackTrace: stackTrace.toString(),
      time: DateTime.now(),
      platform: Platform.operatingSystem,
    );

    lastError = report.message;

    debugPrint('''
========== JABER DIAGNOSTIC ==========
TYPE: ${report.type}
LOCATION: ${report.location}
TIME: ${report.time}
PLATFORM: ${report.platform}
ERROR:
${report.message}

STACK TRACE:
${report.stackTrace}
=====================================
''');

    error.value = report;
  }

  static void clear() {
    error.value = null;
  }
}

class DiagnosticReport {
  final String type;
  final String location;
  final String message;
  final String stackTrace;
  final DateTime time;
  final String platform;

  DiagnosticReport({
    required this.type,
    required this.location,
    required this.message,
    required this.stackTrace,
    required this.time,
    required this.platform,
  });

  String get fullReport {
    return '''
JABER FOOTBALL QUIZ
ERROR DIAGNOSTIC REPORT

Error Type:
$type

Location:
$location

Date and Time:
$time

Platform:
$platform

Error Message:
$message

Stack Trace:
$stackTrace

================================
''';
  }
}

// =========================================
// APP BOOTSTRAP CONTROLLER
// =========================================

class JaberBootstrapController {
  static bool initialized = false;
  static bool initializing = false;

  static Future<void> initialize() async {
    if (initialized || initializing) return;

    initializing = true;

    try {
      debugPrint('JABER: SUPABASE INITIALIZATION STARTED');

      await Supabase.initialize(
        url: 'https://cuvfoltgtopchiugrbuf.supabase.co',
        anonKey: 'sb_publishable_9Ap4_wNTgEujxZy8wq4sKg_x1IsQd8D',
      ).timeout(const Duration(seconds: 40));

      initialized = true;

      debugPrint('JABER: SUPABASE INITIALIZATION SUCCESS');
    } catch (e, st) {
      JaberDiagnostic.capture(
        e,
        st,
        location: 'Supabase.initialize()',
        type: 'SUPABASE INITIALIZATION ERROR',
      );

      rethrow;
    } finally {
      initializing = false;
    }
  }
}

// =========================================
// MAIN
// =========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Flutter framework errors
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);

    JaberDiagnostic.capture(
      details.exception,
      details.stack ?? StackTrace.current,
      location: 'Flutter Framework',
      type: 'FLUTTER FRAMEWORK ERROR',
    );
  };

  // Errors outside Flutter framework
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    JaberDiagnostic.capture(
      error,
      stackTrace,
      location: 'Platform Dispatcher',
      type: 'PLATFORM / ASYNC ERROR',
    );

    return true;
  };

  // Start UI before initializing Supabase.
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

      // Global diagnostic overlay.
      builder: (context, child) {
        return ValueListenableBuilder<DiagnosticReport?>(
          valueListenable: JaberDiagnostic.error,
          builder: (context, report, _) {
            if (report != null) {
              return DiagnosticScreen(
                report: report,
                onRetry: () {
                  JaberDiagnostic.clear();
                },
              );
            }

            return child ?? const SizedBox.shrink();
          },
        );
      },

      home: const SupabaseBootstrapScreen(),
    );
  }
}

// =========================================
// SUPABASE BOOTSTRAP SCREEN
// =========================================

class SupabaseBootstrapScreen extends StatefulWidget {
  const SupabaseBootstrapScreen({super.key});

  @override
  State<SupabaseBootstrapScreen> createState() =>
      _SupabaseBootstrapScreenState();
}

class _SupabaseBootstrapScreenState
    extends State<SupabaseBootstrapScreen> {
  bool _loading = true;
  String? _error;
  String _status = 'Starting application...';
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
      _status = 'Connecting to Supabase...';
    });

    _attempt++;

    try {
      await JaberBootstrapController.initialize();

      if (!mounted) return;

      setState(() {
        _loading = false;
        _status = 'Supabase initialized successfully.';
      });
    } catch (e, st) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
        _status = 'Supabase initialization failed.';
      });

      debugPrint('BOOTSTRAP FAILURE: $e');
      debugPrint('$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: const Color(0xFF090D0B),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.sports_soccer,
                  color: Color(0xFF27D66B),
                  size: 65,
                ),
                const SizedBox(height: 22),
                const Text(
                  'JABER FOOTBALL QUIZ',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF27D66B),
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                const CircularProgressIndicator(
                  color: Color(0xFF27D66B),
                ),
                const SizedBox(height: 20),
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 10),
                Text(
                  'Initialization attempt: $_attempt',
                  style: const TextStyle(
                    color: Colors.white38,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_error != null) {
      final report = DiagnosticReport(
        type: 'SUPABASE INITIALIZATION ERROR',
        location: 'SupabaseBootstrapScreen._initialize()',
        message: _error!,
        stackTrace: 'See Flutter console logs for the full trace.',
        time: DateTime.now(),
        platform: Platform.operatingSystem,
      );

      return DiagnosticScreen(
        report: report,
        onRetry: _initialize,
      );
    }

    return const StartupScreen();
  }
}

// =========================================
// DIAGNOSTIC SCREEN
// =========================================

class DiagnosticScreen extends StatelessWidget {
  final DiagnosticReport report;
  final VoidCallback? onRetry;

  const DiagnosticScreen({
    super.key,
    required this.report,
    this.onRetry,
  });

  Future<void> _copyReport(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: report.fullReport),
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('সম্পূর্ণ Error Report কপি হয়েছে।'),
        backgroundColor: Color(0xFF176B3B),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D0B),
      appBar: AppBar(
        title: const Text('SYSTEM DIAGNOSTIC'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.redAccent,
                size: 65,
              ),
              const SizedBox(height: 14),
              const Text(
                'APPLICATION ERROR DETECTED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'অ্যাপ চালু আছে। নিচে পাওয়া Error-এর বিস্তারিত দেওয়া হলো।',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),

              _section(
                'ERROR TYPE',
                report.type,
              ),
              _section(
                'ERROR LOCATION',
                report.location,
              ),
              _section(
                'DATE AND TIME',
                report.time.toString(),
              ),
              _section(
                'DEVICE PLATFORM',
                report.platform,
              ),
              _section(
                'ERROR MESSAGE',
                report.message,
              ),
              _section(
                'STACK TRACE',
                report.stackTrace,
              ),

              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: () => _copyReport(context),
                icon: const Icon(Icons.copy),
                label: const Text('COPY FULL ERROR REPORT'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF27D66B),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.all(15),
                ),
              ),

              if (onRetry != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('RETRY'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF27D66B),
                    padding: const EdgeInsets.all(15),
                  ),
                ),
              ],

              const SizedBox(height: 20),

              const Text(
                'JABER FOOTBALL QUIZ • DIAGNOSTIC SYSTEM',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF27D66B),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title, String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151D18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF304536),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF27D66B),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 9),
          SelectableText(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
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

    _initializeStartup();
  }

  Future<void> _initializeStartup() async {
    try {
      await _loadSettings();

      if (!mounted) return;

      _blurController.duration =
          Duration(seconds: _blurSeconds);

      await _startSequence();
    } catch (e, st) {
      JaberDiagnostic.capture(
        e,
        st,
        location: 'StartupScreen._initializeStartup()',
        type: 'STARTUP INITIALIZATION ERROR',
      );
    }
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

      if (returnedKey?.toString() !=
          'loading_image_1_url') {
        _image1Error = 'KEY MISMATCH';

        _setDiagnostic(
          'STEP 1 FAILED: KEY MISMATCH\n\n'
          'Expected key:\nloading_image_1_url\n\n'
          'Actual key:\n$returnedKey',
        );
        return;
      }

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
    } catch (e, st) {
      _image1Url = null;
      _image1Error = 'SUPABASE QUERY EXCEPTION';

      debugPrint('IMAGE 1 QUERY ERROR: $e');
      debugPrint('$st');

      _setDiagnostic(
        'STEP 1 FAILED: SUPABASE QUERY EXCEPTION\n\n'
        'Query চালানোর সময় Exception হয়েছে.\n\n'
        'Error:\n$e\n\n'
        'Stack Trace:\n$st',
      );
    }
  }

  // =========================================
  // IMAGE 1: HTTP DOWNLOAD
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

      client = HttpClient();
      client.connectionTimeout =
          const Duration(seconds: 20);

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
          response.headers.contentType?.toString() ??
              'Unknown';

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
    } catch (e, st) {
      _image1Bytes = null;
      _image1Error = 'HTTP DOWNLOAD EXCEPTION';

      debugPrint('IMAGE 1 HTTP ERROR: $e');
      debugPrint('$st');

      _setDiagnostic(
        'STEP 3 FAILED: HTTP DOWNLOAD EXCEPTION\n\n'
        'URL পাওয়া গেছে.\n'
        'কিন্তু HTTP request অথবা download '
        'সম্পন্ন হয়নি.\n\n'
        'Error:\n$e\n\n'
        'Stack Trace:\n$st',
      );
    } finally {
      client?.close(force: true);
    }
  }

  // =========================================
  // DIAGNOSTIC STATE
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
              (value != null && value.isNotEmpty)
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
    } catch (e, st) {
      debugPrint('OTHER SETTINGS ERROR: $e');
      debugPrint('$st');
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
    final parsed = int.tryParse(value.toString());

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
        milliseconds:
            (_progressSeconds * 1000 / 100).round(),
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
              'Decoder Error:\n$error\n\n'
              'Stack Trace:\n$stackTrace',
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
                showSpinner
                    ? Icons.sync
                    : Icons.error_outline,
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
        debugPrint('$stackTrace');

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
      return const AppShell();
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
                          duration:
                              const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          width:
                              MediaQuery.of(context).size.width *
                                  (_progress / 100),
                          height: 12,
                          decoration: BoxDecoration(
                            color: const Color(0xFF27D66B),
                            borderRadius:
                                BorderRadius.circular(30),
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
