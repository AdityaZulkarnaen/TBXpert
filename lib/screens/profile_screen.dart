import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/medicine_reminder.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/reminder_service.dart';
import '../services/user_profile_service.dart';
import 'add_pic_screen.dart';
import 'auth/welcome_screen.dart';

const Color _primary = Color(0xFF09637E);
const Color _background = Color(0xFFEBF4F6);
const Color _surface = Colors.white;
const Color _textDark = Color(0xFF0E2E36);
const Color _textMuted = Color(0xFF6C7E84);

/// Profile tab. Shows the user's treatment snapshot (dynamic), their linked
/// Person In Contact, and an account menu. Only Logout is wired; the other
/// menu rows are intentionally dummy placeholders.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final UserProfileService _profileService = UserProfileService.instance;
  final ReminderService _reminderService = ReminderService.instance;

  StreamSubscription<UserProfile?>? _profileSub;
  StreamSubscription<List<MedicineReminder>>? _reminderSub;

  UserProfile? _profile;
  List<MedicineReminder> _reminders = const <MedicineReminder>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    final User? user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _loading = false);
      return;
    }
    _profileSub = _profileService.watchProfile(user.uid).listen((profile) {
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loading = false;
      });
    }, onError: (_) {
      if (mounted) setState(() => _loading = false);
    });
    _reminderSub = _reminderService.watchReminders(user.uid).listen((items) {
      if (!mounted) return;
      setState(() => _reminders = items);
    });
  }

  @override
  void dispose() {
    _profileSub?.cancel();
    _reminderSub?.cancel();
    super.dispose();
  }

  // ──────────────────────────── dynamic metrics ────────────────────────────

  /// Days elapsed since treatment started (account creation or first reminder).
  int get _treatmentDays {
    final DateTime now = DateTime.now();
    final DateTime start = _profile?.createdAt ??
        (_reminders.isNotEmpty ? _reminders.first.date : now);
    final DateTime startDay = DateTime(start.year, start.month, start.day);
    final DateTime today = DateTime(now.year, now.month, now.day);
    final int days = today.difference(startDay).inDays + 1;
    return days < 1 ? 1 : days;
  }

  /// Total medicine doses the user has marked as taken.
  int get _medicineTaken => _reminders.where((r) => r.isDone).length;

  /// 1-based month of treatment since the account was created.
  String get _monthLabel {
    final DateTime now = DateTime.now();
    final DateTime start = _profile?.createdAt ??
        (_reminders.isNotEmpty ? _reminders.first.date : now);
    int months = (now.year - start.year) * 12 + (now.month - start.month);
    if (now.day < start.day) months -= 1;
    final int monthNumber = months < 0 ? 1 : months + 1;
    return '${_ordinal(monthNumber)} month';
  }

  String get _displayName {
    final String fromProfile = (_profile?.name ?? '').trim();
    if (fromProfile.isNotEmpty) return fromProfile;
    final String fromAuth =
        (FirebaseAuth.instance.currentUser?.displayName ?? '').trim();
    return fromAuth.isEmpty ? 'User' : fromAuth;
  }

  String _ordinal(int n) {
    if (n >= 11 && n <= 13) return '${n}th';
    switch (n % 10) {
      case 1:
        return '${n}st';
      case 2:
        return '${n}nd';
      case 3:
        return '${n}rd';
      default:
        return '${n}th';
    }
  }

  // ───────────────────────────────── actions ───────────────────────────────

  Future<void> _openAddPic() async {
    final profile = _profile;
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddPicScreen(
          initialProfile: profile == null
              ? null
              : (
                  name: profile.picName,
                  email: profile.picEmail,
                  relation: profile.picRelation,
                  startTime: profile.picStartTime,
                  endTime: profile.picEndTime,
                ),
        ),
      ),
    );
    if (saved == true && mounted) {
      _toast('Person In Contact saved.');
    }
  }

  /// Opens the mail composer (Gmail / default mail app) addressed to the PIC.
  Future<void> _startTalking() async {
    final String? email = _profile?.picEmail?.trim();
    if (email == null || email.isEmpty) {
      await _openAddPic();
      return;
    }
    final String name = _displayName;
    final Uri mailto = Uri(
      scheme: 'mailto',
      path: email,
      query: _encodeQuery(<String, String>{
        'subject': 'TBXpert — checking in',
        'body': 'Hi ${_profile?.picName ?? 'there'},\n\n'
            'This is $name reaching out through TBXpert about my treatment.\n',
      }),
    );
    final bool ok =
        await launchUrl(mailto, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      _toast('No email app found to open.');
    }
  }

  String _encodeQuery(Map<String, String> params) => params.entries
      .map((e) =>
          '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
      .join('&');

  Future<void> _deletePic() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete contact?'),
        content: const Text(
          'Your linked Person In Contact will be removed.',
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
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await _profileService.clearPic(uid);
    } catch (_) {
      if (mounted) _toast('Could not remove the contact.');
    }
  }

  Future<void> _handleLogout() async {
    try {
      await AuthService.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    } on AuthException catch (e) {
      if (mounted) _toast(e.message);
    } catch (_) {
      if (mounted) _toast('Logout failed. Please try again.');
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ───────────────────────────────── build ─────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Center(
                      child: Text(
                        'Profile',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: _textDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildHeader(),
                    const SizedBox(height: 28),
                    _sectionTitle('Health Monitoring'),
                    const SizedBox(height: 14),
                    _buildMonitoringCards(),
                    const SizedBox(height: 26),
                    _buildPicHeader(),
                    const SizedBox(height: 12),
                    _buildPicSection(),
                    const SizedBox(height: 22),
                    _buildMenu(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    final String initial =
        _displayName.isNotEmpty ? _displayName[0].toUpperCase() : 'U';
    return Center(
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF0E7C8E), Color(0xFF1FA0A5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initial,
              style: const TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _displayName,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _monthLabel,
            style: const TextStyle(fontSize: 13, color: _textMuted),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: _textDark,
      ),
    );
  }

  Widget _buildMonitoringCards() {
    return Row(
      children: [
        Expanded(
          child: _MetricCard(
            icon: Icons.healing_rounded,
            label: 'Treatment',
            value: '$_treatmentDays days',
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _MetricCard(
            icon: Icons.medication_rounded,
            label: 'Medicine Take',
            value: '$_medicineTaken',
          ),
        ),
      ],
    );
  }

  Widget _buildPicHeader() {
    final bool hasPic = _profile?.hasPic ?? false;
    final String actionLabel = hasPic ? 'Edit data PIC' : 'Add new PIC';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _sectionTitle('Person In Contact'),
        GestureDetector(
          onTap: _openAddPic,
          behavior: HitTestBehavior.opaque,
          child: Text(
            actionLabel,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: _primary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPicSection() {
    final UserProfile? profile = _profile;
    if (profile == null || !profile.hasPic) {
      return _EmptyPicCard(onTap: _openAddPic);
    }
    return _PicCard(
      name: (profile.picName ?? '').trim().isEmpty
          ? 'Your contact'
          : profile.picName!.trim(),
      relation: (profile.picRelation ?? '').trim().isEmpty
          ? 'Caregiver'
          : profile.picRelation!.trim(),
      timeRange: _picTimeRange(profile),
      onStartTalking: _startTalking,
      onDelete: _deletePic,
    );
  }

  String _picTimeRange(UserProfile profile) {
    final String start = (profile.picStartTime ?? '').trim();
    final String end = (profile.picEndTime ?? '').trim();
    if (start.isEmpty && end.isEmpty) return 'Anytime';
    return '${start.isEmpty ? '--:--' : start} - ${end.isEmpty ? '--:--' : end}';
  }

  Widget _buildMenu() {
    return Column(
      children: [
        _MenuRow(
          label: 'Health Status',
          onTap: () => _toast('Health Status coming soon.'),
        ),
        const _MenuDivider(),
        _MenuRow(
          label: 'Treatment History',
          onTap: () => _toast('Treatment History coming soon.'),
        ),
        const _MenuDivider(),
        _MenuRow(
          label: 'Help & FAQ',
          onTap: () => _toast('Help & FAQ coming soon.'),
        ),
        const _MenuDivider(),
        _MenuRow(
          label: 'Logout',
          showChevron: false,
          labelColor: const Color(0xFFC2403B),
          onTap: _handleLogout,
        ),
      ],
    );
  }
}

// ──────────────────────────────── widgets ──────────────────────────────────

/// A Health Monitoring metric card (Treatment / Medicine Take).
class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: _primary, size: 22),
          ),
          const SizedBox(height: 18),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 13, color: _textMuted),
          ),
        ],
      ),
    );
  }
}

