import 'package:flutter/material.dart';

import '../models/clinical_answers.dart';
import 'auth/auth_widgets.dart';

/// Optional symptom questionnaire. Pops with [ClinicalAnswers] on "Analyze",
/// or null on "Skip" / back (audio only).
class SymptomFormScreen extends StatefulWidget {
  const SymptomFormScreen({super.key});

  @override
  State<SymptomFormScreen> createState() => _SymptomFormScreenState();
}

class _SymptomFormScreenState extends State<SymptomFormScreen> {
  final _age = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _days = TextEditingController();
  String? _sex;

  static const _symptoms = <String, String>{
    'tb_prior': 'Previously had TB',
    'hemoptysis': 'Coughing up blood',
    'weight_loss': 'Unexplained weight loss',
    'smoked_last_week': 'Smoked in the last week',
    'fever': 'Fever',
    'night_sweats': 'Night sweats',
  };
  final Map<String, bool> _yes = {for (final k in _symptoms.keys) k: false};

  @override
  void dispose() {
    for (final c in [_age, _height, _weight, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null until every field is filled, so empty input shows no error yet.
  ClinicalAnswers? get _answers {
    final age = int.tryParse(_age.text.trim());
    final days = int.tryParse(_days.text.trim());
    final h = double.tryParse(_height.text.trim().replaceAll(',', '.'));
    final w = double.tryParse(_weight.text.trim().replaceAll(',', '.'));
    if (age == null || days == null || h == null || w == null) return null;
    return ClinicalAnswers(
      age: age,
      sex: _sex ?? '',
      heightCm: h,
      weightKg: w,
      coughDays: days,
      tbPrior: _yes['tb_prior']!,
      hemoptysis: _yes['hemoptysis']!,
      weightLoss: _yes['weight_loss']!,
      smokedLastWeek: _yes['smoked_last_week']!,
      fever: _yes['fever']!,
      nightSweats: _yes['night_sweats']!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final answers = _answers;
    final error = answers?.validate();
    final complete = answers != null;

    Widget field(String label, TextEditingController c,
        {bool decimal = false}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AuthStyles.background,
      appBar: AppBar(
        backgroundColor: AuthStyles.background,
        elevation: 0,
        foregroundColor: AuthStyles.heading,
        title: const Text('Symptoms (optional)'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            field('Age (years)', _age),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: 'male', label: Text('Male')),
                ButtonSegment(value: 'female', label: Text('Female')),
              ],
              selected: {if (_sex != null) _sex!},
              onSelectionChanged: (s) =>
                  setState(() => _sex = s.isEmpty ? null : s.first),
            ),
            const SizedBox(height: 12),
            field('Height (cm)', _height, decimal: true),
            field('Weight (kg)', _weight, decimal: true),
            field('Cough duration (days)', _days),
            for (final e in _symptoms.entries)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AuthStyles.accent,
                title: Text(e.value),
                value: _yes[e.key]!,
                onChanged: (v) => setState(() => _yes[e.key] = v),
              ),
            if (complete && error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error,
                    style: const TextStyle(color: Colors.redAccent)),
              ),
            const SizedBox(height: 8),
            const Text(
              'Your answers are only used for this analysis and are not stored.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AuthStyles.subtle),
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: 'Analyze',
              onPressed: complete && error == null
                  ? () => Navigator.of(context).pop(answers)
                  : null,
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Skip'),
            ),
          ],
        ),
      ),
    );
  }
}
