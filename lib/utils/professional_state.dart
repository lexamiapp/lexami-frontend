import 'package:flutter/material.dart';
import '../models/user_profile.dart';

enum ProfessionalState {
  litigant,
  unsubmitted,    // signed up as professional, credentials not yet submitted
  pending,        // credentials submitted, waiting for admin approval (State 1)
  verifiedFree,   // admin approved, free tier (State 2)
  verifiedPremium // admin approved, premium tier (State 3)
}

extension UserProfileProfessionalExtension on UserProfile {
  ProfessionalState get professionalState {
    if (userRole == 'litigant') return ProfessionalState.litigant;
    if (!isAdvisor) return ProfessionalState.unsubmitted;
    if (!isVerifiedAdvisor) return ProfessionalState.pending;
    if (isPremium) return ProfessionalState.verifiedPremium;
    return ProfessionalState.verifiedFree;
  }

  String get roleDisplayName {
    switch (userRole) {
      case 'lawyer': return 'Lawyer';
      case 'counsellor': return 'Counsellor';
      case 'retired_judge': return 'Retired Judge';
      default: return 'Member';
    }
  }

  String get credentialRoute {
    switch (userRole) {
      case 'lawyer': return '/lawyer-registration';
      case 'counsellor': return '/counsellor-registration';
      case 'retired_judge': return '/retired-judge-registration';
      default: return '/home';
    }
  }

  Color get roleAccentColor {
    switch (userRole) {
      case 'lawyer': return const Color(0xFF1E293B);
      case 'counsellor': return const Color(0xFF059669);
      case 'retired_judge': return const Color(0xFFD97706);
      default: return const Color(0xFF3B82F6);
    }
  }

  bool get canAccessConsultations =>
      professionalState == ProfessionalState.verifiedFree ||
      professionalState == ProfessionalState.verifiedPremium;

  bool get isPremiumUser => professionalState == ProfessionalState.verifiedPremium;

  bool get isProfessional => userRole != 'litigant';
}
