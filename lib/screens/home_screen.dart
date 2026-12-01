import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../models/clinical_answers.dart';
import '../services/api_service.dart';
import '../services/consult_request.dart';
import '../widgets/waveform.dart';
import 'auth/auth_widgets.dart';
import 'symptom_form_screen.dart';

/// Steps of the cough-screening flow shown on the Diagnose tab.
enum _Phase { idle, recording, review, analyzing, result }

/// Diagnose screen: records a short cough sample with a live sound-level
/// waveform, lets the user retake / replay / analyze it, then shows a (mocked)
/// AI screening result.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onConsult});

  /// Invoked when the user taps "Tanya ke AI" on the result screen; routes
  /// them to the Consult tab. Null disables the button.
  final VoidCallback? onConsult;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Recording is capped at this many seconds; surfaced to the user up front.
  static const int _maxSeconds = 4;

  /// Amplitude poll interval. ~44 samples fill the 4s window.
  static const Duration _sampleInterval = Duration(milliseconds: 90);
  static const int _maxSamples = 44;

  /// dBFS treated as silence; louder values map up towards 1.0.
  static const double _floorDb = -45;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final ApiService _api = ApiService();

  _Phase _phase = _Phase.idle;
  final List<double> _samples = <double>[];
  int _elapsedMs = 0;
  String? _recordingPath;
  PredictionResult? _result;
  bool _playing = false;

  Timer? _ticker;
  StreamSubscription<Amplitude>? _ampSub;
  StreamSubscription<void>? _playerCompleteSub;

  @override
  void initState() {
    super.initState();
    _playerCompleteSub = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = false);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _ampSub?.cancel();
    _playerCompleteSub?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  // ───────────────────────────── recording ─────────────────────────────────

  Future<void> _startRecording() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Microphone permission is required to record a cough sample.',
          ),
          action: SnackBarAction(label: 'Settings', onPressed: openAppSettings),
        ),
      );
      return;
    }

    try {
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/cough_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );

      if (!mounted) return;
      setState(() {
        _phase = _Phase.recording;
        _samples.clear();
        _elapsedMs = 0;
        _recordingPath = path;
        _result = null;
      });

      _ampSub =
          _recorder.onAmplitudeChanged(_sampleInterval).listen(_onAmplitude);

      // Drives the visible timer and the hard auto-stop at the cap.
      _ticker = Timer.periodic(_sampleInterval, (_) {
        if (!mounted) return;
        setState(() => _elapsedMs += _sampleInterval.inMilliseconds);
        if (_elapsedMs >= _maxSeconds * 1000) {
          _stopRecording();
        }
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not start recording.')),
      );
      setState(() => _phase = _Phase.idle);
    }
  }

  void _onAmplitude(Amplitude amp) {
    if (!mounted) return;
    // dBFS (≤ 0) → 0..1. Floor noise so silence reads as a faint line.
    final double norm =
        ((amp.current - _floorDb) / (0 - _floorDb)).clamp(0.0, 1.0);
    setState(() {
      _samples.add(math.max(0.04, norm));
      if (_samples.length > _maxSamples) _samples.removeAt(0);
    });
  }

  Future<void> _stopRecording() async {
    _ticker?.cancel();
    _ticker = null;
    await _ampSub?.cancel();
    _ampSub = null;

    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = null;
    }
    if (!mounted) return;

    if (path == null || _samples.isEmpty) {
      setState(() => _phase = _Phase.idle);
      return;
    }
    setState(() {
      _recordingPath = path;
      _phase = _Phase.review;
    });
  }

  // ─────────────────────────────── upload ──────────────────────────────────

  /// Lets the user pick an existing audio file and jump straight to review.
  Future<void> _pickFile() async {
    FilePickerResult? picked;
    try {
      picked = await FilePicker.platform.pickFiles(type: FileType.audio);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
      return;
    }
    final path = picked?.files.single.path;
    if (path == null) return; // user cancelled

    await _safeStop();

    // We have no live amplitude trace for an uploaded clip, so synthesise a
    // representative waveform for the review / result views. Duration comes
    // from the player when available, falling back to the recording cap.
    int durationMs = _maxSeconds * 1000;
    try {
      await _player.setSource(DeviceFileSource(path));
      final d = await _player.getDuration();
      if (d != null && d.inMilliseconds > 0) durationMs = d.inMilliseconds;
    } catch (_) {
      // ignore — fall back to the default duration.
    }
    if (!mounted) return;

    final rng = math.Random();
    setState(() {
      _recordingPath = path;
      _elapsedMs = durationMs;
      _result = null;
      _playing = false;
      _samples
        ..clear()
        ..addAll(List.generate(
          _maxSamples,
          (_) => 0.15 + rng.nextDouble() * 0.85,
        ));
      _phase = _Phase.review;
    });
  }

  // ─────────────────────────────── review ──────────────────────────────────

  /// Stops playback without letting a player error (e.g. the audio plugin not
  /// being registered) bubble up and block retake / analyze.
  Future<void> _safeStop() async {
    try {
      await _player.stop();
    } catch (_) {
      // ignore — playback is non-critical to the recording flow.
    }
  }

  Future<void> _togglePlayback() async {
    final path = _recordingPath;
    if (path == null) return;
    if (_playing) {
      await _safeStop();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      await _player.play(DeviceFileSource(path));
      if (mounted) setState(() => _playing = true);
    } catch (_) {
      if (mounted) setState(() => _playing = false);
    }
  }

  Future<void> _retake() async {
    await _safeStop();
    setState(() {
      _playing = false;
      _samples.clear();
      _elapsedMs = 0;
      _result = null;
    });
    await _startRecording();
  }

  bool _formOpen = false;
  // Last submitted answers, kept in memory only so a retry after a failed
  // analysis does not reopen an empty form.
  ClinicalAnswers? _lastAnswers;

  /// Review -> symptom form -> analysis. Back returns to review; "Skip"
  /// sends audio only.
  Future<void> _analyze() async {
    await _safeStop();
    if (!mounted || _recordingPath == null || _formOpen) return;
    _formOpen = true;
    final Object? res;
    try {
      res = await Navigator.of(context).push<Object?>(
        MaterialPageRoute(
            builder: (_) => SymptomFormScreen(initial: _lastAnswers)),
      );
    } finally {
      _formOpen = false;
    }
    if (!mounted || res == null) return; // back: stay on review
    if (res is ClinicalAnswers) _lastAnswers = res;
    await _upload(res is ClinicalAnswers ? res : null);
  }

  Future<void> _upload(ClinicalAnswers? clinical) async {
    final path = _recordingPath;
    if (path == null) return;
    setState(() {
      _playing = false;
      _phase = _Phase.analyzing;
    });
    try {
      final result = await _api.uploadCoughAudio(path, clinical: clinical);
      if (!mounted) return;
      setState(() {
        _result = result;
        _phase = _Phase.result;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e is ApiException
              ? e.message
              : 'Failed to analyze. Check your connection and retry.'),
        ),
      );
      setState(() => _phase = _Phase.review);
    }
  }

  void _reset() {
    _safeStop();
    setState(() {
      _phase = _Phase.idle;
      _playing = false;
      _samples.clear();
      _elapsedMs = 0;
      _recordingPath = null;
      _result = null;
      _lastAnswers = null;
    });
  }

  void _consultAboutResult() {
    final result = _result;
    if (result == null) return;
    final score = result.tbScore.toStringAsFixed(1);
    final status = result.isPositive ? 'TB indicated' : 'No TB indicated';
    final prompt = 'My cough screening result: $status. TB score: $score/100 '
        '(0 = no TB, 100 = TB indicated). Please explain what it means, '
        'how serious it is, and the recommended next steps.';
    ConsultRequest.instance.submit(prompt);
    widget.onConsult?.call();
  }

  // ─────────────────────────────── build ───────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: switch (_phase) {
          _Phase.idle => _IdleView(
              maxSeconds: _maxSeconds,
              onRecord: _startRecording,
              onPickFile: _pickFile,
            ),
          _Phase.recording => _RecordingView(
              samples: _samples,
              slots: _maxSamples,
              elapsedMs: _elapsedMs,
              onStop: _stopRecording,
            ),
          _Phase.review => _ReviewView(
              samples: _samples,
              durationSeconds: (_elapsedMs / 1000).clamp(1, _maxSeconds),
              playing: _playing,
              onPlay: _togglePlayback,
              onRetake: _retake,
              onAnalyze: _analyze,
            ),
          _Phase.analyzing => _AnalyzingView(samples: _samples),
          _Phase.result => _ResultView(
              samples: _samples,
              durationSeconds: (_elapsedMs / 1000).clamp(1, _maxSeconds),
              result: _result!,
              onDone: _reset,
              onConsult: widget.onConsult == null ? null : _consultAboutResult,
            ),
        },
      ),
    );
  }
}

