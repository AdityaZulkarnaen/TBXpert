import 'package:flutter/material.dart';

import '../models/clinical_answers.dart';
import 'auth/auth_widgets.dart';

/// Optional symptom questionnaire. Pops [ClinicalAnswers] on "Analyze",
/// [skipped] on "Skip" (audio only), or null on back (return to review).
class SymptomFormScreen extends StatefulWidget {
  const SymptomFormScreen({super.key, this.initial});

  /// Answers to prefill (the last ones submitted this session).
  final ClinicalAnswers? initial;

  static const Object skipped = Object();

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
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i == null) return;
    String num(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : '$v';
    _age.text = '${i.age}';
    _height.text = num(i.heightCm);
    _weight.text = num(i.weightKg);
    _days.text = '${i.coughDays}';
    _sex = i.sex;
    _yes['tb_prior'] = i.tbPrior;
    _yes['hemoptysis'] = i.hemoptysis;
    _yes['weight_loss'] = i.weightLoss;
    _yes['smoked_last_week'] = i.smokedLastWeek;
    _yes['fever'] = i.fever;
    _yes['night_sweats'] = i.nightSweats;
  }

  @override
  void dispose() {
    for (final c in [_age, _height, _weight, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _touched = false;

  ({ClinicalAnswers? answers, String? error}) get _parsed =>
      ClinicalAnswers.fromForm(
        age: _age.text,
        sex: _sex,
        height: _height.text,
        weight: _weight.text,
        coughDays: _days.text,
        tbPrior: _yes['tb_prior']!,
        hemoptysis: _yes['hemoptysis']!,
        weightLoss: _yes['weight_loss']!,
        smokedLastWeek: _yes['smoked_last_week']!,
        fever: _yes['fever']!,
        nightSweats: _yes['night_sweats']!,
      );

  @override
  Widget build(BuildContext context) {
    final answers = _parsed.answers;
    final error = _parsed.error;

    Widget field(String label, TextEditingController c,
        {bool decimal = false}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: c,
          onChanged: (_) => setState(() => _touched = true),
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
              onSelectionChanged: (s) => setState(() {
                _touched = true;
                _sex = s.isEmpty ? null : s.first;
              }),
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
            if (_touched && error != null)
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
              onPressed: answers != null
                  ? () => Navigator.of(context).pop(answers)
                  : null,
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(context).pop(SymptomFormScreen.skipped),
              child: const Text('Skip'),
            ),
          ],
        ),
      ),
    );
  }
}
