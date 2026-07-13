import 'package:flutter/material.dart';

class QuestionsSummary extends StatelessWidget {
  const QuestionsSummary({super.key, required this.summaryData});
  final List<Map<String, Object>> summaryData;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: summaryData.map((data) {
        return Row(children: [
          Text(data['question_index'].toString()),
          const SizedBox(width: 20),
          Text(data['question'] as String),
          const SizedBox(width: 20),
          Text(data['correct_answer'] as String),
          const SizedBox(width: 20),
          Text(data['user_answer'] as String),
          const SizedBox(width: 20),
        ]);
      }).toList(),
    );
  }
}