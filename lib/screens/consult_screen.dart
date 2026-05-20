import 'package:flutter/material.dart';

/// Mock doctor-chat screen. Pre-seeded with a short conversation; tapping
/// the send button appends a new user-side bubble to the bottom of the list.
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

  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();

  final List<_ChatMessage> _messages = <_ChatMessage>[
    _ChatMessage(
      text: 'Halo! Saya Dr. Sari, dokter umum di TBXpert.',
      fromUser: false,
    ),
    _ChatMessage(
      text: 'Ada keluhan apa yang bisa saya bantu hari ini?',
      fromUser: false,
    ),
    _ChatMessage(
      text: 'Halo dok, saya sudah batuk lebih dari 2 minggu.',
      fromUser: true,
    ),
    _ChatMessage(
      text: 'Apakah batuknya berdahak? Ada darah dalam dahak?',
      fromUser: false,
    ),
    _ChatMessage(
      text: 'Berdahak dok, tidak ada darah. Tapi kadang berkeringat di malam hari.',
      fromUser: true,
    ),
    _ChatMessage(
      text:
          'Gejala tersebut perlu dievaluasi. Coba rekam suara batuk Anda di tab Home untuk skrining awal, ya.',
      fromUser: false,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Scroll to the latest message after the first layout.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom(jump: true));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _handleSend() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _messages.add(_ChatMessage(text: text, fromUser: true));
      _input.clear();
    });
    // Wait one frame so the new bubble's height is known before scrolling.
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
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
    return Column(
      children: [
        _buildChatHeader(),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            itemCount: _messages.length,
            itemBuilder: (context, i) => _ChatBubble(
              message: _messages[i],
              userGradient: _primaryGradient,
              doctorTextColor: _doctorTextColor,
              accentColor: _accent,
            ),
          ),
        ),
        _ChatInput(
          controller: _input,
          accentColor: _accent,
          onSend: _handleSend,
        ),
      ],
    );
  }

  Widget _buildChatHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 42, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE6EEF0)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF0E7C8E), Color(0xFF1FA0A5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TBXpert AI',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0E2E36),
                  ),
                ),
                SizedBox(height: 2),
                // Text(
                //   'Online',
                //   style: TextStyle(fontSize: 12, color: Color(0xFF6C7E84)),
                // ),
              ],
            ),
          ),
          // IconButton(
          //   onPressed: () {},
          //   icon: const Icon(Icons.call_rounded, color: _accent),
          // ),
          // IconButton(
          //   onPressed: () {},
          //   icon: const Icon(Icons.videocam_rounded, color: _accent),
          // ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  final String text;
  final bool fromUser;

  const _ChatMessage({required this.text, required this.fromUser});
}

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  final Gradient userGradient;
  final Color doctorTextColor;
  final Color accentColor;

  const _ChatBubble({
    required this.message,
    required this.userGradient,
    required this.doctorTextColor,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool isUser = message.fromUser;
    final double maxWidth = MediaQuery.of(context).size.width * 0.72;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isUser ? null : Colors.white,
          gradient: isUser ? userGradient : null,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          border: isUser ? null : Border.all(color: Colors.black12),
        ),
        child: Text(
          message.text,
          style: TextStyle(
            color: isUser ? Colors.white : doctorTextColor,
            fontSize: 14,
            height: 1.35,
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: const Color(0xFFD7E5E9),
              child: Icon(
                Icons.medical_services_rounded,
                size: 14,
                color: accentColor,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

class _ChatInput extends StatelessWidget {
  final TextEditingController controller;
  final Color accentColor;
  final VoidCallback onSend;

  const _ChatInput({
    required this.controller,
    required this.accentColor,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    // Push the input above the keyboard while leaving the bottom nav
    // to be covered by it (MainShell sets resizeToAvoidBottomInset: false).
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + bottomInset),
      child: Material(
        color: Colors.white,
        elevation: 4,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: TextField(
          controller: controller,
          minLines: 1,
          maxLines: 4,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => onSend(),
          decoration: InputDecoration(
            hintText: 'Tulis pesan...',
            hintStyle: TextStyle(color: Colors.grey.shade500),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(20, 14, 4, 14),
            suffixIcon: IconButton(
              tooltip: 'Kirim',
              icon: Icon(Icons.send_rounded, color: accentColor),
              onPressed: onSend,
            ),
          ),
        ),
      ),
    );
  }
}