// ──────────────────────────── phase: idle ──────────────────────────────────

class _IdleView extends StatelessWidget {
  const _IdleView({
    required this.maxSeconds,
    required this.onRecord,
    required this.onPickFile,
  });

  final int maxSeconds;
  final VoidCallback onRecord;
  final VoidCallback onPickFile;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  const _MicCircle(size: 132, iconSize: 56),
                  const Spacer(flex: 1),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Effortless control\nwith TBExpert',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        color: AuthStyles.heading,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    "Identify tuberculosis symptoms through TBExpert's "
                    'advanced AI voice command feature.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: AuthStyles.subtle,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _HintChip(
                    text: 'Recording stops automatically after ${maxSeconds}s',
                  ),
                  const Spacer(flex: 3),
                  Row(
                    children: [
                      _PickFileButton(onTap: onPickFile),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GradientButton(
                          label: 'Record now',
                          onPressed: onRecord,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Square outlined button that opens the audio file picker, sitting to the
/// left of the primary "Record now" action.
class _PickFileButton extends StatelessWidget {
  const _PickFileButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AuthStyles.accent, width: 1.6),
          ),
          child: const Icon(
            Icons.upload_file_rounded,
            color: AuthStyles.accent,
            size: 24,
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── phase: recording ────────────────────────────────

class _RecordingView extends StatelessWidget {
  const _RecordingView({
    required this.samples,
    required this.slots,
    required this.elapsedMs,
    required this.onStop,
  });

  final List<double> samples;
  final int slots;
  final int elapsedMs;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const _ScreenTitle('TBExpert Recording'),
        const Spacer(flex: 2),
        WaveformView(samples: samples, slots: slots),
        const Spacer(flex: 3),
        _RecordButton(elapsedMs: elapsedMs, onTap: onStop),
        const Spacer(flex: 2),
      ],
    );
  }
}

