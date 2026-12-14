
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';

class EntryScreen extends StatefulWidget {
  final VoidCallback? onAuthenticated;

  const EntryScreen({
    super.key,
    this.onAuthenticated,
  });

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  static const Color background = Color(0xFF080D0B);
  static const Color green = Color(0xFF27D66B);
  static const Color surface = Color(0xFF151D18);

  final AuthService _auth = AuthService();

  final TextEditingController _emailController =
      TextEditingController();

  final TextEditingController _passwordController =
      TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _showAuthForm = false;
  bool _isRegister = false;
  bool _loading = false;
  bool _obscurePassword = true;

  String _appName = 'JABER FOOTBALL QUIZ';
  String _statusMessage = '';

  @override
  void initState() {
    super.initState();
    _loadAppName();
  }

  Future<void> _loadAppName() async {
    try {
      final result = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', 'home_app_name')
          .maybeSingle();

      final name = result?['value']?.toString().trim();

      if (!mounted) return;

      if (name != null && name.isNotEmpty) {
        setState(() {
          _appName = name;
        });
      }
    } catch (e) {
      debugPrint('APP NAME LOAD ERROR: $e');
    }
  }

  Future<void> _submitAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (email.isEmpty || password.isEmpty) {
      _showMessage('ইমেইল ও পাসওয়ার্ড লিখুন।');
      return;
    }

    if (!email.contains('@') || !email.contains('.')) {
      _showMessage('সঠিক ইমেইল ঠিকানা লিখুন।');
      return;
    }

    if (_isRegister) {
      if (password.length < 6) {
        _showMessage('পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।');
        return;
      }

      if (password != confirmPassword) {
        _showMessage('দুটি পাসওয়ার্ড মিলছে না।');
        return;
      }
    }

    setState(() {
      _loading = true;
      _statusMessage = '';
    });

