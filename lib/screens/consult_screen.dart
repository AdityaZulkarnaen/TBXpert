import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/chat_message.dart';
import '../services/consult_request.dart';
import '../services/consult_store.dart';
import '../services/gemini_service.dart';

/// Doctor-style chat backed by the Gemini API. History is persisted per-user
/// in Firestore and auto-cleared after 7 days (see [ConsultStore]); the user
/// can also clear it manually from the header.
class ConsultScreen extends StatefulWidget {
  const ConsultScreen({super.key});

  @override
  State<ConsultScreen> createState() => _ConsultScreenState();
}

class _ConsultScreenState extends State<ConsultScreen> {
  // Palette aligned with the rest of the app.
  static const LinearGradient _primaryGradient = LinearGradient(
    colors: [Color(0xFF09637E), Color(0xFF088395)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
  static const Color _accent = Color(0xFF09637E);
  static const Color _doctorTextColor = Color(0xFF1A434E);
  static const double _uiScale = 1.15;

  /// UI-only opening line; not persisted and not sent to the model.
  static final ChatMessage _greeting = ChatMessage(
    id: '_greeting',
    text: 'Hi! I am TBXpert AI. Ask me anything about screening results, '
        'TB symptoms, or prevention. This app provides an initial screening only, '
        'not a medical diagnosis.',
    fromUser: false,
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  /// Tappable starter prompts shown above the input.
  static const List<String> _suggestions = <String>[
    'What are the symptoms of TB?',
    'What does my screening result mean?',
    'How can I consult a real doctor?',
    'How can I prevent TB?',
    'Is TB contagious?',
  ];

  final ConsultStore _store = ConsultStore.instance;
  final GeminiService _gemini = GeminiService();

  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  StreamSubscription<List<ChatMessage>>? _sub;
  StreamSubscription<String>? _requestSub;
  List<ChatMessage> _messages = const <ChatMessage>[];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _sub = _store.watch().listen((msgs) {
      if (!mounted) return;
      setState(() => _messages = msgs);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    });
    _requestSub = ConsultRequest.instance.stream.listen((text) {
      if (!mounted) return;
      _send(text);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _requestSub?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Sends whatever is in the text field (used by the send button).
  void _handleSend() {
    final text = _input.text;
    _input.clear();
    _send(text);
  }

  Future<void> _send(String raw) async {
    final text = raw.trim();
    if (text.isEmpty || _sending) return;

    // Snapshot the conversation before the new turn so the model gets clean
    // history regardless of stream timing.
    final prior = List<ChatMessage>.of(_messages);
    setState(() => _sending = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    try {
      await _store.add(text: text, fromUser: true);
      final history = [
        ...prior,
        ChatMessage.local(text: text, fromUser: true),
      ];
      final reply = await _gemini.generateReply(history);
      await _store.add(text: reply, fromUser: false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                e is GeminiException ? e.message : 'Failed to send message.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete chat?'),
        content: const Text(
          'All conversations with TBXpert AI will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _store.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete chat.')),
        );
      }
    }
  }

  void _scrollToBottom({bool jump = false}) {
    if (!_scroll.hasClients) return;
    final target = _scroll.position.maxScrollExtent;
    if (jump) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Greeting is always shown first, followed by the persisted history and an
    // optional "typing" placeholder while awaiting the model.
    final visible = <ChatMessage>[_greeting, ..._messages];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Column(
        children: [
          _buildChatHeader(),
          if (!_gemini.isConfigured) _buildApiKeyBanner(),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(_s(16), _s(12), _s(16), _s(16)),
              itemCount: visible.length + (_sending ? 1 : 0),
              itemBuilder: (context, i) {
                if (i >= visible.length) {
                  return _TypingBubble(accentColor: _accent, scale: _uiScale);
                }
                return _ChatBubble(
                  message: visible[i],
                  userGradient: _primaryGradient,
                  doctorTextColor: _doctorTextColor,
                  scale: _uiScale,
                );
              },
            ),
          ),
          _SuggestionBar(
            suggestions: _suggestions,
            onTap: _send,
            enabled: !_sending,
            accentColor: _accent,
            scale: _uiScale,
          ),
          _ChatInput(
            controller: _input,
            accentColor: _accent,
            onSend: _handleSend,
            enabled: !_sending,
            scale: _uiScale,
          ),
        ],
      ),
    );
  }

