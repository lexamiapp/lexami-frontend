import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';

class CaseBriefsScreen extends StatefulWidget {
  const CaseBriefsScreen({super.key});

  @override
  State<CaseBriefsScreen> createState() => _CaseBriefsScreenState();
}

class _CaseBriefsScreenState extends State<CaseBriefsScreen> {
  String _selectedFilter = 'All';
  final List<String> _filters = [
    'All', 'Divorce', 'Child Custody', 'Property Dispute',
    'Alimony', 'Domestic Violence', 'Maintenance', 'Other',
  ];

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final myUid = auth.currentUserId ?? '';

    return StreamBuilder<UserProfile?>(
      stream: firestore.streamUserProfile(myUid),
      builder: (context, profSnap) {
        final me = profSnap.data;
        return Column(
          children: [
            _buildHeader(),
            _buildFilters(),
            Expanded(child: _buildFeed(me, firestore, myUid)),
          ],
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CASE BRIEF BOARD',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: Colors.grey.shade500,
                letterSpacing: 0.8),
          ),
          const SizedBox(height: 2),
          Text(
            'Litigants seeking legal help — pitch on relevant cases',
            style:
                TextStyle(fontSize: 11, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      color: Colors.white,
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: _filters.map((f) {
          final selected = _selectedFilter == f;
          return GestureDetector(
            onTap: () => setState(() => _selectedFilter = f),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF1E293B)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(f,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: selected
                          ? Colors.white
                          : Colors.grey.shade600)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFeed(
      UserProfile? me, FirestoreService firestore, String myUid) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: firestore.streamOpenCaseBriefs(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];
        final filtered = _selectedFilter == 'All'
            ? all
            : all
                .where((b) =>
                    (b['caseType'] as String? ?? '') == _selectedFilter)
                .toList();

        if (filtered.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.fileText,
                      size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  Text(
                    _selectedFilter == 'All'
                        ? 'No case briefs posted yet.\nCheck back soon.'
                        : 'No briefs for "$_selectedFilter".',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade400,
                        fontWeight: FontWeight.bold,
                        height: 1.5),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'SHOWING ${filtered.length} BRIEF${filtered.length == 1 ? '' : 'S'}',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.grey.shade400,
                      letterSpacing: 0.8),
                ),
              );
            }
            return _BriefCard(
              brief: filtered[i - 1],
              me: me,
              myUid: myUid,
              firestore: firestore,
            );
          },
        );
      },
    );
  }
}

class _BriefCard extends StatefulWidget {
  final Map<String, dynamic> brief;
  final UserProfile? me;
  final String myUid;
  final FirestoreService firestore;

  const _BriefCard({
    required this.brief,
    required this.me,
    required this.myUid,
    required this.firestore,
  });

  @override
  State<_BriefCard> createState() => _BriefCardState();
}

class _BriefCardState extends State<_BriefCard> {
  bool _alreadyPitched = false;
  bool _checkingPitch = true;

  @override
  void initState() {
    super.initState();
    _checkPitched();
  }

  Future<void> _checkPitched() async {
    final litigantUid = widget.brief['uid'] as String? ?? '';
    if (litigantUid.isEmpty || widget.myUid.isEmpty) {
      if (mounted) setState(() => _checkingPitch = false);
      return;
    }
    try {
      final result =
          await widget.firestore.hasPitchedLitigant(widget.myUid, litigantUid);
      if (mounted) setState(() {
        _alreadyPitched = result;
        _checkingPitch = false;
      });
    } catch (_) {
      if (mounted) setState(() => _checkingPitch = false);
    }
  }

