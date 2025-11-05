// AI Makeup Tutorial App - Final Connected Version
// Works on Web + Android
// Backend: https://backend-kzoy.onrender.com
// Requires: http, image_picker, provider

import 'dart:convert';
import 'dart:io' show File;

import 'package:flutter/foundation.dart'; // for kIsWeb
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => MakeupAppState(),
      child: const MakeupTutorialApp(),
    ),
  );
}

class MakeupTutorialApp extends StatelessWidget {
  const MakeupTutorialApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Makeup Tutor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.pink),
      home: const HomeScreen(),
    );
  }
}

// ---------------------- MODELS ----------------------
class MakeupStep {
  final String area;
  final String instruction;
  final List<String> products;
  final String tips;

  MakeupStep({
    required this.area,
    required this.instruction,
    required this.products,
    required this.tips,
  });

  factory MakeupStep.fromJson(Map<String, dynamic> json) {
    return MakeupStep(
      area: json['area'],
      instruction: json['instruction'],
      products: List<String>.from(json['products']),
      tips: json['tips'],
    );
  }
}

class MakeupLook {
  final String id;
  final String name;
  final String occasion;
  final String difficulty;
  final String duration;
  final String description;
  final List<MakeupStep> steps;

  MakeupLook({
    required this.id,
    required this.name,
    required this.occasion,
    required this.difficulty,
    required this.duration,
    required this.description,
    required this.steps,
  });

  factory MakeupLook.fromJson(Map<String, dynamic> json) {
    return MakeupLook(
      id: json['id'],
      name: json['name'],
      occasion: json['occasion'],
      difficulty: json['difficulty'],
      duration: json['duration'],
      description: json['description'],
      steps: (json['steps'] as List)
          .map((step) => MakeupStep.fromJson(step))
          .toList(),
    );
  }
}

class FeedbackResponse {
  final String area;
  final int score;
  final String positive;
  final String improvement;
  final String tip;
  final Map<String, dynamic> colorAnalysis;
  final double symmetryScore;

  FeedbackResponse({
    required this.area,
    required this.score,
    required this.positive,
    required this.improvement,
    required this.tip,
    required this.colorAnalysis,
    required this.symmetryScore,
  });

  factory FeedbackResponse.fromJson(Map<String, dynamic> json) {
    return FeedbackResponse(
      area: json['area'],
      score: json['score'],
      positive: json['positive'],
      improvement: json['improvement'],
      tip: json['tip'],
      colorAnalysis: Map<String, dynamic>.from(json['color_analysis'] ?? {}),
      symmetryScore: (json['symmetry_score'] is num)
          ? (json['symmetry_score'] as num).toDouble()
          : 0.0,
    );
  }
}

// ---------------------- STATE ----------------------
class MakeupAppState extends ChangeNotifier {
  /// 🔗 Connect to your live backend here
  static String get baseUrl => 'https://backend-kzoy.onrender.com';

  List<MakeupLook> _looks = [];
  MakeupLook? _selectedLook;
  int _currentStep = 0;
  File? _userImage;
  File? _completedImage;
  FeedbackResponse? _feedback;
  bool _isLoading = false;

  Uint8List? _userWebImage;
  Uint8List? _completedWebImage;

  Uint8List? get userWebImage => _userWebImage;
  Uint8List? get completedWebImage => _completedWebImage;
  List<MakeupLook> get looks => _looks;
  MakeupLook? get selectedLook => _selectedLook;
  int get currentStep => _currentStep;
  File? get userImage => _userImage;
  File? get completedImage => _completedImage;
  FeedbackResponse? get feedback => _feedback;
  bool get isLoading => _isLoading;

  void setWebImage(Uint8List bytes, bool completed) {
    if (completed) {
      _completedWebImage = bytes;
    } else {
      _userWebImage = bytes;
    }
    notifyListeners();
  }

