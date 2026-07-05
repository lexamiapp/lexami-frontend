import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:intl/intl.dart';
import '../widgets/app_drawer.dart';
import '../widgets/premium_upgrade_sheet.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/legal_case.dart';
import 'case_detail_screen.dart';

class MyCasesScreen extends StatefulWidget {
  const MyCasesScreen({super.key});

  @override
  State<MyCasesScreen> createState() => _MyCasesScreenState();
}

class _MyCasesScreenState extends State<MyCasesScreen> with SingleTickerProviderStateMixin {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _cnrController = TextEditingController();
  String _selectedType = 'Divorce';
  String _selectedStatus = 'Pending';
  String _filterStatus = 'All';
  bool _isSavingCase = false;

  late TabController _tabController;

  final List<String> _caseTypes = [
    'Divorce', 'Child Custody', 'Alimony', 'Property Dispute',
    'Maintenance', 'Domestic Violence', 'Others',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _cnrController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _showAddCaseDialog() {
    _titleController.clear();
    _descController.clear();
    _cnrController.clear();
    _selectedType = 'Divorce';
    _selectedStatus = 'Pending';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('New Legal Case', style: TextStyle(fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CASE DETAILS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
                const SizedBox(height: 16),
                TextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g., Property Dispute - XYZ Colony',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedType,
                  decoration: InputDecoration(
                    labelText: 'Type of Lawsuit',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: _caseTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    if (val != null) setDialogState(() => _selectedType = val);
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _selectedStatus,
                  decoration: InputDecoration(
                    labelText: 'Initial Status',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Pending', child: Text('Pending — filed, awaiting hearing')),
                    DropdownMenuItem(value: 'Active', child: Text('Active — currently in court')),
                  ],
                  onChanged: (val) {
                    if (val != null) setDialogState(() => _selectedStatus = val);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _descController,
                  decoration: InputDecoration(
                    labelText: 'Brief Description',
                    hintText: 'Summarize the legal context...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),
                const Text('E-COURT LINK (OPTIONAL)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
                const SizedBox(height: 8),
                TextField(
                  controller: _cnrController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'CNR Number',
                    hintText: 'e.g., DLDC010090842023',
                    helperText: 'Optional — enables auto-sync with eCourts India',
                    prefixIcon: const Icon(LucideIcons.hash, size: 18),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: _isSavingCase ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: _isSavingCase ? null : () async {
                if (_titleController.text.isEmpty || _descController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please fill in all required fields.')),
                  );
                  return;
                }
                setDialogState(() => _isSavingCase = true);
                try {
                  final auth = Provider.of<AuthService>(context, listen: false);
                  final firestore = Provider.of<FirestoreService>(context, listen: false);
                  if (auth.currentUserId != null) {
                    final initialEntry = CaseTimelineEntry(
                      id: DateTime.now().millisecondsSinceEpoch.toString(),
                      date: DateTime.now(),
                      description: _descController.text,
                      documents: [],
                    );
                    await firestore.addCase(LegalCase(
                      id: '',
                      userId: auth.currentUserId!,
                      title: _titleController.text,
                      type: _selectedType,
                      status: _selectedStatus,
                      createdAt: DateTime.now(),
                      timeline: [initialEntry],
                      cnrNumber: _cnrController.text.trim().isEmpty ? null : _cnrController.text.trim().toUpperCase(),
                    ));
                    if (mounted) {
                      Navigator.pop(dialogContext);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Case added successfully!')),
                      );
                    }
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to add case: $e')),
                  );
                } finally {
                  setDialogState(() => _isSavingCase = false);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isSavingCase
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Add Case', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final firestore = Provider.of<FirestoreService>(context);

    return Scaffold(
      drawer: const AppDrawer(),
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(LucideIcons.menu),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
        title: const Text('My Cases', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          tabs: const [
            Tab(text: 'ACTIVE'),
            Tab(text: 'PENDING'),
            Tab(text: 'CLOSED'),
          ],
        ),
      ),
      body: auth.currentUserId == null
          ? const Center(child: Text('Please login to view cases'))
          : StreamBuilder<List<LegalCase>>(
              stream: firestore.streamUserCases(auth.currentUserId!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final allCases = snapshot.data ?? [];
                final active = allCases.where((c) => c.status == 'Active').toList();
                final pending = allCases.where((c) => c.status == 'Pending').toList();
                final closed = allCases.where((c) => c.status == 'Disposed' || c.status == 'Closed').toList();

                return Column(
                  children: [
                    _buildSummaryStrip(allCases),
                    if (allCases.length >= 3)
                      _buildPremiumNudge(context),
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildCaseList(active, 'No active cases. Add your first case below.'),
                          _buildCaseList(pending, 'No pending cases.'),
                          _buildCaseList(closed, 'No closed cases.'),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddCaseDialog,
        backgroundColor: Colors.blue.shade600,
        icon: const Icon(LucideIcons.plus, color: Colors.white),
        label: const Text('Add Case', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  Widget _buildSummaryStrip(List<LegalCase> cases) {
    final active = cases.where((c) => c.status == 'Active').length;
    final pending = cases.where((c) => c.status == 'Pending').length;
    final closed = cases.where((c) => c.status == 'Disposed' || c.status == 'Closed').length;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
      child: Row(
        children: [
          _statChip('$active', 'Active', Colors.blue),
          const SizedBox(width: 8),
          _statChip('$pending', 'Pending', Colors.amber.shade700),
          const SizedBox(width: 8),
          _statChip('$closed', 'Closed', Colors.green),
          const Spacer(),
          Text('${cases.length} total', style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _statChip(String count, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Text(count, style: TextStyle(fontWeight: FontWeight.w900, color: color, fontSize: 13)),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildPremiumNudge(BuildContext context) {
    return GestureDetector(
      onTap: () => PremiumUpgradeSheet.show(context, trigger: PremiumTrigger.myCases),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.star, size: 14, color: Colors.amber.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Free plan: up to 5 cases. Upgrade for unlimited + AI timeline.',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.amber.shade800),
              ),
            ),
            Icon(LucideIcons.chevronRight, size: 14, color: Colors.amber.shade700),
          ],
        ),
      ),
    );
  }

  Widget _buildCaseList(List<LegalCase> cases, String emptyMsg) {
    if (cases.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72, height: 72,
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20)),
                child: Icon(LucideIcons.fileText, size: 36, color: Colors.grey.shade300),
              ),
              const SizedBox(height: 16),
              Text(emptyMsg, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade400, height: 1.5)),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      itemCount: cases.length,
      itemBuilder: (context, i) => _buildCaseCard(cases[i]),
    );
  }

  Widget _buildCaseCard(LegalCase c) {
    final nextHearing = c.nextHearing;
    final hearingIsToday = nextHearing != null &&
        DateFormat('yyyy-MM-dd').format(nextHearing) ==
            DateFormat('yyyy-MM-dd').format(DateTime.now());
    final hearingSoon = nextHearing != null &&
        nextHearing.difference(DateTime.now()).inDays <= 7 &&
        nextHearing.isAfter(DateTime.now());

    Color statusColor = c.status == 'Active'
        ? Colors.blue
        : c.status == 'Pending'
            ? Colors.amber.shade700
            : Colors.green;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CaseDetailScreen(legalCase: c)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: hearingSoon
              ? Border.all(color: Colors.amber.shade300, width: 1.5)
              : Border.all(color: Colors.grey.shade100),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_getCaseIcon(c.type), color: statusColor, size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        Row(
                          children: [
                            Text(c.type, style: TextStyle(fontSize: 10, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
                            if (c.cnrNumber != null) ...[
                              const SizedBox(width: 6),
                              Icon(LucideIcons.link2, size: 10, color: Colors.blue.shade300),
                              const SizedBox(width: 2),
                              Text('CNR', style: TextStyle(fontSize: 9, color: Colors.blue.shade400, fontWeight: FontWeight.bold)),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(c.status, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: statusColor)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Stats row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _miniStat(LucideIcons.gitCommit, '${c.timeline.length}', 'Updates', Colors.indigo),
                  const SizedBox(width: 12),
                  _miniStat(LucideIcons.indianRupee, '${c.totalSpent.toStringAsFixed(0)}', 'Spent', Colors.green),
                  const SizedBox(width: 12),
                  _miniStat(LucideIcons.users, '${c.witnesses.length}', 'Witnesses', Colors.deepPurple),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Next hearing banner
            if (nextHearing != null)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: hearingIsToday ? Colors.red.shade50 : hearingSoon ? Colors.amber.shade50 : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: hearingIsToday ? Colors.red.shade200 : hearingSoon ? Colors.amber.shade200 : Colors.grey.shade200),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.gavel, size: 12,
                        color: hearingIsToday ? Colors.red : hearingSoon ? Colors.amber.shade700 : Colors.grey),
                    const SizedBox(width: 6),
                    Text(
                      hearingIsToday ? 'HEARING TODAY' : 'Next hearing: ${DateFormat('MMM dd, yyyy').format(nextHearing)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: hearingIsToday ? Colors.red.shade700 : hearingSoon ? Colors.amber.shade800 : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(IconData icon, String value, String label, Color color) {
    return Row(
      children: [
        Icon(icon, size: 11, color: color),
        const SizedBox(width: 4),
        Text(value, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade700)),
        const SizedBox(width: 2),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
      ],
    );
  }

  IconData _getCaseIcon(String type) {
    switch (type) {
      case 'Divorce': return LucideIcons.scissors;
      case 'Child Custody': return LucideIcons.baby;
      case 'Alimony': return LucideIcons.banknote;
      case 'Property Dispute': return LucideIcons.home;
      case 'Maintenance': return LucideIcons.heartHandshake;
      case 'Domestic Violence': return LucideIcons.shieldAlert;
      default: return LucideIcons.fileText;
    }
  }
}