  void _showPitchSheet() {
    final me = widget.me;
    if (me == null) return;

    final msgController = TextEditingController();
    final rateController = TextEditingController();
    bool sending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(LucideIcons.send,
                        size: 20, color: Colors.blue.shade700),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Pitch Your Services',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900)),
                        Text(
                          widget.brief['caseType'] as String? ?? '',
                          style: TextStyle(
                              color: Colors.blue.shade600,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text('YOUR MESSAGE',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.grey.shade500,
                      letterSpacing: 0.8)),
              const SizedBox(height: 8),
              TextField(
                controller: msgController,
                maxLines: 4,
                maxLength: 300,
                decoration: InputDecoration(
                  hintText:
                      'Introduce yourself, your experience, and how you can help with this case…',
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: Colors.grey.shade200)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: Colors.grey.shade200)),
                ),
              ),
              const SizedBox(height: 8),
              Text('YOUR CONSULTATION RATE (₹/min)',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.grey.shade500,
                      letterSpacing: 0.8)),
              const SizedBox(height: 8),
              TextField(
                controller: rateController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: 'e.g. 500',
                  prefixText: '₹  ',
                  suffixText: '/ min',
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: Colors.grey.shade200)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: Colors.grey.shade200)),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: sending
                      ? null
                      : () async {
                          final msg = msgController.text.trim();
                          if (msg.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Please write a message.')),
                            );
                            return;
                          }
                          setSheet(() => sending = true);
                          final litigantUid =
                              widget.brief['uid'] as String? ?? '';
                          final rateText = rateController.text.trim();
                          final rate = rateText.isNotEmpty
                              ? double.tryParse(rateText)
                              : null;
                          final messenger =
                              ScaffoldMessenger.of(context);
                          final sheetNav = Navigator.of(sheetCtx);
                          try {
                            await widget.firestore.sendPitch(
                              advisorUid: widget.myUid,
                              advisorName: me.fullName,
                              advisorRole: me.userRole,
                              litigantUid: litigantUid,
                              message: msg,
                              advisorRate: rate,
                              caseBriefId: widget.brief['id'] as String?,
                            );
                            sheetNav.pop();
                            setState(() => _alreadyPitched = true);
                            messenger.showSnackBar(const SnackBar(
                                content: Text(
                                    'Pitch sent! The litigant will review it.')));
                          } catch (e) {
                            setSheet(() => sending = false);
                            messenger.showSnackBar(SnackBar(
                                content: Text('Failed: $e')));
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey.shade900,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(18),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: sending
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('SEND PITCH',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brief = widget.brief;
    final caseType = brief['caseType'] as String? ?? 'Other';
    final briefText = brief['brief'] as String? ?? '';
    final city = brief['city'] as String? ?? '';
    final urgency = brief['urgency'] as String? ?? '';
    final displayName = brief['displayName'] as String? ?? 'Anonymous';
    final pitchCount = (brief['pitchCount'] as num?)?.toInt() ?? 0;
    final createdAt = brief['createdAt'];
    String dateStr = '';
    if (createdAt != null) {
      try {
        dateStr = DateFormat('d MMM').format((createdAt as dynamic).toDate() as DateTime);
      } catch (_) {}
    }

    final urgencyColor = urgency == 'ASAP'
        ? Colors.red.shade600
        : urgency == 'This week'
            ? Colors.orange.shade600
            : Colors.green.shade600;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50,
                    shape: BoxShape.circle),
                child: Icon(LucideIcons.user,
                    color: Colors.blueGrey.shade400, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(displayName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: Color(0xFF1E293B))),
                    if (city.isNotEmpty)
                      Row(
                        children: [
                          Icon(LucideIcons.mapPin,
                              size: 11, color: Colors.grey.shade400),
                          const SizedBox(width: 3),
                          Text(city,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500)),
                        ],
                      ),
                  ],
                ),
              ),
              if (dateStr.isNotEmpty)
                Text(dateStr,
                    style: TextStyle(
                        fontSize: 11, color: Colors.grey.shade400)),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tag(caseType, Colors.blue.shade600, Colors.blue.shade50),
              _tag(urgency, urgencyColor,
                  urgencyColor.withValues(alpha: 0.1)),
              if (pitchCount > 0)
                _tag('$pitchCount pitch${pitchCount == 1 ? '' : 'es'}',
                    Colors.grey.shade600, Colors.grey.shade100),
            ],
          ),
          if (briefText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(briefText,
                style: const TextStyle(
                    fontSize: 13, height: 1.5, color: Color(0xFF334155))),
          ],
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _checkingPitch
                ? const Center(
                    child: SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : ElevatedButton.icon(
                    onPressed: _alreadyPitched ? null : _showPitchSheet,
                    icon: Icon(
                        _alreadyPitched
                            ? LucideIcons.checkCircle
                            : LucideIcons.send,
                        size: 14),
                    label: Text(
                        _alreadyPitched ? 'Pitch Sent' : 'PITCH FOR THIS CASE',
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _alreadyPitched
                          ? Colors.grey.shade200
                          : const Color(0xFF1E293B),
                      foregroundColor: _alreadyPitched
                          ? Colors.grey
                          : Colors.white,
                      disabledBackgroundColor: Colors.grey.shade200,
                      disabledForegroundColor: Colors.grey,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tag(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: bgColor, borderRadius: BorderRadius.circular(20)),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: textColor)),
    );
  }
}