/// PIC card with avatar, details and the Start Talking / Delete actions.
class _PicCard extends StatelessWidget {
  const _PicCard({
    required this.name,
    required this.relation,
    required this.timeRange,
    required this.onStartTalking,
    required this.onDelete,
  });

  final String name;
  final String relation;
  final String timeRange;
  final VoidCallback onStartTalking;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final String initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: _primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      relation,
                      style: const TextStyle(fontSize: 13, color: _textMuted),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.schedule_rounded,
                            size: 14, color: _textMuted),
                        const SizedBox(width: 4),
                        Text(
                          timeRange,
                          style:
                              const TextStyle(fontSize: 12, color: _textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onStartTalking,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF09637E), Color(0xFF1597A8)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.email_rounded,
                            color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text(
                          'Start Talking',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: onDelete,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                  child: Text(
                    'Delete PIC',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown when no PIC is linked yet — tapping opens the add-PIC sub-page.
class _EmptyPicCard extends StatelessWidget {
  const _EmptyPicCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _primary.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_add_alt_1_rounded,
                  color: _primary, size: 24),
            ),
            const SizedBox(height: 12),
            const Text(
              'No contact linked yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tap to add a family member or someone you trust.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: _textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tappable account menu row.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.onTap,
    this.showChevron = true,
    this.labelColor = _textDark,
  });

  final String label;
  final VoidCallback onTap;
  final bool showChevron;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: labelColor,
              ),
            ),
            if (showChevron)
              const Icon(Icons.chevron_right_rounded, color: _textMuted),
          ],
        ),
      ),
    );
  }
}

class _MenuDivider extends StatelessWidget {
  const _MenuDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, color: Colors.black.withValues(alpha: 0.06));
  }
}
