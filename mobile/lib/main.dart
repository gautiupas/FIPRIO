
import 'package:flutter/material.dart';

void main() {
  runApp(const FiprioApp());
}

class FiprioApp extends StatelessWidget {
  const FiprioApp({super.key});

  static const Color primaryGreen = Color(0xFF176B2C);
  static const Color lightGreen = Color(0xFFE8F2E5);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FIPRIO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryGreen,
        ),
        useMaterial3: true,
      ),
      home: const WelcomeScreen(),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              const Icon(
                Icons.eco,
                size: 85,
                color: Color(0xFF176B2C),
              ),

              const SizedBox(height: 18),

              const Text(
                'FIPRIO',
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF176B2C),
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'Better Food.\nMeasurable You.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Improve your nutrition through smart insights, '
                'personalized recommendations and fresh food '
                'from Farmgrew.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.6,
                  color: Colors.black54,
                ),
              ),

              const Spacer(),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF176B2C),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Welcome to FIPRIO!',
                        ),
                      ),
                    );
                  },
                  child: const Text('Get Started'),
                ),
              ),

              const SizedBox(height: 14),

              OutlinedButton(
                onPressed: () {},
                child: const Text('I have an account'),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
