import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

// Brand gradient: linear-gradient(135deg, #00C9A7 0%, #1A7FFF 100%)
const Color _kTeal = Color(0xFF00C9A7);
const Color _kBlue = Color(0xFF1A7FFF);
const LinearGradient _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kTeal, _kBlue],
);

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    // Make status bar icons white on gradient background
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) context.go('/login');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: _kGrad),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // MediMe logo
              Image.asset(
                'assets/images/app_logo.png',
                width: 120,
                height: 120,
              ),

              const SizedBox(height: 20),

              // "MediMe" wordmark
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                  ),
                  children: [
                    TextSpan(text: 'Medi', style: TextStyle(color: Colors.white)),
                    TextSpan(text: 'Me', style: TextStyle(color: Color(0xFFA5F3FC))),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Tagline
              Text(
                'Your Health, Simplified',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.75),
                ),
              ),

              const Spacer(),

              // Bottom indicator pill
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

