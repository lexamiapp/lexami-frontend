// LexAni — Integration Test: Litigant–Advisor Connection Flow
// Run: flutter test integration_test/connection_flow_test.dart
// Requires: Android emulator or device, live Firebase (lexani-5df0d)

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lexami_app/main.dart' as app;

const _litigantEmail = 'thakur.abhishek2030@gmail.com';
const _lawyerEmail   = 'kumar.mitu96@gmail.com';
const _password      = 'Lexani@2026';

// ─── Result recorder ─────────────────────────────────────────────────────────
class _R {
  final String id;
  final String desc;
  String status = 'SKIP'; // PASS | FAIL | SKIP
  String note   = '';
  _R(this.id, this.desc);

  void pass()                     { status = 'PASS'; debugPrint('  ✅ [$id] $desc'); }
  void fail(Object e)             { status = 'FAIL'; note = e.toString(); debugPrint('  ❌ [$id] $desc\n     $e'); }
  void skip(String reason)        { status = 'SKIP'; note = reason; debugPrint('  ⏭  [$id] $desc — $reason'); }
}

final _T = <String, _R>{};

// ─── Helpers ─────────────────────────────────────────────────────────────────

/// Types credentials and taps SIGN IN. No-op if already on home screen.
Future<void> _signIn(WidgetTester t, String email) async {
  if (find.text('SIGN IN').evaluate().isEmpty) return;
  final fields = find.byType(TextField);
  await t.enterText(fields.first, email);
  await t.enterText(fields.last, _password);
  await t.pumpAndSettle();
  await t.tap(find.text('SIGN IN'));
  await t.pumpAndSettle(const Duration(seconds: 8));
}

/// Signs out via Firebase directly and waits for redirect to login.
Future<void> _signOut(WidgetTester t) async {
  await FirebaseAuth.instance.signOut();
  await t.pump(const Duration(seconds: 1));
  await t.pumpAndSettle(const Duration(seconds: 4));
}

/// Taps the Advisors / Clients bottom nav tab.
Future<void> _tapAdvisorsTab(WidgetTester t) async {
  final clients  = find.text('Clients');
  final advisors = find.text('Advisors');
  if (clients.evaluate().isNotEmpty) {
    await t.tap(clients.first);
  } else if (advisors.evaluate().isNotEmpty) {
    await t.tap(advisors.first);
  }
  await t.pumpAndSettle(const Duration(seconds: 5));
}

