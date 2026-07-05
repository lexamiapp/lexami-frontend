import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'firebase_options.dart';
import 'utils/app_localizations.dart';
import 'utils/constants.dart';
import 'providers/language_provider.dart';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'services/gemini_service.dart';
import 'services/local_ai_service.dart';
import 'services/config_service.dart';
import 'services/notification_service.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/verification_waiting_screen.dart';
import 'screens/auth/role_selection_screen.dart';
import 'screens/auth/lawyer_registration_screen.dart';
import 'screens/auth/counsellor_registration_screen.dart';
import 'screens/auth/retired_judge_registration_screen.dart';
import 'screens/home_screen.dart';
import 'screens/ai_match_screen.dart';
import 'utils/professional_state.dart';
import 'screens/alimony_calculator_screen.dart';
import 'screens/alimony_tracker_screen.dart';
import 'screens/voice_to_text_screen.dart';
import 'screens/doc_generator_screen.dart';
import 'screens/my_cases_screen.dart';
import 'screens/my_connections_screen.dart';
import 'screens/direct_message_screen.dart';
import 'screens/child_custody/child_custody_hub.dart';
import 'screens/child_custody/parenting_plan_screen.dart';
import 'screens/child_custody/child_profile_screen.dart';
import 'screens/child_custody/visitation_calendar_screen.dart';
import 'screens/child_custody/secure_communication_screen.dart';
import 'screens/child_custody/compliance_safety_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/community_screen.dart';
import 'screens/user_detail_screen.dart';
import 'screens/wallet_screen.dart'; 
import 'screens/legal_library_screen.dart';
import 'screens/auth/advisor_registration_screen.dart';
import 'screens/admin_dashboard_screen.dart';
import 'screens/notification_screen.dart';
import 'screens/evidence_vault_screen.dart';
import 'screens/family_dispute_solution_screen.dart';
import 'screens/client_discovery_screen.dart';
import 'screens/advisors_tab_router.dart';
import 'models/user_profile.dart';
import 'services/google_drive_service.dart';
import 'services/ecourts_service.dart';

// Shared AuthService instance
final authService = AuthService();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Must be registered before runApp so the OS can wake the app for background messages
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await ConfigService.init();
  LocalAIService().warmup().catchError((_) {});

  runApp(const LexAniApp());
}

class LexAniApp extends StatelessWidget {
  const LexAniApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authService),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        Provider(create: (_) => FirestoreService()),
        Provider(create: (ctx) {
          final service = GeminiService();
          service.init(ConfigService.geminiApiKey);
          // Keep quota tracker in sync with logged-in user
          authService.authStateChanges.listen((user) {
            service.currentUserId = user?.uid;
          });
          return service;
        }),
        Provider(create: (_) => LocalAIService()),
        Provider(create: (_) => GoogleDriveService()),
        Provider(create: (_) => EcourtsService()),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, languageProvider, child) {
          return MaterialApp.router(
            title: 'LexAni',
            routerConfig: _router, // Assuming _router is the navigationRouter
            debugShowCheckedModeBanner: false,
            locale: languageProvider.locale,
            supportedLocales: const [
              Locale('en'),
              Locale('hi'),
            ],
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E293B)),
              fontFamily: 'Inter',
            ),
          );
        },
      ),
    );
  }
}

