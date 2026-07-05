import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/legal_case.dart';

/// Reusable case selector chip. Shows a "Link to case" button when no case is
/// selected, or the case title chip with an × to deselect.
///
/// Usage:
/// ```dart
/// CaseSelectorWidget(
///   selectedCase: _selectedCase,
///   onCaseSelected: (c) => setState(() => _selectedCase = c),
/// )
/// ```
class CaseSelectorWidget extends StatelessWidget {
  final LegalCase? selectedCase;
  final ValueChanged<LegalCase?> onCaseSelected;
  final bool compact;

  const CaseSelectorWidget({
    super.key,
    required this.selectedCase,
    required this.onCaseSelected,
    this.compact = false,
  });

  /// Shows the case picker sheet imperatively and returns the selected case,
  /// or null if the user dismisses without selecting.
  /// Use this in initState via addPostFrameCallback to prompt case selection on screen open.
  static Future<LegalCase?> showPicker(BuildContext context) async {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final userId = auth.currentUserId;
    if (userId == null) return null;

    LegalCase? picked;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _CasePickerSheet(
        userId: userId,
        firestoreService: firestore,
        onSelected: (c) {
          picked = c;
          Navigator.pop(ctx);
        },
        onClear: () => Navigator.pop(ctx),
      ),
    );
    return picked;
  }

  void _openPicker(BuildContext context) {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final userId = auth.currentUserId;
    if (userId == null) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _CasePickerSheet(
        userId: userId,
        firestoreService: firestore,
        onSelected: (c) {
          Navigator.pop(ctx);
          onCaseSelected(c);
        },
        onClear: () {
          Navigator.pop(ctx);
          onCaseSelected(null);
        },
        currentCaseId: selectedCase?.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (selectedCase == null) {
      return GestureDetector(
        onTap: () => _openPicker(context),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 14,
            vertical: compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.blue.shade100, style: BorderStyle.solid),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.briefcase, size: compact ? 12 : 14, color: Colors.blue.shade600),
              const SizedBox(width: 6),
              Text(
                'Link to case',
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _openPicker(context),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: Colors.indigo.shade50,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.indigo.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.briefcase, size: compact ? 12 : 14, color: Colors.indigo.shade700),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                selectedCase!.title,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo.shade700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => onCaseSelected(null),
              child: Icon(LucideIcons.x, size: compact ? 12 : 14, color: Colors.indigo.shade400),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width banner shown at the top of case-scoped screens.
/// Orange when no case selected (draws attention), indigo when one is active.
class CaseBannerBar extends StatelessWidget {
  final LegalCase? selectedCase;
  final VoidCallback onTap;

  const CaseBannerBar({super.key, required this.selectedCase, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasCase = selectedCase != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: hasCase ? Colors.indigo.shade50 : Colors.orange.shade50,
          border: Border(
            bottom: BorderSide(
              color: hasCase ? Colors.indigo.shade100 : Colors.orange.shade200,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.briefcase,
              size: 15,
              color: hasCase ? Colors.indigo.shade700 : Colors.orange.shade700,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hasCase ? selectedCase!.title : 'Tap to select a case',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: hasCase ? Colors.indigo.shade700 : Colors.orange.shade700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Icon(
              LucideIcons.chevronsUpDown,
              size: 14,
              color: hasCase ? Colors.indigo.shade400 : Colors.orange.shade400,
            ),
          ],
        ),
      ),
    );
  }
}

class _CasePickerSheet extends StatefulWidget {
  final String userId;
  final FirestoreService firestoreService;
  final ValueChanged<LegalCase> onSelected;
  final VoidCallback onClear;
  final String? currentCaseId;

  const _CasePickerSheet({
    required this.userId,
    required this.firestoreService,
    required this.onSelected,
    required this.onClear,
    this.currentCaseId,
  });

  @override
  State<_CasePickerSheet> createState() => _CasePickerSheetState();
}

class _CasePickerSheetState extends State<_CasePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Which case is this for?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if (widget.currentCaseId != null)
                TextButton(
                  onPressed: widget.onClear,
                  child: const Text('Remove link', style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              hintText: 'Search cases...',
              prefixIcon: const Icon(LucideIcons.search, size: 16),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
              fillColor: Colors.grey.shade50,
            ),
            onChanged: (v) => setState(() => _query = v.toLowerCase()),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<LegalCase>>(
            stream: widget.firestoreService.streamUserCases(widget.userId),
            builder: (context, snapshot) {
              final cases = (snapshot.data ?? [])
                  .where((c) =>
                      c.status == 'Active' &&
                      (c.title.toLowerCase().contains(_query) ||
                          c.type.toLowerCase().contains(_query)))
                  .toList();

              if (cases.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: Text('No active cases found.', style: TextStyle(color: Colors.grey))),
                );
              }

              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: cases.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final c = cases[i];
                    final isSelected = c.id == widget.currentCaseId;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      leading: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.indigo.shade100 : Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(LucideIcons.briefcase, size: 16,
                            color: isSelected ? Colors.indigo.shade700 : Colors.blue.shade700),
                      ),
                      title: Text(c.title,
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: isSelected ? Colors.indigo.shade700 : Colors.black87)),
                      subtitle: Text(c.type,
                          style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      trailing: isSelected
                          ? Icon(LucideIcons.checkCircle2, size: 16, color: Colors.indigo.shade700)
                          : null,
                      onTap: () => widget.onSelected(c),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
