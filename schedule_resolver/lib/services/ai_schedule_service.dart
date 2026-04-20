import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/task_model.dart';
import '../models/schedule_analysis.dart';
import 'dart:convert';

class AiScheduleService extends ChangeNotifier {
  ScheduleAnalysis? _currentAnalysis;
  bool _isLoading = false;
  String? _errorMessage;

  // 🔥 PUT YOUR REAL API KEY HERE
  final String _apikey = 'AIzaSyC3TQMDkXV0nsqgQF-PV9TrQinf9acSfRQ';

  ScheduleAnalysis? get currentAnalysis => _currentAnalysis;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> analyzeSchedule(List<TaskModel> tasks) async {
    if (_apikey.isEmpty || tasks.isEmpty) {
      _errorMessage = "Missing API key or no tasks";
      notifyListeners();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: _apikey,
      );

      final tasksJson = jsonEncode(
        tasks.map((t) => t.toJson()).toList(),
      );

      final prompt = '''
You are a STRICT scheduling engine.

You MUST output EXACTLY in this format:

Detected Conflicts:
- None OR list conflicts

Ranked Tasks:
1. Task name
2. Task name
3. Task name

Recommended Schedule:
- 08:00-09:00 Task Name 
- 09:00-10:00 Task Name 
- 10:00-11:00 Task Name

Explanation:
- short explanation only

IMPORTANT RULES:
- ALWAYS use 24-hour time format ONLY
- Use AM or PM
- 13:00 means 1 PM
- 14:00 means 2 PM
- NEVER convert to 12-hour format
- ALWAYS include Recommended Schedule
- NEVER skip any section
- NEVER change headings
- If no conflicts, write "None"

INPUT TASKS:
$tasksJson
''';

      final response = await model.generateContent([
        Content.text(prompt),
      ]);

      final text = response.text;

      if (text == null || text.trim().isEmpty) {
        _errorMessage = "AI returned empty response";
        return;
      }

      _currentAnalysis = _parseResponse(text);
    } catch (e) {
      _errorMessage = 'Failed: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  ScheduleAnalysis _parseResponse(String fullText) {
    String conflicts = "";
    String rankedTasks = "";
    String recommendedSchedule = "";
    String explanation = "";

    final sections = fullText.split(RegExp(r'\n(?=[A-Za-z ]+:)'));

    for (var section in sections) {
      if (section.startsWith('Detected Conflicts:')) {
        conflicts = section.replaceFirst('Detected Conflicts:', '').trim();
      } else if (section.startsWith('Ranked Tasks:')) {
        rankedTasks = section.replaceFirst('Ranked Tasks:', '').trim();
      } else if (section.startsWith('Recommended Schedule:')) {
        recommendedSchedule =
            section.replaceFirst('Recommended Schedule:', '').trim();
      } else if (section.startsWith('Explanation:')) {
        explanation = section.replaceFirst('Explanation:', '').trim();
      }
    }

    return ScheduleAnalysis(
      conflicts: conflicts,
      rankedTasks: rankedTasks,
      recommendedSchedule: recommendedSchedule,
      explanation: explanation,
    );
  }
}