  Widget _buildChatHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(_s(16), _s(42), _s(8), _s(12)),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE6EEF0)),
        ),
      ),
      child: Row(
        children: [
          _AiAvatar(size: _s(44), iconSize: _s(24)),
          SizedBox(width: _s(12)),
          Expanded(
            child: Text(
              'TBXpert AI',
              style: TextStyle(
                fontSize: _s(16),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0E2E36),
              ),
            ),
          ),
          IconButton(
            onPressed: _messages.isEmpty ? null : _confirmClear,
            tooltip: 'Delete chat',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: _messages.isEmpty ? Colors.grey.shade400 : _accent,
              size: _s(24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApiKeyBanner() {
    return Container(
      width: double.infinity,
      color: const Color(0xFFFDF3E2),
      padding: EdgeInsets.symmetric(horizontal: _s(16), vertical: _s(10)),
      child: Row(
        children: [
          Icon(Icons.key_off_rounded,
              size: _s(18), color: const Color(0xFFB5651D)),
          SizedBox(width: _s(8)),
          Expanded(
            child: Text(
              'Gemini API key is not set. Add GEMINI_API_KEY to the .env file.',
              style:
                  TextStyle(fontSize: _s(12), color: const Color(0xFF8A5A20)),
            ),
          ),
        ],
      ),
    );
  }

  double _s(double value) => value * _uiScale;
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final Gradient userGradient;
  final Color doctorTextColor;
  final double scale;

  const _ChatBubble({
    required this.message,
    required this.userGradient,
    required this.doctorTextColor,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.fromUser;
    final double maxWidth = MediaQuery.of(context).size.width * 0.72;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: _s(14), vertical: _s(10)),
        decoration: BoxDecoration(
          color: isUser ? null : Colors.white,
          gradient: isUser ? userGradient : null,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(_s(16)),
            topRight: Radius.circular(_s(16)),
            bottomLeft: Radius.circular(_s(isUser ? 16 : 4)),
            bottomRight: Radius.circular(_s(isUser ? 4 : 16)),
          ),
          border: isUser ? null : Border.all(color: Colors.black12),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isUser ? Colors.white : doctorTextColor,
            fontSize: _s(14),
            height: 1.35,
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.symmetric(vertical: _s(4)),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            _AiAvatar(size: _s(28), iconSize: _s(16)),
            SizedBox(width: _s(8)),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }

  double _s(double value) => value * scale;
}

/// Animated three-dot bubble shown while awaiting the model's reply.
class _TypingBubble extends StatefulWidget {
  const _TypingBubble({required this.accentColor, required this.scale});

  final Color accentColor;
  final double scale;

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double _s(double value) => value * widget.scale;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: _s(4)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _AiAvatar(size: _s(28), iconSize: _s(16)),
          SizedBox(width: _s(8)),
          Container(
            padding: EdgeInsets.symmetric(horizontal: _s(16), vertical: _s(14)),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(_s(16)),
                topRight: Radius.circular(_s(16)),
                bottomLeft: Radius.circular(_s(4)),
                bottomRight: Radius.circular(_s(16)),
              ),
              border: Border.all(color: Colors.black12),
            ),
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    final t = (_ctrl.value - i * 0.2) % 1.0;
                    final opacity =
                        (0.3 + 0.7 * (1 - (t - 0.5).abs() * 2)).clamp(0.3, 1.0);
                    return Padding(
                      padding: EdgeInsets.symmetric(horizontal: _s(2)),
                      child: Opacity(
                        opacity: opacity,
                        child: Container(
                          width: _s(7),
                          height: _s(7),
                          decoration: BoxDecoration(
                            color: widget.accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatInput extends StatelessWidget {
  final TextEditingController controller;
  final Color accentColor;
  final VoidCallback onSend;
  final bool enabled;
  final double scale;

  const _ChatInput({
    required this.controller,
    required this.accentColor,
    required this.onSend,
    required this.enabled,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    // MainShell resizes the body for the keyboard and hides the nav bar while
    // typing, so the input only needs to clear the bottom safe-area inset.
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(_s(16), _s(8), _s(16), _s(12)),
        child: Material(
          color: Colors.white,
          elevation: 4,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(_s(28)),
          clipBehavior: Clip.antiAlias,
          child: TextField(
            controller: controller,
            enabled: enabled,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            decoration: InputDecoration(
              hintText:
                  enabled ? 'Input a message...' : 'TBXpert AI is typing...',
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: _s(14),
              ),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.fromLTRB(_s(20), _s(14), _s(4), _s(14)),
              suffixIcon: IconButton(
                tooltip: 'Kirim',
                icon: Icon(
                  Icons.send_rounded,
                  color: enabled ? accentColor : Colors.grey.shade400,
                  size: _s(22),
                ),
                onPressed: enabled ? onSend : null,
              ),
            ),
            style: TextStyle(fontSize: _s(14)),
          ),
        ),
      ),
    );
  }

  double _s(double value) => value * scale;
}

/// Horizontally scrolling row of tappable starter prompts above the input.
/// Tapping a chip sends it immediately.
class _SuggestionBar extends StatelessWidget {
  const _SuggestionBar({
    required this.suggestions,
    required this.onTap,
    required this.enabled,
    required this.accentColor,
    required this.scale,
  });

  final List<String> suggestions;
  final ValueChanged<String> onTap;
  final bool enabled;
  final Color accentColor;
  final double scale;

  double _s(double value) => value * scale;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _s(40),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: _s(16)),
        itemCount: suggestions.length,
        separatorBuilder: (_, __) => SizedBox(width: _s(8)),
        itemBuilder: (context, i) {
          final text = suggestions[i];
          return Center(
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(_s(20)),
              child: InkWell(
                borderRadius: BorderRadius.circular(_s(20)),
                onTap: enabled ? () => onTap(text) : null,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: _s(14),
                    vertical: _s(8),
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_s(20)),
                    border: Border.all(
                      color: accentColor.withValues(alpha: enabled ? 0.5 : 0.2),
                    ),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: _s(13),
                      fontWeight: FontWeight.w500,
                      color: enabled ? accentColor : Colors.grey,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Circular teal-gradient AI avatar with the sparkle glyph. Shared by the
/// chat header and the assistant bubbles so they look identical.
class _AiAvatar extends StatelessWidget {
  const _AiAvatar({required this.size, required this.iconSize});

  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [Color(0xFF0E7C8E), Color(0xFF1FA0A5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: iconSize,
      ),
    );
  }
}
