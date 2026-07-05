import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';
import '../utils/payment_config.dart';
import '../utils/professional_state.dart';

class ClientDiscoveryScreen extends StatefulWidget {
  final bool standalone;
  const ClientDiscoveryScreen({super.key, this.standalone = true});

  @override
  State<ClientDiscoveryScreen> createState() => _ClientDiscoveryScreenState();
}

class _ClientDiscoveryScreenState extends State<ClientDiscoveryScreen> {
  String _selectedFilter = 'All';

  final List<String> _filters = [
    'All', 'Divorce', 'Child Custody', 'Property Dispute',
    'Alimony', 'Domestic Violence', 'Maintenance', 'Others',
  ];

  final Map<String, bool> _revealedContacts = {};
  final Set<String> _requestSent = {};

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context);
    final firestore = Provider.of<FirestoreService>(context);

    final bodyContent = auth.currentUserId == null
        ? const Center(child: Text('Please log in'))
        : StreamBuilder<UserProfile?>(
            stream: firestore.streamUserProfile(auth.currentUserId!),
            builder: (context, profSnap) {
              final me = profSnap.data;
              if (me == null) {
                return const Center(child: CircularProgressIndicator());
              }
              final state = me.professionalState;
              if (state == ProfessionalState.litigant ||
                  state == ProfessionalState.unsubmitted ||
                  state == ProfessionalState.pending) {
                return _buildAccessDenied(state);
              }
              return Column(
                children: [
                  _buildHeader(me),
                  _buildFilters(),
                  Expanded(child: _buildFeed(me, firestore)),
                ],
              );
            },
          );

    if (!widget.standalone) return bodyContent;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text('Find Clients',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.white,
      ),
      body: bodyContent,
    );
  }

  Widget _buildHeader(UserProfile me) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Client Lead Feed',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.grey.shade500,
                        letterSpacing: 0.8)),
                const SizedBox(height: 2),
                Text('Litigants who opted in to be found',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: me.isPremiumUser
                  ? const Color(0xFFFFF7ED)
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(
                  me.isPremiumUser ? LucideIcons.star : LucideIcons.zap,
                  size: 12,
                  color: me.isPremiumUser
                      ? const Color(0xFFD97706)
                      : Colors.grey.shade500,
                ),
                const SizedBox(width: 4),
                Text(
                  me.isPremiumUser ? 'Unlimited requests' : '3 requests/day',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: me.isPremiumUser
                          ? const Color(0xFFD97706)
                          : Colors.grey.shade600),
                ),
              ],
            ),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF1E293B) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(f,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: selected ? Colors.white : Colors.grey.shade600)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFeed(UserProfile me, FirestoreService firestore) {
    return StreamBuilder<List<UserProfile>>(
      stream: firestore.streamDiscoverableLitigants(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snap.data ?? [];
        final filtered = _selectedFilter == 'All'
            ? all
            : all.where((u) => u.disputeNature == _selectedFilter).toList();

        if (filtered.isEmpty) {
          return _buildEmptyState();
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'SHOWING ${filtered.length} LITIGANT${filtered.length == 1 ? '' : 'S'}',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Colors.grey.shade400,
                      letterSpacing: 0.8),
                ),
              );
            }
            return _buildLeadCard(filtered[i - 1], me, firestore);
          },
        );
      },
    );
  }

  Widget _buildLeadCard(
      UserProfile litigant, UserProfile me, FirestoreService firestore) {
    final shortId =
        litigant.uid.substring(litigant.uid.length - 6).toUpperCase();
    final alreadyRevealed = _revealedContacts[litigant.uid] ?? false;
    final alreadyRequested = _requestSent.contains(litigant.uid);

    final daysAgo = litigant.discoveryTermsAcceptedAt != null
        ? DateTime.now().difference(litigant.discoveryTermsAcceptedAt!).inDays
        : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.user,
                    color: Colors.blueGrey.shade400, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Litigant #$shortId',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                color: Color(0xFF1E293B))),
                        if (alreadyRevealed) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('Contact Revealed',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.green.shade700)),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        Icon(LucideIcons.mapPin,
                            size: 11, color: Colors.grey.shade400),
                        const SizedBox(width: 3),
                        Text(
                          [litigant.city, litigant.state]
                              .where((s) => s.isNotEmpty)
                              .join(', '),
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade500),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Tags
          Wrap(
            spacing: 8, runSpacing: 6,
            children: [
              _tag(litigant.disputeNature, Colors.blue.shade600,
                  Colors.blue.shade50),
              _tag(litigant.maritalStatus, Colors.purple.shade600,
                  Colors.purple.shade50),
              if (daysAgo != null)
                _tag(
                    daysAgo == 0
                        ? 'Joined today'
                        : 'Joined $daysAgo day${daysAgo == 1 ? '' : 's'} ago',
                    Colors.grey.shade600,
                    Colors.grey.shade100),
            ],
          ),

          // Revealed contact info
          if (alreadyRevealed) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade100),
              ),
              child: Column(
                children: [
                  _contactRow(LucideIcons.user, litigant.fullName),
                  const SizedBox(height: 6),
                  _contactRow(LucideIcons.phone, litigant.mobile),
                  const SizedBox(height: 6),
                  _contactRow(LucideIcons.mail, litigant.email),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: alreadyRequested
                      ? null
                      : () => _sendRequest(litigant, me, firestore),
                  icon: Icon(
                      alreadyRequested
                          ? LucideIcons.checkCircle
                          : LucideIcons.send,
                      size: 14),
                  label: Text(
                      alreadyRequested ? 'Request Sent' : 'Request to Connect',
                      style: const TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: alreadyRequested
                        ? Colors.grey
                        : const Color(0xFF1E293B),
                    side: BorderSide(
                        color: alreadyRequested
                            ? Colors.grey.shade300
                            : const Color(0xFF1E293B)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: alreadyRevealed
                      ? null
                      : () => _revealContact(litigant, me, firestore),
                  icon: Icon(
                      alreadyRevealed ? LucideIcons.unlock : LucideIcons.eye,
                      size: 14),
                  label: Text(
                      alreadyRevealed ? 'Revealed' : 'Reveal Contact',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: alreadyRevealed
                        ? Colors.grey.shade200
                        : const Color(0xFFD97706),
                    foregroundColor: alreadyRevealed
                        ? Colors.grey
                        : Colors.white,
                    disabledBackgroundColor: Colors.grey.shade200,
                    disabledForegroundColor: Colors.grey,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
          if (!alreadyRevealed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(
                child: Text('₹49 deducted from wallet',
                    style: TextStyle(
                        fontSize: 10, color: Colors.grey.shade400)),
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
              fontSize: 10, fontWeight: FontWeight.w900, color: textColor)),
    );
  }

  Widget _contactRow(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, size: 13, color: Colors.green.shade700),
        const SizedBox(width: 8),
        Expanded(
          child: Text(value,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.green.shade900)),
        ),
      ],
    );
  }

  Future<void> _sendRequest(
      UserProfile litigant, UserProfile me, FirestoreService firestore) async {
    final alreadySent =
        await firestore.hasAlreadySentRequest(me.uid, litigant.uid);
    if (alreadySent) {
      setState(() => _requestSent.add(litigant.uid));
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Send Connection Request',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: Text(
            'Send a request to Litigant #${litigant.uid.substring(litigant.uid.length - 6).toUpperCase()}?\n\nThey will be notified and can accept or reject your request.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E293B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text('Send Request'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await firestore.sendConnectionRequest(
        fromUid: me.uid,
        toUid: litigant.uid,
        fromName: me.fullName,
        fromRole: me.userRole,
        message:
            'Hello, I am a ${me.roleDisplayName} and would like to discuss your case.',
      );
      setState(() => _requestSent.add(litigant.uid));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Connection request sent!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _revealContact(
      UserProfile litigant, UserProfile me, FirestoreService firestore) async {
    const revealCost = PaymentConfig.contactRevealPrice;

    final alreadyRevealed =
        await firestore.isContactRevealed(me.uid, litigant.uid);
    if (alreadyRevealed) {
      setState(() => _revealedContacts[litigant.uid] = true);
      return;
    }

    // Pre-check balance before showing the confirm dialog
    if (me.walletBalance < revealCost) {
      if (!mounted) return;
      final shortfall = (revealCost - me.walletBalance).toStringAsFixed(0);
      showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.orange.shade50, shape: BoxShape.circle),
                child: Icon(LucideIcons.wallet,
                    color: Colors.orange.shade600, size: 36),
              ),
              const SizedBox(height: 16),
              const Text('Insufficient Balance',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(
                'You need ₹$shortfall more to reveal this contact (₹${revealCost.toInt()} required).',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.push('/home/wallet');
                  },
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('TOP UP WALLET',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E293B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Maybe later')),
            ],
          ),
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Reveal Contact Details',
            style: TextStyle(fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'This will reveal the full name, phone number, and email of this litigant.'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.wallet,
                      size: 16, color: Color(0xFFD97706)),
                  const SizedBox(width: 8),
                  Text(
                      '₹${revealCost.toInt()} will be deducted  (balance: ₹${me.walletBalance.toStringAsFixed(0)})',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF92400E),
                          fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('This unlock is permanent.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12))),
            child: const Text('Pay ₹${PaymentConfig.contactRevealPriceInt} & Reveal'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await firestore.revealContact(me.uid, litigant.uid);
      setState(() => _revealedContacts[litigant.uid] = true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Contact revealed! ₹49 deducted from wallet.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _buildAccessDenied(ProfessionalState state) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                  color: Colors.amber.shade50, shape: BoxShape.circle),
              child: Icon(LucideIcons.lock,
                  size: 40, color: Colors.amber.shade700),
            ),
            const SizedBox(height: 24),
            Text(
              state == ProfessionalState.pending
                  ? 'Application Under Review'
                  : 'Verification Required',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 10),
            Text(
              state == ProfessionalState.pending
                  ? 'Your credential application is being reviewed by our team. This feature unlocks once you are verified.'
                  : 'Only verified lawyers, counsellors, and retired judges can access the client feed. Please complete your credential submission.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.users, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              _selectedFilter == 'All'
                  ? 'No litigants have opted in yet.\nCheck back soon.'
                  : 'No litigants found for "$_selectedFilter".',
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
}
