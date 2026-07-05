import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class DiscoverabilityTermsSheet extends StatelessWidget {
  final VoidCallback onAccept;

  const DiscoverabilityTermsSheet({super.key, required this.onAccept});

  static void show(BuildContext context, {required VoidCallback onAccept}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DiscoverabilityTermsSheet(onAccept: onAccept),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40, height: 4,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 24, right: 24, top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 32,
              ),
              child: Column(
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
                        child: Icon(LucideIcons.shieldCheck,
                            color: Colors.blue.shade700, size: 22),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Before You Opt In',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w900,
                              color: Color(0xFF1E293B)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Data Privacy & Discoverability Terms',
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade500,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 20),

                  _section(
                    icon: LucideIcons.eye,
                    color: Colors.indigo,
                    title: 'What Verified Professionals Can See',
                    points: [
                      'Your city and state',
                      'Your dispute category (e.g. Divorce, Property)',
                      'Your marital status',
                      'Approximately when you registered',
                      'Your name, phone, and email are hidden by default',
                    ],
                  ),
                  const SizedBox(height: 16),

                  _section(
                    icon: LucideIcons.lock,
                    color: Colors.green,
                    title: 'How Your Identity is Protected',
                    points: [
                      'You are shown as "Litigant #XXXX" — no name visible',
                      'Only Lexami-verified lawyers, counsellors, and retired judges can view the feed',
                      'A professional must pay ₹49 to reveal your contact details',
                      'You receive a connection request before any direct contact',
                      'You can accept or reject any request',
                    ],
                  ),
                  const SizedBox(height: 16),

                  _section(
                    icon: LucideIcons.toggleRight,
                    color: Colors.amber.shade700,
                    title: 'Your Control',
                    points: [
                      'You can turn off discoverability at any time from your profile',
                      'Turning off immediately removes you from the professional feed',
                      'Previously accepted requests remain — only new requests are stopped',
                    ],
                  ),
                  const SizedBox(height: 16),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.info,
                            size: 14, color: Colors.grey.shade500),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'By tapping "I Agree & Enable", you provide explicit consent under the Digital Personal Data Protection Act, 2023 (DPDP Act) for Lexami to make your anonymised profile discoverable to verified legal professionals on this platform.',
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                                height: 1.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onAccept();
                      },
                      icon: const Icon(LucideIcons.check, size: 16),
                      label: const Text('I Agree & Enable'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E293B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('No Thanks',
                          style: TextStyle(
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section({
    required IconData icon,
    required Color color,
    required String title,
    required List<String> points,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Text(title,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1E293B))),
          ],
        ),
        const SizedBox(height: 8),
        ...points.map((p) => Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.chevronRight,
                      size: 12, color: Colors.grey.shade400),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(p,
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            height: 1.4)),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}