// ─── Main ─────────────────────────────────────────────────────────────────────

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Litigant–Advisor Connection Flow',
    timeout: const Timeout(Duration(minutes: 6)),
    (tester) async {
      // Boot the app once for the entire suite.
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // ════════════════════════════════════════════════════════════════════════
      //  PART A  ·  LITIGANT FLOW
      // ════════════════════════════════════════════════════════════════════════

      debugPrint('\n──── PART A: LITIGANT FLOW ────');

      // T1 — Litigant sign-in
      _T['T1'] = _R('T1', 'Litigant authenticates with valid credentials');
      try {
        expect(find.text('SIGN IN'), findsOneWidget,
            reason: 'Expected login screen on app start');
        await _signIn(tester, _litigantEmail);
        expect(find.text('SIGN IN'), findsNothing,
            reason: 'Login screen should be gone after sign-in');
        _T['T1']!.pass();
      } catch (e) { _T['T1']!.fail(e); }

      // T2 — Litigant's Advisors tab shows Advisor Marketplace
      _T['T2'] = _R('T2', 'Litigant sees Advisor Marketplace on Advisors tab');
      try {
        await _tapAdvisorsTab(tester);
        expect(find.text('Advisor Marketplace'), findsOneWidget);
        _T['T2']!.pass();
      } catch (e) { _T['T2']!.fail(e); }

      // T3 — Both category tabs present
      _T['T3'] = _R('T3', 'Advocates and Counselors category tabs are visible');
      try {
        expect(find.text('Advocates'),  findsOneWidget);
        expect(find.text('Counselors'), findsOneWidget);
        _T['T3']!.pass();
      } catch (e) { _T['T3']!.fail(e); }

      // T4 — Advisor list loads without error
      _T['T4'] = _R('T4', 'Advisor list renders without an error state');
      try {
        await tester.pumpAndSettle(const Duration(seconds: 5));
        expect(find.text('Error loading advisors'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        _T['T4']!.pass();
      } catch (e) { _T['T4']!.fail(e); }

      await _signOut(tester);

      // ════════════════════════════════════════════════════════════════════════
      //  PART B  ·  LAWYER FLOW
      // ════════════════════════════════════════════════════════════════════════

      debugPrint('\n──── PART B: LAWYER FLOW ────');

      // T5 — Lawyer sign-in
      _T['T5'] = _R('T5', 'Lawyer authenticates with valid credentials');
      try {
        expect(find.text('SIGN IN'), findsOneWidget);
        await _signIn(tester, _lawyerEmail);
        expect(find.text('SIGN IN'), findsNothing);
        _T['T5']!.pass();
      } catch (e) { _T['T5']!.fail(e); }

      // T6 — Tab routes to role-appropriate screen
      _T['T6'] = _R('T6', 'Lawyer tab routes to correct screen based on verification');
      try {
        await tester.pumpAndSettle(const Duration(seconds: 4));
        await _tapAdvisorsTab(tester);

        final seesClientFeed  = find.text('Find Clients').evaluate().isNotEmpty;
        final seesPending     = find.text('Application Under Review').evaluate().isNotEmpty;
        final seesUnverified  = find.text('Verification Required').evaluate().isNotEmpty;

        expect(seesClientFeed || seesPending || seesUnverified, isTrue,
            reason: 'One of the three role-based states must be displayed');
        _T['T6']!.pass();
      } catch (e) { _T['T6']!.fail(e); }

      // ── Verification gate ──────────────────────────────────────────────────
      final lawyerVerified = find.text('Find Clients').evaluate().isNotEmpty;

      // T7 — Verified lawyer sees client lead feed
      _T['T7'] = _R('T7', 'Verified lawyer sees client lead feed header');
      if (!lawyerVerified) {
        _T['T7']!.skip('Lawyer account not yet verified in Firebase');
      } else {
        try {
          await tester.pumpAndSettle(const Duration(seconds: 4));
          final hasFeedHeader  = find.textContaining('LITIGANT').evaluate().isNotEmpty;
          final hasEmptyState  = find.text('No litigants have opted in yet.\nCheck back soon.').evaluate().isNotEmpty ||
                                 find.textContaining('No litigants found').evaluate().isNotEmpty;
          expect(hasFeedHeader || hasEmptyState, isTrue);
          _T['T7']!.pass();
        } catch (e) { _T['T7']!.fail(e); }
      }

      // T8 — Lawyer sends connection request to discoverable litigant
      _T['T8'] = _R('T8', 'Lawyer sends connection request to litigant');
      if (!lawyerVerified) {
        _T['T8']!.skip('Lawyer not verified');
      } else {
        await tester.pumpAndSettle(const Duration(seconds: 4));
        final requestBtns = find.text('Request to Connect');
        if (requestBtns.evaluate().isEmpty) {
          _T['T8']!.skip('No discoverable litigants in feed — litigant may not have isDiscoverable=true');
        } else {
          try {
            await tester.tap(requestBtns.first);
            await tester.pumpAndSettle(const Duration(seconds: 2));

            // Confirmation dialog appears
            expect(find.text('Send Connection Request'), findsOneWidget);
            await tester.tap(find.text('Send Request'));
            await tester.pumpAndSettle(const Duration(seconds: 6));

            // Success snackbar
            expect(find.text('Connection request sent!'), findsOneWidget);
            _T['T8']!.pass();
          } catch (e) { _T['T8']!.fail(e); }
        }
      }

      await _signOut(tester);

      // ════════════════════════════════════════════════════════════════════════
      //  RESULTS SUMMARY
      // ════════════════════════════════════════════════════════════════════════

      final passed  = _T.values.where((r) => r.status == 'PASS').length;
      final failed  = _T.values.where((r) => r.status == 'FAIL').length;
      final skipped = _T.values.where((r) => r.status == 'SKIP').length;

      debugPrint('\n╔══════════════════════════════════════════════════════╗');
      debugPrint('║          LEXANI CONNECTION FLOW — TEST RESULTS        ║');
      debugPrint('╠══════════════════════════════════════════════════════╣');
      for (final r in _T.values) {
        final icon = r.status == 'PASS' ? '✅' : (r.status == 'SKIP' ? '⏭ ' : '❌');
        debugPrint('║ $icon [${r.id}] ${r.desc.padRight(40).substring(0, 40)} ║');
        if (r.note.isNotEmpty && r.status != 'PASS') {
          debugPrint('║      └─ ${r.note.length > 46 ? r.note.substring(0, 46) : r.note.padRight(46)} ║');
        }
      }
      debugPrint('╠══════════════════════════════════════════════════════╣');
      debugPrint('║  PASS: $passed   FAIL: $failed   SKIP: $skipped'
          .padRight(54) + '║');
      debugPrint('╚══════════════════════════════════════════════════════╝\n');

      // Fail the test suite only if any test FAILED (not skipped).
      expect(failed, 0,
          reason: 'One or more test cases failed. See output above.');
    },
  );
}
