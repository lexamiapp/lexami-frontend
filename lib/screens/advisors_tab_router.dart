import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';
import '../utils/professional_state.dart';
import '../widgets/app_drawer.dart';
import 'lawyer/advisor_search_screen.dart';
import 'my_briefs_screen.dart';
import 'client_discovery_screen.dart';
import 'case_briefs_screen.dart';

/// Renders the "Advisors / Clients" tab based on role:
///   Litigants  → tabs: Advisors | My Briefs
///   Advisors   → tabs: Clients  | Case Briefs
class AdvisorsTabRouter extends StatelessWidget {
  const AdvisorsTabRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);

    if (auth.currentUserId == null) return const _LitigantTabs();

    return StreamBuilder<UserProfile?>(
      stream: firestore.streamUserProfile(auth.currentUserId!),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final profile = snap.data;
        if (profile?.isProfessional == true) {
          return const _AdvisorTabs();
        }
        return const _LitigantTabs();
      },
    );
  }
}

// ── Litigant: Advisors | My Briefs ────────────────────────────────────────

class _LitigantTabs extends StatefulWidget {
  const _LitigantTabs();
  @override
  State<_LitigantTabs> createState() => _LitigantTabsState();
}

class _LitigantTabsState extends State<_LitigantTabs>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text('Advisors',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF1E293B),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF1E293B),
          indicatorWeight: 2.5,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          tabs: const [
            Tab(text: 'Advisors'),
            Tab(text: 'My Briefs'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AdvisorSearchBody(),
          MyBriefsScreen(),
        ],
      ),
    );
  }
}

class _AdvisorSearchBody extends StatelessWidget {
  const _AdvisorSearchBody();
  @override
  Widget build(BuildContext context) =>
      const AdvisorSearchScreen(standalone: false);
}

// ── Advisor: Clients | Case Briefs ────────────────────────────────────────

class _AdvisorTabs extends StatefulWidget {
  const _AdvisorTabs();
  @override
  State<_AdvisorTabs> createState() => _AdvisorTabsState();
}

class _AdvisorTabsState extends State<_AdvisorTabs>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text('Find Clients',
            style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF1E293B),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF1E293B),
          indicatorWeight: 2.5,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
          tabs: const [
            Tab(text: 'Clients'),
            Tab(text: 'Case Briefs'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _ClientDiscoveryBody(),
          CaseBriefsScreen(),
        ],
      ),
    );
  }
}

class _ClientDiscoveryBody extends StatelessWidget {
  const _ClientDiscoveryBody();
  @override
  Widget build(BuildContext context) =>
      const ClientDiscoveryScreen(standalone: false);
}
