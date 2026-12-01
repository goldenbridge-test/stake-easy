import 'package:flutter/material.dart';
import '../../app_theme.dart';
import '../../shared/utils/motion.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingItem> _items = [
    OnboardingItem(
      title: 'Investissez dans le Futur',
      description:
          'Accédez aux meilleures opportunités Web3 et Finance Décentralisée avec une sécurité maximale.',
      icon: Icons.auto_awesome,
    ),
    OnboardingItem(
      title: 'Staking Simplifié',
      description: 'Générez des revenus passifs sur vos actifs numériques en quelques clics.',
      icon: Icons.account_balance_wallet,
    ),
    OnboardingItem(
      title: 'Suivi Premium',
      description:
          'Visualisez vos performances avec des graphiques avancés et une interface épurée.',
      icon: Icons.analytics,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemCount: _items.length,
            itemBuilder: (context, index) {
              return _buildPage(_items[index]);
            },
          ),
          Positioned(
            bottom: 40,
            left: 24,
            right: 24,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_items.length, (index) => _buildIndicator(index)),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () {
                    if (_currentPage < _items.length - 1) {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeInOut,
                      );
                    } else {
                      // push et non pushReplacement : l'AuthGate reste en bas de
                      // la pile et bascule sur la navigation après connexion.
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                      );
                    }
                  },
                  child: Text(_currentPage == _items.length - 1 ? 'Commencer' : 'Suivant'),
                ),
                const SizedBox(height: 12),
                if (_currentPage < _items.length - 1)
                  TextButton(
                    onPressed: () => _pageController.jumpToPage(_items.length - 1),
                    style: TextButton.styleFrom(foregroundColor: context.palette.textMuted),
                    child: const Text('Passer'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(OnboardingItem item) {
    final p = context.palette;
    final reduce = reduceMotionOf(context);
    return Padding(
      padding: const EdgeInsets.all(40.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/image.png',
                    height: 140,
                    width: 140,
                    fit: BoxFit.contain,
                  ),
                ),
              )
              .animate(onInit: reduce ? (c) => c.value = 1 : null)
              .scaleXY(begin: 0.94, duration: 420.ms, curve: Motion.enter)
              .fadeIn(),
          const SizedBox(height: 48),
          Text(
                item.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displayMedium,
              )
              .animate(onInit: reduce ? (c) => c.value = 1 : null)
              .slideY(begin: 0.15, duration: 360.ms, curve: Motion.enter)
              .fadeIn(),
          const SizedBox(height: 16),
          Text(
                item.description,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: p.textMuted),
              )
              .animate(
                delay: reduce ? Duration.zero : 120.ms,
                onInit: reduce ? (c) => c.value = 1 : null,
              )
              .slideY(begin: 0.15, duration: 360.ms, curve: Motion.enter)
              .fadeIn(),
        ],
      ),
    );
  }

  Widget _buildIndicator(int index) {
    bool isActive = _currentPage == index;
    return AnimatedContainer(
      duration: motionDuration(context, Motion.base),
      curve: Motion.spring,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      height: 6,
      width: isActive ? 20 : 6,
      decoration: BoxDecoration(
        color: isActive ? context.palette.accent : context.palette.surface2,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class OnboardingItem {
  final String title;
  final String description;
  final IconData icon;

  OnboardingItem({required this.title, required this.description, required this.icon});
}