  Future<void> fetchLooks() async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await http.get(Uri.parse('$baseUrl/api/looks'));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        _looks = data.map((e) => MakeupLook.fromJson(e)).toList();
      } else {
        _looks = [];
      }
    } catch (e) {
      debugPrint("Error fetching looks: $e");
      _looks = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectLook(MakeupLook look) {
    _selectedLook = look;
    _currentStep = 0;
    _feedback = null;
    notifyListeners();
  }

  void setUserImage(File image) {
    _userImage = image;
    notifyListeners();
  }

  void setCompletedImage(File image) {
    _completedImage = image;
    notifyListeners();
  }

  Future<void> analyzeMakeup() async {
    if ((_userImage == null && _userWebImage == null) ||
        (_completedImage == null && _completedWebImage == null) ||
        _selectedLook == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/compare-makeup'),
      );

      if (kIsWeb) {
        request.files.add(http.MultipartFile.fromBytes(
            'original_file', _userWebImage!,
            filename: 'original.jpg'));
        request.files.add(http.MultipartFile.fromBytes(
            'current_file', _completedWebImage!,
            filename: 'current.jpg'));
      } else {
        request.files.add(await http.MultipartFile.fromPath(
            'original_file', _userImage!.path));
        request.files.add(await http.MultipartFile.fromPath(
            'current_file', _completedImage!.path));
      }

      request.fields['step_index'] = _currentStep.toString();
      request.fields['look_id'] = _selectedLook!.id;

      var response = await request.send();
      var body = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        _feedback = FeedbackResponse.fromJson(json.decode(body));
      } else {
        debugPrint("Error: ${response.statusCode} - $body");
      }
    } catch (e) {
      debugPrint('Error analyzing makeup: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void nextStep() {
    if (_selectedLook != null &&
        _currentStep < _selectedLook!.steps.length - 1) {
      _currentStep++;
      _feedback = null;
      _completedImage = null;
      _completedWebImage = null;
      notifyListeners();
    }
  }

  void redoStep() {
    _completedImage = null;
    _completedWebImage = null;
    _feedback = null;
    notifyListeners();
  }

  void reset() {
    _selectedLook = null;
    _currentStep = 0;
    _feedback = null;
    _userImage = null;
    _completedImage = null;
    _userWebImage = null;
    _completedWebImage = null;
    _looks.clear();
    notifyListeners();
  }
}

// ---------------------- UI ----------------------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MakeupAppState>().fetchLooks();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MakeupAppState>();

    return Scaffold(
      appBar: AppBar(title: const Text('AI Makeup Tutor')),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.looks.isEmpty
              ? const Center(child: Text("No looks available"))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: state.looks.length,
                  itemBuilder: (context, index) {
                    final look = state.looks[index];
                    return Card(
                      child: ListTile(
                        title: Text(look.name),
                        subtitle: Text(look.description),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          state.selectLook(look);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TutorialScreen()),
                          );
                        },
                      ),
                    );
                  },
                ),
    );
  }
}

// ---------------------- TUTORIAL SCREEN ----------------------
class TutorialScreen extends StatelessWidget {
  const TutorialScreen({super.key});

  Future<void> _pickImage(BuildContext context, bool completed) async {
    final picker = ImagePicker();
    final result = await picker.pickImage(source: ImageSource.gallery);
    if (result != null && context.mounted) {
      final state = context.read<MakeupAppState>();

      if (kIsWeb) {
        final bytes = await result.readAsBytes();
        state.setWebImage(bytes, completed);
        if (completed) await state.analyzeMakeup();
      } else {
        final file = File(result.path);
        if (completed) {
          state.setCompletedImage(file);
          await state.analyzeMakeup();
        } else {
          state.setUserImage(file);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MakeupAppState>();
    final look = state.selectedLook!;
    final step = look.steps[state.currentStep];

    return Scaffold(
      appBar: AppBar(title: Text(look.name)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Step ${state.currentStep + 1} of ${look.steps.length}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(step.area,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(step.instruction),
                    const SizedBox(height: 6),
                    Text("Tips: ${step.tips}",
                        style: const TextStyle(color: Colors.black54)),
                  ]),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Your Starting Photo:'),
          const SizedBox(height: 6),
          if (kIsWeb && state.userWebImage != null)
            Image.memory(state.userWebImage!)
          else if (state.userImage != null)
            Image.file(state.userImage!)
          else
            OutlinedButton.icon(
              onPressed: () => _pickImage(context, false),
              icon: const Icon(Icons.upload),
              label: const Text("Upload"),
            ),
          const SizedBox(height: 12),
          const Text('Upload After Completing This Step:'),
          const SizedBox(height: 6),
          if (kIsWeb && state.completedWebImage != null)
            Image.memory(state.completedWebImage!)
          else if (state.completedImage != null)
            Image.file(state.completedImage!)
          else
            OutlinedButton.icon(
              onPressed: () => _pickImage(context, true),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text("Upload Completed Step"),
            ),
          const SizedBox(height: 16),
          if (state.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (state.feedback != null)
            Card(
              color: Colors.pink.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('AI Feedback',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            Text('${state.feedback!.score}/100'),
                          ]),
                      const SizedBox(height: 6),
                      Text('Positive: ${state.feedback!.positive}'),
                      Text('Improvement: ${state.feedback!.improvement}'),
                      Text('Tip: ${state.feedback!.tip}'),
                    ]),
              ),
            ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: state.redoStep,
                child: const Text('Redo Step'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton(
                onPressed: state.nextStep,
                child: Text(state.currentStep < look.steps.length - 1
                    ? 'Next Step'
                    : 'Complete'),
              ),
            ),
          ])
        ]),
      ),
    );
  }
}
