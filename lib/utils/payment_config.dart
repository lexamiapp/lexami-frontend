import '../services/config_service.dart';

class PaymentConfig {
  // Key is fetched from Firebase Remote Config at runtime.
  // Default (in-APK fallback): rzp_test_...
  // To go live: set razorpay_key = rzp_live_... in Firebase Console → Remote Config.
  // No APK rebuild required.
  static String get razorpayKey => ConfigService.razorpayKey;

  static const String businessName   = 'Itrosim';
  static const String appDisplayName = 'LexAni';

  // ── Subscription pricing (INR) ──────────────────────────────
  static const int premiumMonthlyAmount = 199;   // ₹199 / month
  static const int premiumYearlyAmount  = 1499;  // ₹1,499 / year (save 37%)

  // ── Wallet / pay-per-use pricing (INR) ──────────────────────
  static const double contactRevealPrice    = 19.0; // ₹19 — unlock contact
  static const int    contactRevealPriceInt = 19;   // for const string interpolation
  static const double sessionBookingPrice   = 200.0; // ₹200 — base consultation fee
  static const double aiQueryPrice          = 5.0;   // ₹5 — single AI query (non-premium)

  // ── Settlement bank account ──────────────────────────────────
  // Configured in Razorpay Dashboard → Settings → Bank Account.
  // Bank: Bank of Baroda | Branch: Rudrapur (ADARSH NAGAR CHAURAHA)
  // A/C No: 55202000000221 | State: Uttar Pradesh
  // Do NOT expose raw account numbers anywhere in client-side code.
}
