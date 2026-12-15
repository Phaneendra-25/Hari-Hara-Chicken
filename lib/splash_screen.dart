import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'app_logo.dart';

import 'models.dart';

class SplashScreen extends StatefulWidget {
  final Widget child; // the app shown after the splash
  const SplashScreen({super.key, required this.child});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool done = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: 600.ms,
      child: done ? widget.child : _splash(),
    );
  }

  Widget _splash() {
    return Scaffold(
      key: const ValueKey('splash'),
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [brand, Color(0xFFE57373)],
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const AppLogo(size: 90),
            )
                .animate()
                .scale(duration: 700.ms, curve: Curves.elasticOut)
                .then()
                .shimmer(duration: 900.ms, color: Colors.red.shade100),
            const SizedBox(height: 24),
            const Text('Hari Hara',
                    style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white))
                .animate()
                .fadeIn(delay: 400.ms)
                .slideY(begin: 0.4),
            const Text('Fresh Chicken',
                    style: TextStyle(fontSize: 18, color: Colors.white70))
                .animate()
                .fadeIn(delay: 650.ms)
                .slideY(begin: 0.4),
            const SizedBox(height: 40),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: Colors.white),
            ).animate().fadeIn(delay: 1000.ms),
          ],
        ),
      ),
    );
  }
}