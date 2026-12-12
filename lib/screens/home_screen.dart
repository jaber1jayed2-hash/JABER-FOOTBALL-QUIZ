
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'quiz_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String coverUrl = '';
  String logoUrl = '';
  String? loadError;
  bool loading = true;

  // পরে তিনটি Category Button ফিরিয়ে আনতে false-এর জায়গায় true লিখবেন।
  static const bool showCategoryButtons = false;

  static const Color background = Color(0xFF090D0B);
  static const Color green = Color(0xFF27D66B);
  static const Color surface = Color(0xFF151D18);

  @override
  void initState() {
    super.initState();
    loadHomeSettings();
  }

  Future<void> loadHomeSettings() async {
    if (mounted) {
      setState(() {
        loading = true;
        loadError = null;
      });
    }

    try {
      final data = await Supabase.instance.client
          .from('app_settings')
          .select('key, value')
          .inFilter('key', [
        'home_cover_url',
        'home_logo_url',
      ]);

      String cover = '';
      String logo = '';

      for (final item in data) {
        final key = item['key']?.toString() ?? '';
        final value = item['value']?.toString() ?? '';

        if (key == 'home_cover_url') {
          cover = value;
        } else if (key == 'home_logo_url') {
          logo = value;
        }
      }

      if (!mounted) return;

      setState(() {
        coverUrl = cover;
        logoUrl = logo;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loading = false;
        loadError = e.toString();
      });
    }
  }

  void openQuiz({
    String? category,
    String? mode,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => QuizScreen(
          initialCategory: category,
          initialMode: mode,
        ),
      ),
    );
  }

  Widget buildLogo() {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: const Color(0xFF164B2C),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: logoUrl.isNotEmpty
          ? Image.network(
              logoUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return const Icon(
                  Icons.sports_soccer,
                  color: green,
                  size: 35,
                );
              },
            )
          : const Icon(
              Icons.sports_soccer,
              color: green,
              size: 35,
            ),
    );
  }

  Widget buildCover() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: double.infinity,
        height: 190,
        child: coverUrl.isNotEmpty
            ? Image.network(
                coverUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    color: const Color(0xFF164B2C),
                    child: const Icon(
                      Icons.broken_image,
                      size: 55,
                      color: Colors.white70,
                    ),
                  );
                },
              )
            : Container(
                color: const Color(0xFF164B2C),
                child: const Icon(
                  Icons.image,
                  size: 55,
                  color: Colors.white70,
                ),
              ),
      ),
    );
  }

  Widget buildSectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }

  Widget buildQuizGrid() {
    final quizItems = [
      _QuizItem(
        icon: Icons.quiz,
        title: 'General MCQ',
        mode: 'general_mcq',
      ),

      // এই তিনটি বাটন শুধু showCategoryButtons = true হলে দেখা যাবে।
      if (showCategoryButtons)
        _QuizItem(
          icon: Icons.person,
          title: 'Player Quiz',
          category: 'player',
        ),

      if (showCategoryButtons)
        _QuizItem(
          icon: Icons.shield,
          title: 'Club Quiz',
          category: 'club',
        ),

      if (showCategoryButtons)
        _QuizItem(
          icon: Icons.flag,
          title: 'Country Quiz',
          category: 'country',
        ),

      _QuizItem(
        icon: Icons.person_search,
        title: 'Guess the Player',
        mode: 'guess_player',
      ),
      _QuizItem(
        icon: Icons.sports_soccer,
        title: 'Guess the Club',
        mode: 'guess_club',
      ),
      _QuizItem(
        icon: Icons.flag_outlined,
        title: 'Guess the Country',
        mode: 'guess_country',
      ),
      _QuizItem(
        icon: Icons.checkroom,
        title: 'Guess the Jersey',
        mode: 'guess_jersey',
      ),
      _QuizItem(
        icon: Icons.stadium,
        title: 'Guess the Stadium',
        mode: 'guess_stadium',
      ),
      _QuizItem(
        icon: Icons.visibility,
        title: 'Guess the Silhouette',
        mode: 'guess_silhouette',
      ),
      _QuizItem(
        icon: Icons.lightbulb_outline,
        title: 'Guess by Clues',
        mode: 'guess_clues',
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: quizItems.length,
      gridDelegate:
          const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.35,
      ),
      itemBuilder: (context, index) {
        final item = quizItems[index];

        return _HomeTile(
          icon: item.icon,
          title: item.title,
          onTap: () {
            openQuiz(
              category: item.category,
              mode: item.mode,
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: loadHomeSettings,
        color: green,
        backgroundColor: surface,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(18),
          children: [
            if (loading)
              const LinearProgressIndicator(
                color: green,
                backgroundColor: Color(0xFF164B2C),
              ),

            if (loadError != null) ...[
              const SizedBox(height: 10),
              Text(
                'সেটিংস লোড করা যায়নি: $loadError',
                style: const TextStyle(
                  color: Colors.redAccent,
                ),
              ),
              TextButton(
                onPressed: loadHomeSettings,
                child: const Text('আবার চেষ্টা করুন'),
              ),
            ],

            Row(
              children: [
                buildLogo(),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'WELCOME TO FOOTBALL QUIZ',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            buildCover(),

            const SizedBox(height: 25),

            buildSectionTitle(
              'আপনার ফুটবল জগৎ',
              subtitle: 'আপনার পছন্দের কুইজ নির্বাচন করুন',
            ),

            const SizedBox(height: 14),

            buildQuizGrid(),

            const SizedBox(height: 15),
          ],
        ),
      ),
    );
  }
}

class _QuizItem {
  final IconData icon;
  final String title;
  final String? category;
  final String? mode;

  const _QuizItem({
    required this.icon,
    required this.title,
    this.category,
    this.mode,
  });
}

class _HomeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _HomeTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF151D18),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFF27D66B).withOpacity(0.15),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: const Color(0xFF27D66B),
                size: 31,
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
