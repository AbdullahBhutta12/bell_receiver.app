import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class StartScreen extends StatelessWidget {
  const StartScreen(this.startQuiz, {super.key});

  final void Function() startQuiz;

  @override
  Widget build(context) {
    return Container( // Container is a widget used for styling that provides a basic layout structure for a Flutter application
      decoration: BoxDecoration( // allows you to paint the background.
        gradient: LinearGradient( // smooth transition between colors.
          colors: [Colors.deepPurple, Colors.deepPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.3, 0.7],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Image.asset(
            'assets/images/quiz-logo.png', width: 300, color: Colors.white70),
            const SizedBox(height: 40),
            Text('Learn Flutter the fun way!', style: GoogleFonts.lato(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            )
            ),
            const SizedBox(height: 40),
            OutlinedButton.icon(
              onPressed: startQuiz, // Function to trigger quiz start
              icon: const Icon(Icons.arrow_right_alt),
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              label: const Text('Start Quiz'),
            )
          ],
        ),
      ),
    );
  }
}
