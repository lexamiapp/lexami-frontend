import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

enum PremiumTrigger {
  aiAnalysis,
  evidenceVault,
  myCases,
  advisorMatch,
  wallet,
  general,
}

class PremiumUpgradeSheet {
  static void show(BuildContext context, {PremiumTrigger trigger = PremiumTrigger.general}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _PremiumSheetContent(trigger: trigger),
    );
  }
}

class _PremiumSheetContent extends StatelessWidget {
  final PremiumTrigger trigger;
  const _PremiumSheetContent({required this.trigger});

  _TriggerMeta get _meta {
    switch (trigger) {
      case PremiumTrigger.aiAnalysis:
        return _TriggerMeta(
          icon: LucideIcons.brainCircuit,
          color: Colors.indigo,
          headline: 'Unlimited AI Analyses',
          detail: 'Free plan: 3 generic analyses/day. Premium unlocks unlimited evidence-grounded AI — context-aware, based on your actual uploaded documents.',
        );
      case PremiumTrigger.evidenceVault:
        return _TriggerMeta(
          icon: LucideIcons.folderLock,
          color: Colors.indigo,
          headline: '5 GB Evidence Vault',
          detail: 'Free plan: 500 MB storage. Premium expands your vault to 5 GB — store all documents, photos, and audio evidence, securely encrypted.',
        );
      case PremiumTrigger.myCases:
        return _TriggerMeta(
          icon: LucideIcons.briefcase,
          color: Colors.green,
          headline: 'Unlimited Cases',
          detail: 'Free plan: up to 5 active cases. Premium removes all limits and adds a full case timeline & expense tracker in one place.',
        );
      case PremiumTrigger.advisorMatch:
        return _TriggerMeta(
          icon: LucideIcons.users,
          color: Colors.amber,
          headline: 'Priority Lawyer Matching',
          detail: 'AI-powered recommendation of verified lawyers based on your case specifics, with faster response guarantees.',
        );
      case PremiumTrigger.wallet:
      case PremiumTrigger.general:
        return _TriggerMeta(
          icon: LucideIcons.star,
          color: const Color(0xFFD97706),
          headline: 'Upgrade to Premium',
          detail: 'Get the most out of LexAni with unlimited access to all features.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _meta;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 24, right: 24, top: 24,
          bottom: MediaQuery.of(context).viewInsets.bottom + 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 24),

            // Icon
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: meta.color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(meta.icon, color: meta.color, size: 28),
            ),
            const SizedBox(height: 14),

            // Headline
            Text(meta.headline,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
            const SizedBox(height: 8),
            Text(meta.detail,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600, height: 1.5)),
            const SizedBox(height: 24),

            // Plan comparison header
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Expanded(flex: 3, child: SizedBox()),
                  Expanded(flex: 2, child: Text('FREE', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade400, letterSpacing: 0.8))),
                  Expanded(flex: 3, child: Text('PREMIUM', textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFFD97706), letterSpacing: 0.8))),
                ],
              ),
            ),

            // Plan comparison rows
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade100),
              ),
              child: Column(
                children: [
                  _planRow('AI Analyses', '3 / day', 'Unlimited', highlight: trigger == PremiumTrigger.aiAnalysis),
                  _planRow('Evidence-Grounded AI', 'Generic', 'Full depth', highlight: trigger == PremiumTrigger.aiAnalysis),
                  _planRow('Document Drafting', '—', 'Included'),
                  _planRow('Hearing Reminders', '—', 'Included'),
                  _planRow('Alimony AI Audit', '—', 'Included'),
                  _planRow('Multi-Language Export', '—', '10 languages'),
                  _planRow('Evidence Vault', '500 MB', '5 GB', highlight: trigger == PremiumTrigger.evidenceVault),
                  _planRow('Case Timeline & Tracker', '—', 'Included', highlight: trigger == PremiumTrigger.myCases),
                  _planRow('Active Cases', 'Up to 5', 'Unlimited', highlight: trigger == PremiumTrigger.myCases),
                  _planRow('Lawyer Matching', 'Browse', 'Priority AI', highlight: trigger == PremiumTrigger.advisorMatch),
                  _planRow('Secure Messaging', '—', 'Included'),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Pricing
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _pricePill('₹199 / month', false),
                const SizedBox(width: 10),
                _pricePill('₹1,499 / year  — Save 37%', true),
              ],
            ),
            const SizedBox(height: 20),

            // CTA
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  context.go('/profile');
                },
                icon: const Icon(LucideIcons.star, size: 16),
                label: const Text('View Plans & Upgrade'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Maybe Later', style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _planRow(String feature, String free, String premium, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: highlight
          ? BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(feature,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w900 : FontWeight.bold,
                color: highlight ? const Color(0xFF92400E) : const Color(0xFF1E293B),
              )),
          ),
          Expanded(
            flex: 2,
            child: Text(free, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.check, size: 12,
                  color: highlight ? const Color(0xFFD97706) : Colors.green.shade600),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(premium,
                    style: TextStyle(
                      fontSize: 11,
                      color: highlight ? const Color(0xFFD97706) : Colors.green.shade700,
                      fontWeight: FontWeight.w900,
                    )),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pricePill(String label, bool highlighted) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0xFFD97706) : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: highlighted ? const Color(0xFFD97706) : Colors.grey.shade300),
      ),
      child: Text(label,
        style: TextStyle(
          fontSize: 11, fontWeight: FontWeight.w900,
          color: highlighted ? Colors.white : Colors.blueGrey.shade700,
        )),
    );
  }
}

class _TriggerMeta {
  final IconData icon;
  final Color color;
  final String headline;
  final String detail;
  const _TriggerMeta({required this.icon, required this.color, required this.headline, required this.detail});
}