    try {
      if (_isRegister) {
        final response = await _auth.signUp(
          email: email,
          password: password,
        );

        if (!mounted) return;

        if (response.session != null) {
          _showMessage('অ্যাকাউন্ট তৈরি হয়েছে।');
          widget.onAuthenticated?.call();
        } else {
          setState(() {
            _statusMessage =
                'অ্যাকাউন্ট তৈরি হয়েছে। আপনার ইমেইলে পাঠানো '
                'Verification Link খুলে অ্যাকাউন্ট যাচাই করুন।';
          });
        }
      } else {
        await _auth.signIn(
          email: email,
          password: password,
        );

        if (!mounted) return;

        _showMessage('লগইন সফল হয়েছে।');
        widget.onAuthenticated?.call();
      }
    } on AuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _statusMessage = _friendlyAuthError(e.message);
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _statusMessage =
            'একটি সমস্যা হয়েছে। ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।';
      });

      debugPrint('AUTH ERROR: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _friendlyAuthError(String message) {
    final error = message.toLowerCase();

    if (error.contains('invalid login credentials')) {
      return 'ইমেইল অথবা পাসওয়ার্ড সঠিক নয়।';
    }

    if (error.contains('email not confirmed')) {
      return 'প্রথমে আপনার ইমেইল Verification সম্পন্ন করুন।';
    }

    if (error.contains('user already registered')) {
      return 'এই ইমেইল দিয়ে আগে থেকেই অ্যাকাউন্ট তৈরি করা আছে।';
    }

    if (error.contains('password should be at least')) {
      return 'পাসওয়ার্ড আরও দীর্ঘ করুন।';
    }

    return message;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: surface,
      ),
    );
  }

  void _openAuthForm(bool register) {
    setState(() {
      _showAuthForm = true;
      _isRegister = register;
      _statusMessage = '';
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  void _backToEntry() {
    setState(() {
      _showAuthForm = false;
      _statusMessage = '';
      _emailController.clear();
      _passwordController.clear();
      _confirmPasswordController.clear();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 25,
              vertical: 24,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _showAuthForm
                  ? _buildAuthForm()
                  : _buildEntryPage(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntryPage() {
    return Column(
      key: const ValueKey('entry_page'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            color: green.withOpacity(0.12),
            shape: BoxShape.circle,
            border: Border.all(
              color: green.withOpacity(0.55),
              width: 1.5,
            ),
          ),
          child: const Icon(
            Icons.emoji_events_rounded,
            color: green,
            size: 52,
          ),
        ),

        const SizedBox(height: 24),

        Text(
          _appName,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),

        const SizedBox(height: 12),

        const Text(
          'ফুটবল জানুন, কুইজ খেলুন, বিশ্বকে চ্যালেঞ্জ করুন',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: green,
            fontSize: 14,
            height: 1.6,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 55),

        _buildSection(
          title: 'আপনার কি আগে থেকেই অ্যাকাউন্ট আছে?',
          description:
              'আগে অ্যাকাউন্ট তৈরি করে থাকলে নিচের বাটনে ক্লিক করুন।',
          buttonText: 'LOGIN',
          icon: Icons.login_rounded,
          onPressed: () => _openAuthForm(false),
        ),

        const SizedBox(height: 30),

        _buildSection(
          title: 'নতুন অ্যাকাউন্ট তৈরি করতে চান?',
          description:
              'নতুন ব্যবহারকারী হলে নিচের বাটনে ক্লিক করে অ্যাকাউন্ট তৈরি করুন।',
          buttonText: 'REGISTER',
          icon: Icons.person_add_alt_1_rounded,
          onPressed: () => _openAuthForm(true),
        ),

        const SizedBox(height: 48),

        const Text(
          'WELCOME TO THE WORLD OF FOOTBALL QUIZ',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white54,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }

  Widget _buildSection({
    required String title,
    required String description,
    required String buttonText,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: green.withOpacity(0.22),
        ),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 9),

          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.6,
            ),
          ),

          const SizedBox(height: 17),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(
                buttonText,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm() {
    return Column(
      key: const ValueKey('auth_form'),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: _backToEntry,
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: green,
            ),
          ),
        ),

        const SizedBox(height: 12),

        Icon(
          _isRegister
              ? Icons.person_add_alt_1_rounded
              : Icons.login_rounded,
          color: green,
          size: 64,
        ),

        const SizedBox(height: 18),

        Text(
          _isRegister ? 'CREATE ACCOUNT' : 'WELCOME BACK',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w900,
          ),
        ),

        const SizedBox(height: 9),

        Text(
          _isRegister
              ? 'নতুন অ্যাকাউন্ট তৈরি করুন'
              : 'আপনার অ্যাকাউন্টে লগইন করুন',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 14,
          ),
        ),

        const SizedBox(height: 30),

        _buildInput(
          controller: _emailController,
          label: 'Email Address',
          icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
        ),

        const SizedBox(height: 16),

        _buildInput(
          controller: _passwordController,
          label: 'Password',
          icon: Icons.lock_outline_rounded,
          obscure: _obscurePassword,
          suffix: IconButton(
            onPressed: () {
              setState(() {
                _obscurePassword = !_obscurePassword;
              });
            },
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_off
                  : Icons.visibility,
              color: Colors.white54,
            ),
          ),
        ),

        if (_isRegister) ...[
          const SizedBox(height: 16),
          _buildInput(
            controller: _confirmPasswordController,
            label: 'Confirm Password',
            icon: Icons.lock_reset_rounded,
            obscure: true,
          ),
        ],

        if (_statusMessage.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: green.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: green.withOpacity(0.35),
              ),
            ),
            child: Text(
              _statusMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],

        const SizedBox(height: 25),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _loading ? null : _submitAuth,
            style: FilledButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.black,
            ),
            child: _loading
                ? const SizedBox(
                    width: 23,
                    height: 23,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    _isRegister ? 'CREATE ACCOUNT' : 'LOGIN',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1,
                    ),
                  ),
          ),
        ),

        const SizedBox(height: 20),

        TextButton(
          onPressed: _loading
              ? null
              : () {
                  setState(() {
                    _isRegister = !_isRegister;
                    _statusMessage = '';
                    _passwordController.clear();
                    _confirmPasswordController.clear();
                  });
                },
          child: Text(
            _isRegister
                ? 'আগে থেকেই অ্যাকাউন্ট আছে? LOGIN'
                : 'নতুন অ্যাকাউন্ট তৈরি করুন',
            style: const TextStyle(
              color: green,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60),
        prefixIcon: Icon(icon, color: green),
        suffixIcon: suffix,
        filled: true,
        fillColor: surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(
            color: green.withOpacity(0.2),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: green,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}
