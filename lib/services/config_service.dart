import 'package:firebase_remote_config/firebase_remote_config.dart';

/// Fetches runtime configuration from Firebase Remote Config.
///
/// Remote Config parameters to set in Firebase Console
/// (Project → Remote Config → Add parameter):
///   - gemini_api_key   (String)  — Gemini API key (AI features)
///   - razorpay_key     (String)  — rzp_test_... during dev, rzp_live_... on launch
///   - daily_ai_quota   (Int)     — max AI calls per user per day (default 10)
///   - beta_mode        (Bool)    — true during beta, shows beta banner
///   - backend_url      (String)  — Node.js backend URL
class ConfigService {
  static final _rc = FirebaseRemoteConfig.instance;

  // In-APK fallback defaults — used only if Remote Config fetch fails.
  // Swap razorpay_key to rzp_live_... in Firebase Console when going live —
  // no new APK build required.
  // All secrets come from Firebase Remote Config — nothing sensitive here.
  // Before first run, set these in Firebase Console → Remote Config:
  //   gemini_api_key, razorpay_key, daily_ai_quota, beta_mode, backend_url
  static const _defaults = <String, dynamic>{
    'gemini_api_key': '',
    'razorpay_key':   '',
    'daily_ai_quota': 10,
    'beta_mode':      true,
    'backend_url':    'https://lexami-backend-d3t5.onrender.com',
  };

  static Future<void> init() async {
    try {
      await _rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: const Duration(minutes: 30),
      ));
      await _rc.setDefaults(_defaults);
      await _rc.fetchAndActivate();
    } catch (_) {
      // Remote Config is optional — app works with in-APK defaults
    }
  }

  static String get geminiApiKey => _rc.getString('gemini_api_key');
  static String get razorpayKey  => _rc.getString('razorpay_key');
  static int    get dailyAiQuota => _rc.getInt('daily_ai_quota');
  static bool   get betaMode     => _rc.getBool('beta_mode');
  static String get backendUrl   => _rc.getString('backend_url');
}
