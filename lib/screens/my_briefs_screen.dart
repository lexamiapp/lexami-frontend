import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';

class MyBriefsScreen extends StatelessWidget {
  const MyBriefsScreen({super.key});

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
            _buildHeader(context, me, firestore, myUid),
            Expanded(child: _buildFeed(context, firestore, myUid)),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, UserProfile? me,
      FirestoreService firestore, String myUid) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MY CASE BRIEFS',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Colors.grey.shade500,
                        letterSpacing: 0.8)),
                const SizedBox(height: 2),
                Text('Post your case to receive pitches from advisors',
                    style: TextStyle(
                        fontSize: 11, color: Colors.grey.shade400)),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => _showPostBriefSheet(context, me, firestore, myUid),
            icon: const Icon(LucideIcons.plus, size: 14),
            label: const Text('POST BRIEF'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E293B),
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeed(
      BuildContext context, FirestoreService firestore, String myUid) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: firestore.streamMyBriefs(myUid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final briefs = snap.data ?? [];
        if (briefs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.fileText,
                      size: 48, color: Colors.grey.shade300),
                  const SizedBox(height: 16),
                  const Text('No case briefs yet',
                      style: TextStyle(
                          fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 8),
                  Text(
                    'Post a brief describing your legal situation. Advisors will pitch their services to help you.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 13,
                        height: 1.5),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: briefs.length,
          itemBuilder: (context, i) => _MyBriefCard(
            brief: briefs[i],
            firestore: firestore,
          ),
        );
      },
    );
  }

  void _showPostBriefSheet(BuildContext context, UserProfile? me,
      FirestoreService firestore, String myUid) {
    String? selectedType;
    String? selectedUrgency;
    bool isAnonymous = false;
    final briefController = TextEditingController();
    final cityController = TextEditingController(text: me?.city ?? '');
    bool posting = false;

    const caseTypes = [
      'Divorce', 'Child Custody', 'Property Dispute',
      'Alimony', 'Domestic Violence', 'Maintenance', 'Other',
    ];
    const urgencies = ['ASAP', 'This week', 'Flexible'];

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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Post a Case Brief',
                    style: TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  'Advisors will see this and pitch their services.',
                  style: TextStyle(
                      color: Colors.grey.shade500, fontSize: 13),
                ),
                const SizedBox(height: 20),

                // Case type
                _label('CASE TYPE'),
                DropdownButtonFormField<String>(
                  decoration: _inputDecoration(),
                  hint: const Text('Select case type'),
                  value: selectedType,
                  items: caseTypes
                      .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(t,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600))))
                      .toList(),
                  onChanged: (v) => setSheet(() => selectedType = v),
                ),
                const SizedBox(height: 16),

                // Brief
                _label('DESCRIBE YOUR SITUATION (max 400 chars)'),
                TextField(
                  controller: briefController,
                  maxLines: 4,
                  maxLength: 400,
                  decoration: _inputDecoration(
                      hint: 'Brief description of your legal issue…'),
                ),
                const SizedBox(height: 8),

                // City
                _label('YOUR CITY'),
                TextField(
                  controller: cityController,
                  decoration: _inputDecoration(hint: 'e.g. Mumbai'),
                ),
                const SizedBox(height: 16),

                // Urgency
                _label('URGENCY'),
                Wrap(
                  spacing: 8,
                  children: urgencies.map((u) {
                    final selected = selectedUrgency == u;
                    return ChoiceChip(
                      label: Text(u),
                      selected: selected,
                      selectedColor: const Color(0xFF1E293B),
                      labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color:
                              selected ? Colors.white : Colors.grey.shade700),
                      onSelected: (_) =>
                          setSheet(() => selectedUrgency = u),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Anonymous toggle
                Row(
                  children: [
                    Switch(
                      value: isAnonymous,
                      onChanged: (v) => setSheet(() => isAnonymous = v),
                      activeColor: const Color(0xFF1E293B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Post anonymously',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            'Your name won\'t be shown to advisors.',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: posting
                        ? null
                        : () async {
                            if (selectedType == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Please select a case type.')),
                              );
                              return;
                            }
                            if (selectedUrgency == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Please select urgency.')),
                              );
                              return;
                            }
                            final brief = briefController.text.trim();
                            if (brief.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Please describe your situation.')),
                              );
                              return;
                            }
                            setSheet(() => posting = true);
                            final messenger =
                                ScaffoldMessenger.of(context);
                            final sheetNav = Navigator.of(sheetCtx);
                            try {
                              await firestore.postCaseBrief(
                                uid: myUid,
                                isAnonymous: isAnonymous,
                                displayName: me?.fullName ?? 'Member',
                                caseType: selectedType!,
                                brief: brief,
                                city: cityController.text.trim(),
                                urgency: selectedUrgency!,
                              );
                              sheetNav.pop();
                              messenger.showSnackBar(const SnackBar(
                                  content: Text(
                                      'Brief posted! Advisors can now pitch.')));
                            } catch (e) {
                              setSheet(() => posting = false);
                              messenger.showSnackBar(SnackBar(
                                  content: Text('Failed: $e')));
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(18),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: posting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Text('POST BRIEF',
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Colors.grey.shade500,
                letterSpacing: 0.8)),
      );

  InputDecoration _inputDecoration({String? hint}) => InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade200)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      );
}

// ── My brief card ──────────────────────────────────────────────────────────

class _MyBriefCard extends StatelessWidget {
  final Map<String, dynamic> brief;
  final FirestoreService firestore;

  const _MyBriefCard({required this.brief, required this.firestore});

  @override
  Widget build(BuildContext context) {
    final briefId = brief['id'] as String;
    final caseType = brief['caseType'] as String? ?? 'Other';
    final briefText = brief['brief'] as String? ?? '';
    final urgency = brief['urgency'] as String? ?? '';
    final status = brief['status'] as String? ?? 'open';
    final pitchCount = (brief['pitchCount'] as num?)?.toInt() ?? 0;
    final isOpen = status == 'open';
    final createdAt = brief['createdAt'];
    String dateStr = '';
    if (createdAt != null) {
      try {
        dateStr = DateFormat('d MMM yyyy')
            .format((createdAt as dynamic).toDate() as DateTime);
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isOpen ? Colors.green.shade100 : Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(caseType,
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: Color(0xFF1E293B))),
                    if (dateStr.isNotEmpty)
                      Text('Posted $dateStr',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade400)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isOpen
                      ? Colors.green.shade50
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: isOpen
                          ? Colors.green.shade200
                          : Colors.grey.shade300),
                ),
                child: Text(
                  isOpen ? 'OPEN' : 'CLOSED',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: isOpen
                          ? Colors.green.shade700
                          : Colors.grey.shade600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tag(urgency, Colors.orange.shade600,
                  Colors.orange.shade50),
              _tag('$pitchCount pitch${pitchCount == 1 ? '' : 'es'} received',
                  Colors.blue.shade600, Colors.blue.shade50),
            ],
          ),
          if (briefText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(briefText,
                style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Colors.grey.shade700)),
          ],
          if (isOpen && pitchCount > 0) ...[
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(
              'You have $pitchCount pitch${pitchCount == 1 ? '' : 'es'} waiting in My Connections → Pending.',
              style: TextStyle(
                  fontSize: 12,
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w600),
            ),
          ],
          if (isOpen) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      title: const Text('Close this brief?',
                          style: TextStyle(fontWeight: FontWeight.w900)),
                      content: const Text(
                          'No new pitches will be accepted. Your existing connections remain.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel')),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade700,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10))),
                          child: const Text('Close Brief'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    try {
                      await firestore.closeCaseBrief(briefId);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Brief closed.')));
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error: $e')));
                      }
                    }
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade600,
                  side: BorderSide(color: Colors.red.shade200),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text('CLOSE BRIEF',
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w900)),
              ),
            ),
          ],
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
