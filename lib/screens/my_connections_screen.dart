import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';
import '../utils/professional_state.dart';
import '../widgets/app_drawer.dart';

class MyConnectionsScreen extends StatelessWidget {
  const MyConnectionsScreen({super.key});

  static String chatId(String uid1, String uid2) {
    final sorted = [uid1, uid2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final myUid = auth.currentUserId ?? '';

    return StreamBuilder<UserProfile?>(
      stream: firestore.streamUserProfile(myUid),
      builder: (context, profileSnap) {
        final myProfile = profileSnap.data;
        final isProfessional = myProfile?.isProfessional ?? false;

        return Scaffold(
          drawer: const AppDrawer(),
          backgroundColor: Colors.grey.shade50,
          appBar: AppBar(
            leading: Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(LucideIcons.menu),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
              ),
            ),
            title: const Text('My Connections',
                style: TextStyle(fontWeight: FontWeight.bold)),
            elevation: 0,
          ),
          body: _ConnectionsBody(
            myUid: myUid,
            isProfessional: isProfessional,
            myProfile: myProfile,
            firestore: firestore,
          ),
        );
      },
    );
  }
}

class _ConnectionsBody extends StatelessWidget {
  final String myUid;
  final bool isProfessional;
  final UserProfile? myProfile;
  final FirestoreService firestore;