/// Teal gradient circle showing the live timer; tapping ends the recording.
class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.elapsedMs, required this.onTap});

  final int elapsedMs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final seconds = elapsedMs ~/ 1000;
    final hundredths = (elapsedMs % 1000) ~/ 10;
    final label = '00:${seconds.toString().padLeft(2, '0')}'
        '.${hundredths.toString().padLeft(2, '0')}';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AuthStyles.buttonGradient,
          boxShadow: [
            BoxShadow(
              color: AuthStyles.accent.withValues(alpha: 0.35),
              blurRadius: 30,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 6),
            const Icon(Icons.stop_rounded, color: Colors.white, size: 28),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── phase: review ─────────────────────────────────

class _ReviewView extends StatelessWidget {
  const _ReviewView({
    required this.samples,
    required this.durationSeconds,
    required this.playing,
    required this.onPlay,
    required this.onRetake,
    required this.onAnalyze,
  });

  final List<double> samples;
  final num durationSeconds;
  final bool playing;
  final VoidCallback onPlay;
  final VoidCallback onRetake;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const _ScreenTitle('Review your recording'),
        const Spacer(flex: 2),
        WaveformView(samples: samples),
        const SizedBox(height: 8),
        _TimeAxis(durationSeconds: durationSeconds),
        const Spacer(flex: 2),
        // Replay control.
        GestureDetector(
          onTap: onPlay,
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AuthStyles.buttonGradient,
              boxShadow: [
                BoxShadow(
                  color: AuthStyles.accent.withValues(alpha: 0.25),
                  blurRadius: 20,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Icon(
              playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          playing ? 'Playing…' : 'Tap to replay',
          style: const TextStyle(fontSize: 13, color: AuthStyles.subtle),
        ),
        const Spacer(flex: 3),
        GradientButton(label: 'Analyze now', onPressed: onAnalyze),
        const SizedBox(height: 12),
        _OutlineButton(
          label: 'Retake',
          icon: Icons.refresh_rounded,
          onPressed: onRetake,
        ),
      ],
    );
  }
}

// ────────────────────────── phase: analyzing ───────────────────────────────

class _AnalyzingView extends StatelessWidget {
  const _AnalyzingView({required this.samples});

  final List<double> samples;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const _ScreenTitle('Analyzing…'),
        const Spacer(flex: 2),
        Opacity(opacity: 0.6, child: WaveformView(samples: samples)),
        const Spacer(flex: 2),
        const CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(AuthStyles.accent),
        ),
        const SizedBox(height: 16),
        const Text(
          'AI is analyzing your cough pattern…',
          style: TextStyle(fontSize: 14, color: AuthStyles.subtle),
        ),
        const Spacer(flex: 3),
      ],
    );
  }
}