// 2. Configure GoRouter with refreshListenable
final _router = GoRouter(
  initialLocation: '/home',
  refreshListenable: authService,
  routes: [
    GoRoute(
      path: '/',
      redirect: (context, state) => '/home',
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) => const NoTransitionPage(child: LoginScreen()),
    ),
    GoRoute(
      path: '/role-select',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: RoleSelectionScreen()),
    ),
    GoRoute(
      path: '/signup',
      pageBuilder: (context, state) {
        final role = state.extra as String? ?? 'litigant';
        return NoTransitionPage(child: SignUpScreen(userRole: role));
      },
    ),
    GoRoute(
      path: '/verify-email',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: VerificationWaitingScreen()),
    ),
    GoRoute(
      path: '/lawyer-registration',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: LawyerRegistrationScreen()),
    ),
    GoRoute(
      path: '/counsellor-registration',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: CounsellorRegistrationScreen()),
    ),
    GoRoute(
      path: '/retired-judge-registration',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: RetiredJudgeRegistrationScreen()),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return ScaffoldWithNavBar(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              pageBuilder: (context, state) => const NoTransitionPage(child: HomeScreen()),
              routes: [
                GoRoute(path: 'ai-match', pageBuilder: (context, state) => const NoTransitionPage(child: AiMatchScreen())),
                GoRoute(path: 'calculator', pageBuilder: (context, state) => const NoTransitionPage(child: AlimonyCalculatorScreen())),
                GoRoute(path: 'tracker', pageBuilder: (context, state) => const NoTransitionPage(child: AlimonyTrackerScreen())),
                GoRoute(path: 'generator', pageBuilder: (context, state) => const NoTransitionPage(child: DocGeneratorScreen())),
                GoRoute(path: 'transcriber', pageBuilder: (context, state) => const NoTransitionPage(child: VoiceToTextScreen())),
                GoRoute(path: 'vault', pageBuilder: (context, state) => const NoTransitionPage(child: EvidenceVaultScreen())),
                GoRoute(path: 'wallet', pageBuilder: (context, state) => const NoTransitionPage(child: WalletScreen())),
                GoRoute(path: 'library', pageBuilder: (context, state) => const NoTransitionPage(child: LegalLibraryScreen())),
                GoRoute(path: 'register-advisor', pageBuilder: (context, state) => const NoTransitionPage(child: AdvisorRegistrationScreen())),
                GoRoute(path: 'family-solution', pageBuilder: (context, state) => const NoTransitionPage(child: FamilyDisputeSolutionScreen())),
                GoRoute(path: 'client-discovery', pageBuilder: (context, state) => const NoTransitionPage(child: ClientDiscoveryScreen())),
                GoRoute(
                  path: 'custody',
                  pageBuilder: (context, state) => const NoTransitionPage(child: ChildCustodyHubScreen()),
                  routes: [
                    GoRoute(
                      path: 'plan-builder',
                      pageBuilder: (context, state) => const NoTransitionPage(child: ParentingPlanScreen()),
                    ),
                    GoRoute(
                      path: 'child-profile',
                      pageBuilder: (context, state) => const NoTransitionPage(child: ChildProfileScreen()),
                    ),
                    GoRoute(
                      path: 'calendar',
                      pageBuilder: (context, state) => const NoTransitionPage(child: VisitationCalendarScreen()),
                    ),
                    GoRoute(
                      path: 'secure-comm',
                      pageBuilder: (context, state) => const NoTransitionPage(child: SecureCommunicationScreen()),
                    ),
                    GoRoute(
                      path: 'compliance',
                      pageBuilder: (context, state) => const NoTransitionPage(child: ComplianceSafetyScreen()),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/my-cases', pageBuilder: (context, state) => const NoTransitionPage(child: MyCasesScreen()))],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/connections',
              pageBuilder: (context, state) => const NoTransitionPage(child: MyConnectionsScreen()),
              routes: [
                GoRoute(
                  path: 'chat',
                  pageBuilder: (context, state) {
                    final extra = state.extra as Map<String, dynamic>;
                    return NoTransitionPage(
                      child: DirectMessageScreen(
                        chatId: extra['chatId'] as String,
                        otherUid: extra['otherUid'] as String,
                        otherName: extra['otherName'] as String,
                        otherPhotoUrl: extra['otherPhotoUrl'] as String?,
                        otherRole: extra['otherRole'] as String? ?? '',
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/advisors', pageBuilder: (context, state) => const NoTransitionPage(child: AdvisorsTabRouter()))],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/community', 
              pageBuilder: (context, state) => const NoTransitionPage(child: CommunityScreen()),
              routes: [
                GoRoute(
                  path: 'user/:uid',
                  pageBuilder: (context, state) => NoTransitionPage(child: UserDetailScreen(userId: state.pathParameters['uid']!)),
                ),
              ],
            )
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/profile', pageBuilder: (context, state) => const NoTransitionPage(child: ProfileScreen()))],
        ),
      ],
    ),
    GoRoute(
      path: '/admin',
      pageBuilder: (context, state) => const NoTransitionPage(child: AdminDashboardScreen()),
    ),
    GoRoute(
      path: '/notifications',
      pageBuilder: (context, state) => const NoTransitionPage(child: NotificationScreen()),
    ),
  ],
  redirect: (context, state) {
    final isLoggedIn = authService.currentUser != null;
    final isVerified = authService.isEmailVerified;
    final path = state.uri.path;

    if (!isLoggedIn) {
      if (path == '/login' || path == '/signup' || path == '/role-select') {
        return null;
      }
      return '/login';
    }

    if (isLoggedIn && !isVerified) {
      // Allow the credential-submission screens and the verify-email screen
      // before email verification so professionals can complete their
      // documents in one session.
      const allowedUnverified = {
        '/verify-email',
        '/lawyer-registration',
        '/counsellor-registration',
        '/retired-judge-registration',
      };
      if (allowedUnverified.contains(path)) return null;
      return '/verify-email';
    }

    if (isLoggedIn && isVerified) {
      if (path == '/login' ||
          path == '/signup' ||
          path == '/role-select' ||
          path == '/verify-email') {
        return '/home';
      }
    }

    if (path == '/admin') {
      final email = authService.currentUser?.email ?? '';
      if (!AppConstants.adminEmails.contains(email)) {
        return '/home';
      }
    }

    return null;
  },
);

class ScaffoldWithNavBar extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const ScaffoldWithNavBar({
    required this.navigationShell,
    Key? key,
  }) : super(key: key ?? const ValueKey<String>('ScaffoldWithNavBar'));

  @override
  State<ScaffoldWithNavBar> createState() => _ScaffoldWithNavBarState();
}

class _ScaffoldWithNavBarState extends State<ScaffoldWithNavBar> {
  Stream<UserProfile?>? _profileStream;
  String? _streamedUserId;
  bool _fcmInitDone = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthService>();
    final firestore = context.read<FirestoreService>();
    final uid = auth.currentUserId;
    // Re-create the stream whenever the logged-in user changes so a different
    // user logging in after logout doesn't see stale profile data.
    if (uid != null && uid != _streamedUserId) {
      _streamedUserId = uid;
      _profileStream = firestore.streamUserProfile(uid);
      _fcmInitDone = false;
      _initFcm(uid, firestore);
    }
  }

  Future<void> _initFcm(String userId, FirestoreService firestore) async {
    if (_fcmInitDone) return;
    _fcmInitDone = true;

    await NotificationService.init(userId: userId, firestore: firestore);
    await NotificationService.setupNavigationHandlers((route) async {
      if (mounted) _router.go(route);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserProfile?>(
      stream: _profileStream ?? const Stream.empty(),
      builder: (context, snap) {
        final isProfessional = snap.data?.isProfessional ?? false;

        return Scaffold(
          body: widget.navigationShell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: widget.navigationShell.currentIndex,
            onDestinationSelected: (index) =>
                widget.navigationShell.goBranch(index),
            destinations: [
              NavigationDestination(
                label: AppLocalizations.of(context)?.translate('home') ?? 'Home',
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home),
              ),
              NavigationDestination(
                label: AppLocalizations.of(context)?.translate('my_cases') ?? 'My Cases',
                icon: const Icon(LucideIcons.briefcase),
                selectedIcon: const Icon(Icons.work),
              ),
              NavigationDestination(
                label: 'Connections',
                icon: const Icon(Icons.people_alt_outlined),
                selectedIcon: const Icon(Icons.people_alt),
              ),
              NavigationDestination(
                label: isProfessional
                    ? 'Clients'
                    : (AppLocalizations.of(context)?.translate('advisors') ?? 'Advisors'),
                icon: Icon(isProfessional ? LucideIcons.searchCheck : LucideIcons.users),
                selectedIcon: Icon(isProfessional ? LucideIcons.searchCheck : LucideIcons.users),
              ),
              NavigationDestination(
                label: AppLocalizations.of(context)?.translate('community') ?? 'Community',
                icon: const Icon(Icons.people_outline),
                selectedIcon: const Icon(Icons.people),
              ),
              NavigationDestination(
                label: AppLocalizations.of(context)?.translate('profile') ?? 'Profile',
                icon: const Icon(Icons.person_outline),
                selectedIcon: const Icon(Icons.person),
              ),
            ],
          ),
        );
      },
    );
  }
}