  const _ConnectionsBody({
    required this.myUid,
    required this.isProfessional,
    required this.myProfile,
    required this.firestore,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: firestore.streamIncomingPendingRequests(myUid),
      builder: (context, incomingSnap) {
        return StreamBuilder<List<Map<String, dynamic>>>(
          stream: firestore.streamOutgoingPendingRequests(myUid),
          builder: (context, outgoingSnap) {
            return StreamBuilder<List<Map<String, dynamic>>>(
              stream: firestore.streamMyConnections(myUid),
              builder: (context, connectedSnap) {
                final incoming = incomingSnap.data ?? [];
                final outgoing = outgoingSnap.data ?? [];
                final connected = connectedSnap.data ?? [];

                final loading =
                    incomingSnap.connectionState == ConnectionState.waiting ||
                        outgoingSnap.connectionState == ConnectionState.waiting ||
                        connectedSnap.connectionState == ConnectionState.waiting;

                if (loading &&
                    incoming.isEmpty &&
                    outgoing.isEmpty &&
                    connected.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (incoming.isEmpty && outgoing.isEmpty && connected.isEmpty) {
                  return _buildEmptyState(context);
                }

                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (incoming.isNotEmpty) ...[
                      _sectionHeader(
                        icon: LucideIcons.bell,
                        label: isProfessional
                            ? 'CONSULTATION REQUESTS'
                            : 'PITCHES FROM ADVISORS',
                        color: Colors.orange.shade700,
                        count: incoming.length,
                      ),
                      const SizedBox(height: 12),
                      ...incoming.map((req) => _IncomingCard(
                            request: req,
                            myUid: myUid,
                            firestore: firestore,
                          )),
                      const SizedBox(height: 24),
                    ],
                    if (outgoing.isNotEmpty) ...[
                      _sectionHeader(
                        icon: LucideIcons.clock,
                        label: isProfessional
                            ? 'PITCHES YOU SENT'
                            : 'YOUR REQUESTS (AWAITING)',
                        color: Colors.blue.shade700,
                        count: outgoing.length,
                      ),
                      const SizedBox(height: 12),
                      ...outgoing.map((req) => _OutgoingCard(
                            request: req,
                            myUid: myUid,
                            firestore: firestore,
                          )),
                      const SizedBox(height: 24),
                    ],
                    if (connected.isNotEmpty) ...[
                      _sectionHeader(
                        icon: LucideIcons.checkCircle,
                        label: 'CONNECTED',
                        color: Colors.green.shade700,
                        count: connected.length,
                      ),
                      const SizedBox(height: 12),
                      ...connected.map((conn) => _ConnectionCard(
                            connection: conn,
                            myUid: myUid,
                            firestore: firestore,
                          )),
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _sectionHeader({
    required IconData icon,
    required String label,
    required Color color,
    required int count,
  }) {
    return Row(
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.8)),
        const SizedBox(width: 6),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text('$count',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: color)),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child:
                  Icon(LucideIcons.userX, size: 48, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 24),
            const Text('No Connections Yet',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            Text(
              isProfessional
                  ? 'Pitch a litigant from the Clients tab or wait for consultation requests.'
                  : 'Browse advisors and send a consultation request, or post a case brief.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.grey.shade600, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => context.go('/advisors'),
              icon: const Icon(LucideIcons.users, size: 16),
              label:
                  Text(isProfessional ? 'FIND CLIENTS' : 'BROWSE ADVISORS'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueGrey.shade900,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Incoming request card ──────────────────────────────────────────────────

class _IncomingCard extends StatefulWidget {
  final Map<String, dynamic> request;
  final String myUid;
  final FirestoreService firestore;
  const _IncomingCard(
      {required this.request, required this.myUid, required this.firestore});
  @override
  State<_IncomingCard> createState() => _IncomingCardState();
}

class _IncomingCardState extends State<_IncomingCard> {
  bool _responding = false;

  Future<void> _respond(bool accept) async {
    setState(() => _responding = true);
    try {
      await widget.firestore
          .respondToConnectionRequest(widget.request['id'] as String, accept);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(accept ? 'Connection accepted!' : 'Request declined.'),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
        setState(() => _responding = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final fromName = req['fromName'] as String? ?? 'User';
    final fromRole = req['fromRole'] as String? ?? '';
    final message = req['message'] as String? ?? '';
    final type = req['type'] as String? ?? 'consultation_request';
    final advisorRate = req['advisorRate'];
    final createdAt = req['createdAt'];
    String dateStr = '';
    if (createdAt != null) {
      try {
        dateStr =
            DateFormat('d MMM').format((createdAt as dynamic).toDate() as DateTime);
      } catch (_) {}
    }
    final isPitch = type == 'pitch';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange.shade100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.blue.shade50,
                child: Text(
                    fromName.isNotEmpty ? fromName[0].toUpperCase() : '?',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(fromName,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    if (fromRole.isNotEmpty)
                      Text(_roleLabel(fromRole),
                          style: TextStyle(
                              color: Colors.blue.shade600,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isPitch
                          ? Colors.purple.shade50
                          : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isPitch ? 'PITCH' : 'REQUEST',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: isPitch
                              ? Colors.purple.shade700
                              : Colors.orange.shade700),
                    ),
                  ),
                  if (dateStr.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(dateStr,
                          style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade400)),
                    ),
                ],
              ),
            ],
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(message,
                  style: const TextStyle(fontSize: 13, height: 1.4)),
            ),
          ],
          if (advisorRate != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(LucideIcons.indianRupee,
                    size: 12, color: Colors.green.shade700),
                const SizedBox(width: 4),
                Text('$advisorRate / min consultation rate',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.green.shade700)),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _responding ? null : () => _respond(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade600,
                    side: BorderSide(color: Colors.red.shade200),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: const Text('DECLINE',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _responding ? null : () => _respond(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: _responding
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('ACCEPT',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Outgoing request card ──────────────────────────────────────────────────

class _OutgoingCard extends StatelessWidget {
  final Map<String, dynamic> request;
  final String myUid;
  final FirestoreService firestore;
  const _OutgoingCard(
      {required this.request, required this.myUid, required this.firestore});

  @override
  Widget build(BuildContext context) {
    final req = request;
    final toUid = req['toUid'] as String? ?? '';
    final type = req['type'] as String? ?? 'consultation_request';
    final message = req['message'] as String? ?? '';

    return FutureBuilder<UserProfile?>(
      future: firestore.getUserProfile(toUid),
      builder: (context, snap) {
        final name = snap.data?.fullName ?? 'User';
        final role = snap.data?.roleDisplayName ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.blue.shade100),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)
            ],
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.blue.shade50,
                child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade700)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    if (role.isNotEmpty)
                      Text(role,
                          style: TextStyle(
                              color: Colors.blue.shade600,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                    if (message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          message,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade500),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  type == 'pitch' ? 'PITCH SENT' : 'AWAITING',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      color: Colors.blue.shade700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Accepted connection card ───────────────────────────────────────────────

class _ConnectionCard extends StatelessWidget {
  final Map<String, dynamic> connection;
  final String myUid;
  final FirestoreService firestore;
  const _ConnectionCard(
      {required this.connection, required this.myUid, required this.firestore});

  String get otherUid =>
      connection['fromUid'] == myUid
          ? connection['toUid'] as String
          : connection['fromUid'] as String;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserProfile?>(
      future: firestore.getUserProfile(otherUid),
      builder: (context, snap) {
        final profile = snap.data;
        final name =
            profile?.fullName ?? connection['fromName'] as String? ?? 'User';
        final role = profile?.roleDisplayName ?? '';
        final photo = profile?.photoUrl;
        final phone = profile?.mobile ?? '';

        final respondedAt = connection['respondedAt'];
        String connectedOn = '';
        if (respondedAt != null) {
          try {
            connectedOn = DateFormat('d MMM yyyy')
                .format((respondedAt as dynamic).toDate() as DateTime);
          } catch (_) {}
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.blue.shade50,
                    backgroundImage:
                        photo != null ? NetworkImage(photo) : null,
                    child: photo == null
                        ? Text(
                            name.isNotEmpty ? name[0].toUpperCase() : '?',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Colors.blue.shade700),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        if (role.isNotEmpty)
                          Text(role,
                              style: TextStyle(
                                  color: Colors.blue.shade600,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600)),
                        if (connectedOn.isNotEmpty)
                          Text('Connected $connectedOn',
                              style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 11)),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.check,
                            size: 10, color: Colors.green.shade700),
                        const SizedBox(width: 4),
                        Text('Connected',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.green.shade700)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final cid =
                            MyConnectionsScreen.chatId(myUid, otherUid);
                        context.push('/connections/chat', extra: {
                          'chatId': cid,
                          'otherUid': otherUid,
                          'otherName': name,
                          'otherPhotoUrl': photo,
                          'otherRole': role,
                        });
                      },
                      icon: const Icon(LucideIcons.messageSquare, size: 16),
                      label: const Text('CHAT'),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: phone.isEmpty
                          ? null
                          : () async {
                              final uri = Uri(scheme: 'tel', path: phone);
                              if (await canLaunchUrl(uri)) {
                                await launchUrl(uri);
                              }
                            },
                      icon: const Icon(LucideIcons.phone, size: 16),
                      label: Text(phone.isEmpty ? 'NO NUMBER' : 'CALL'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blueGrey.shade900,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

String _roleLabel(String role) {
  switch (role) {
    case 'lawyer':
      return 'Lawyer';
    case 'counsellor':
      return 'Counsellor';
    case 'retired_judge':
      return 'Retired Judge';
    default:
      return 'Member';
  }
}