// ─────────────────────────── phase: result ─────────────────────────────────

class _ResultView extends StatelessWidget {
  const _ResultView({
    required this.samples,
    required this.durationSeconds,
    required this.result,
    required this.onDone,
    this.onConsult,
  });

  final List<double> samples;
  final num durationSeconds;
  final PredictionResult result;
  final VoidCallback onDone;
  final VoidCallback? onConsult;

  @override
  Widget build(BuildContext context) {
    final bool positive = result.isPositive;
    final String scoreText = result.tbScore.toStringAsFixed(1);
    final String message = positive
        ? 'AI voice detection suggests potential TB symptoms.'
        : 'No TB symptoms detected in your cough pattern.';

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const _ScreenTitle('TB Screening Result'),
                  const Spacer(flex: 2),
                  WaveformView(samples: samples),
                  const SizedBox(height: 8),
                  _TimeAxis(durationSeconds: durationSeconds),
                  const Spacer(flex: 1),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AuthStyles.heading,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ConfidenceCard(score: scoreText),
                  const SizedBox(height: 8),
                  Text(
                    result.model == 'audio+klinis'
                        ? 'Based on cough sound + symptoms'
                        : 'Based on cough sound',
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(fontSize: 12, color: AuthStyles.subtle),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'TB score 0-100: 0 = no TB, 100 = TB indicated.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AuthStyles.subtle),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'For screening only — not a medical diagnosis. '
                    'Please consult a doctor for accurate advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  const Spacer(flex: 2),
                  if (onConsult != null) ...[
                    _AskAiButton(onPressed: onConsult!),
                    const SizedBox(height: 12),
                    _OutlineButton(
                      label: 'New screening',
                      icon: Icons.refresh_rounded,
                      onPressed: onDone,
                    ),
                  ] else
                    GradientButton(label: 'New screening', onPressed: onDone),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Primary gradient button with a chat glyph that routes the user to the
/// Consult tab to ask the AI about their screening result.
class _AskAiButton extends StatelessWidget {
  const _AskAiButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            gradient: AuthStyles.buttonGradient,
            borderRadius: BorderRadius.circular(30),
          ),
          child: const SizedBox(
            height: 54,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text(
                  'Consult AI about this result',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Teal gradient card highlighting the TB score figure.
class _ConfidenceCard extends StatelessWidget {
  const _ConfidenceCard({required this.score});

  final String score;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        gradient: AuthStyles.buttonGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AuthStyles.accent.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.graphic_eq_rounded, color: Colors.white70, size: 18),
              SizedBox(width: 6),
              Text(
                'TB Score',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$score/100',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────── shared ───────────────────────────────────

/// White circular mic glyph with a teal gradient inner disc (idle hero).
class _MicCircle extends StatelessWidget {
  const _MicCircle({required this.size, required this.iconSize});

  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AuthStyles.buttonGradient,
        boxShadow: [
          BoxShadow(
            color: AuthStyles.accent.withValues(alpha: 0.3),
            blurRadius: 36,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Icon(Icons.mic_rounded, color: Colors.white, size: iconSize),
    );
  }
}

class _ScreenTitle extends StatelessWidget {
  const _ScreenTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AuthStyles.heading,
      ),
    );
  }
}

/// Small pill noting the recording cap on the idle screen.
class _HintChip extends StatelessWidget {
  const _HintChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD2E1E5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 16, color: AuthStyles.accent),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 12.5, color: AuthStyles.heading),
          ),
        ],
      ),
    );
  }
}

/// Evenly spaced second markers under a frozen waveform (0s … Ns).
class _TimeAxis extends StatelessWidget {
  const _TimeAxis({required this.durationSeconds});

  final num durationSeconds;

  @override
  Widget build(BuildContext context) {
    // Fixed number of evenly spaced markers so longer uploaded clips don't
    // crowd the axis (e.g. 0s · 4s · 8s · 12s · 16s).
    const int divisions = 4;
    final int total = durationSeconds.round().clamp(1, 3600);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (int i = 0; i <= divisions; i++)
          Text(
            '${(total * i / divisions).round()}s',
            style: const TextStyle(fontSize: 12, color: AuthStyles.subtle),
          ),
      ],
    );
  }
}

/// Outlined secondary button matching the gradient primary's footprint.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onPressed,
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AuthStyles.accent, width: 1.6),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AuthStyles.accent, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: AuthStyles.accent,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
