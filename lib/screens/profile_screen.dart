import 'dart:io' as io;
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import '../widgets/app_drawer.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../models/user_profile.dart';
import '../utils/app_localizations.dart';
import '../utils/payment_config.dart';
import '../utils/professional_state.dart';
import '../widgets/discoverability_terms_sheet.dart';
import '../providers/language_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditing = false;
  UserProfile? _profile;
  bool _isLoading = true;
  bool _isUploading = false;

  // Consultation availability (advisors only)
  bool _advisorIsOnline = false;
  double _advisorPricePerMin = 0.0;
  bool _isSavingAvailability = false;
  final TextEditingController _rateController = TextEditingController();
  
  // Controllers for editing
  late TextEditingController _nameController;
  late TextEditingController _mobileController;
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _aliasController;
  late TextEditingController _occupationController;
  late TextEditingController _incomeController;
  late TextEditingController _permanentAddressController;
  late TextEditingController _childrenController;
  late TextEditingController _fatherNameController;
  late TextEditingController _motherNameController;
  late TextEditingController _spouseNameController;
  DateTime? _marriageDate;
  bool _useAlias = false;

  // Premium payment
  late Razorpay _razorpay;
  bool _isPremiumProcessing = false;

  @override
  void initState() {
    super.initState();
    // Initialize with empty strings so dispose() is always safe even if
    // _loadProfile() completes after the widget is unmounted.
    _nameController = TextEditingController();
    _mobileController = TextEditingController();
    _addressController = TextEditingController();
    _cityController = TextEditingController();
    _stateController = TextEditingController();
    _aliasController = TextEditingController();
    _occupationController = TextEditingController();
    _incomeController = TextEditingController();
    _permanentAddressController = TextEditingController();
    _childrenController = TextEditingController();
    _fatherNameController = TextEditingController();
    _motherNameController = TextEditingController();
    _spouseNameController = TextEditingController();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPremiumPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPremiumPaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET,
        (ExternalWalletResponse r) { if (mounted) setState(() => _isPremiumProcessing = false); });
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _aliasController.dispose();
    _occupationController.dispose();
    _incomeController.dispose();
    _permanentAddressController.dispose();
    _childrenController.dispose();
    _fatherNameController.dispose();
    _motherNameController.dispose();
    _spouseNameController.dispose();
    _rateController.dispose();
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final firestoreService = Provider.of<FirestoreService>(context, listen: false);
    final uid = authService.currentUserId;

    if (uid == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final profile = await firestoreService.getUserProfile(uid);
      if (!mounted) return;
      if (profile != null) {
        setState(() {
          _profile = profile;
          _initControllers(profile);
        });
        if (profile.canAccessConsultations) {
          final advisor = await firestoreService.getAdvisorProfile(uid);
          if (mounted && advisor != null) {
            setState(() {
              _advisorIsOnline = advisor.isOnline;
              _advisorPricePerMin = advisor.pricePerMin;
              _rateController.text = advisor.pricePerMin > 0 ? advisor.pricePerMin.toInt().toString() : '';
            });
          }
        }
      } else {
        final newProfile = UserProfile(
          uid: uid,
          fullName: 'New User',
          email: authService.currentUser?.email ?? '',
          mobile: '',
          gender: 'Not Specified',
          fatherName: '',
          motherName: '',
          maritalStatus: 'Single',
          roleInFamily: 'Head of Family',
          currentAddress: '',
          city: '',
          state: '',
          country: 'India',
          disputeNature: 'Other',
          relationshipWithOtherParty: '',
          consentTrue: true,
        );
        setState(() {
          _profile = newProfile;
          _initControllers(newProfile);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load profile: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _initControllers(UserProfile profile) {
    _nameController.text = profile.fullName;
    _mobileController.text = profile.mobile;
    _addressController.text = profile.currentAddress;
    _cityController.text = profile.city;
    _stateController.text = profile.state;
    _aliasController.text = profile.communityAlias ?? '';
    _occupationController.text = profile.occupation ?? '';
    _incomeController.text = profile.annualIncome?.toString() ?? '';
    _permanentAddressController.text = profile.permanentAddress ?? '';
    _childrenController.text = profile.childrenCount.toString();
    _fatherNameController.text = profile.fatherName;
    _motherNameController.text = profile.motherName;
    _spouseNameController.text = profile.spouseName ?? '';
    _marriageDate = profile.marriageDate;
    _useAlias = profile.useAliasInCommunity;
  }

  Future<void> _saveProfile() async {
    if (_profile == null) return;

    final firestoreService = Provider.of<FirestoreService>(context, listen: false);
    
    final updatedProfile = UserProfile(
      uid: _profile!.uid,
      fullName: _nameController.text,
      email: _profile!.email,
      photoUrl: _profile!.photoUrl,
      mobile: _mobileController.text,
      gender: _profile!.gender,
      fatherName: _fatherNameController.text,
      motherName: _motherNameController.text,
      maritalStatus: _profile!.maritalStatus,
      spouseName: _spouseNameController.text.isNotEmpty ? _spouseNameController.text : null,
      roleInFamily: _profile!.roleInFamily,
      currentAddress: _addressController.text,
      city: _cityController.text,
      state: _stateController.text,
      country: _profile!.country,
      disputeNature: _profile!.disputeNature,
      relationshipWithOtherParty: _profile!.relationshipWithOtherParty,
      consentTrue: _profile!.consentTrue,
      isProfileComplete: true,
      communityAlias: _aliasController.text,
      useAliasInCommunity: _useAlias,
      isAdvisor: _profile!.isAdvisor,
      isVerifiedAdvisor: _profile!.isVerifiedAdvisor,
      isProfileLive: _profile!.isProfileLive,
      followedChannels: _profile!.followedChannels,
      followedUsers: _profile!.followedUsers,
      walletBalance: _profile!.walletBalance,
      userRole: _profile!.userRole,
      advisorApplicationStatus: _profile!.advisorApplicationStatus,
      isPremium: _profile!.isPremium,
      isDiscoverable: _profile!.isDiscoverable,
      discoveryTermsAccepted: _profile!.discoveryTermsAccepted,
      discoveryTermsAcceptedAt: _profile!.discoveryTermsAcceptedAt,
      fcmToken: _profile!.fcmToken,
      occupation: _occupationController.text,
      annualIncome: double.tryParse(_incomeController.text),
      marriageDate: _marriageDate,
      childrenCount: int.tryParse(_childrenController.text) ?? 0,
      permanentAddress: _permanentAddressController.text,
    );

    setState(() => _isLoading = true);
    await firestoreService.createUserProfile(updatedProfile);
    setState(() {
      _profile = updatedProfile;
      _isLoading = false;
      _isEditing = false;
    });
  }

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    
    if (image == null || _profile == null) return;

    final bytes = await image.readAsBytes();
    final sizeInBytes = bytes.length;
    const minSize = 10 * 1024;       // 10 KB
    const maxSize = 5 * 1024 * 1024; // 5 MB

    if (sizeInBytes < minSize) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image is too small. Minimum size is 10 KB.')),
      );
      return;
    }
    if (sizeInBytes > maxSize) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Image is too large. Maximum size is 5 MB.')),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final firestoreService = Provider.of<FirestoreService>(context, listen: false);
      final downloadUrl = await firestoreService.uploadProfilePicture(
        _profile!.uid, 
        io.File(image.path), // Still pass File for mobile, but it's ignored on web
        bytes: bytes,
      );
      
      setState(() {
        _profile = UserProfile.fromMap({
          ..._profile!.toMap(),
          'photoUrl': downloadUrl,
        }, _profile!.uid);
        _isUploading = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated successfully!')),
      );
    } catch (e) {
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed: $e. Please check if Firebase Storage is enabled.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_profile == null) return const Scaffold(body: Center(child: Text('User not found')));

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(LucideIcons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(AppLocalizations.of(context)?.translate('profile') ?? 'Your Profile', style: const TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: () {
                if (_isEditing) {
                  _saveProfile();
                } else {
                  setState(() => _isEditing = true);
                }
              },
              icon: Icon(_isEditing ? LucideIcons.save : LucideIcons.edit3, size: 16),
              label: Text(_isEditing ? 'Save Profile' : 'Edit Details'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isEditing ? const Color(0xFF1EA362) : Colors.blueGrey.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: 1),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _buildIdentityCard(),
            if (_profile!.isProfessional) ...[
              const SizedBox(height: 24),
              _buildProfessionalStatusCard(),
            ],
            if (_profile!.canAccessConsultations) ...[
              const SizedBox(height: 16),
              _buildConsultationCard(),
            ],
            if (_profile!.professionalState == ProfessionalState.verifiedFree) ...[
              const SizedBox(height: 16),
              _buildPremiumPlanCard(),
            ],
            if (!_profile!.isProfessional) ...[
              const SizedBox(height: 24),
              _buildLitigantPlanCard(),
              const SizedBox(height: 16),
              _buildDiscoverabilityCard(),
              const SizedBox(height: 16),
              _buildIncomingRequestsCard(),
            ],
            const SizedBox(height: 24),
            _buildWalletCard(),
            const SizedBox(height: 24),
            _buildLanguageCard(),
            const SizedBox(height: 24),
            _buildCommunityPrivacyCard(),
            const SizedBox(height: 24),
            _buildDetailedInfo(),
          ],
        ),
      ),
    );
  }

  Widget _buildIdentityCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(color: Colors.grey.shade50, blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: _pickAndUploadImage,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    shape: BoxShape.circle,
                    image: _profile!.photoUrl != null 
                        ? DecorationImage(image: NetworkImage(_profile!.photoUrl!), fit: BoxFit.cover)
                        : null,
                  ),
                  child: _profile!.photoUrl == null 
                      ? Center(
                          child: Text(
                            _profile!.fullName.isNotEmpty ? _profile!.fullName[0] : 'U',
                            style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.blue.shade600),
                          ),
                        )
                      : null,
                ),
              ),
              if (_isUploading)
                const Positioned.fill(
                  child: Center(child: CircularProgressIndicator()),
                ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _pickAndUploadImage,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1EA362),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: Icon(_isUploading ? Icons.sync : LucideIcons.camera, size: 12, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _isEditing 
            ? TextField(
                controller: _nameController,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900),
                decoration: const InputDecoration(border: InputBorder.none, hintText: 'Full Name'),
              )
            : Text(
                _profile!.fullName,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900),
              ),
          const SizedBox(height: 4),
          if (_profile!.isProfessional)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _profile!.roleAccentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _profile!.roleAccentColor.withOpacity(0.3)),
              ),
              child: Text(
                _profile!.roleDisplayName.toUpperCase(),
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: _profile!.roleAccentColor, letterSpacing: 1),
              ),
            )
          else
            Text(
              _profile!.maritalStatus.toUpperCase(),
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey.shade400, letterSpacing: 1),
            ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 24),
          _buildContactRow(LucideIcons.mail, _profile!.email),
          const SizedBox(height: 12),
          _isEditing 
            ? _buildContactEditRow(LucideIcons.phone, _mobileController)
            : _buildContactRow(LucideIcons.phone, _profile!.mobile.isNotEmpty ? _profile!.mobile : 'No Mobile'),
          const SizedBox(height: 12),
          _buildContactRow(LucideIcons.calendar, _profile!.dob?.toLocal().toString().split(' ')[0] ?? 'DOB not set'),
          const SizedBox(height: 24),
          _buildVerificationBanner(),
        ],
      ),
    );
  }

  Widget _buildContactRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade400),
        const SizedBox(width: 12),
        Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildContactEditRow(IconData icon, TextEditingController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade400),
        const SizedBox(width: 12),
        SizedBox(
          width: 150,
          child: TextField(
            controller: controller,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
            decoration: const InputDecoration(isDense: true, border: InputBorder.none),
          ),
        ),
      ],
    );
  }

  Widget _buildDetailedInfo() {
    final isProfessional = _profile!.isProfessional;
    return Column(
      children: [
        if (!isProfessional) ...[
          _buildSectionCard(
            'Family Relations',
            LucideIcons.users,
            Colors.blue,
            [
              _buildEditField('Father\'s Name', _fatherNameController),
              _buildEditField('Mother\'s Name', _motherNameController),
              _buildEditField('Spouse Name', _spouseNameController),
            ],
          ),
          const SizedBox(height: 16),
        ],
        _buildSectionCard(
          'Address Details',
          LucideIcons.mapPin,
          Colors.amber,
          [
            _buildEditField('Current Address', _addressController),
            _buildEditField('City', _cityController),
            _buildEditField('State', _stateController),
          ],
        ),
        if (!isProfessional) ...[
          const SizedBox(height: 16),
          _buildSectionCard(
            'Dispute Context',
            LucideIcons.scale,
            Colors.purple,
            [
              _buildField('Nature of Dispute', _profile!.disputeNature),
              _buildField('Relation with Opponent', _profile!.relationshipWithOtherParty),
            ],
          ),
        ],
        const SizedBox(height: 16),
        _buildSectionCard(
          'Personal & Financial Profile',
          LucideIcons.landmark,
          const Color(0xFF1EA362),
          [
            _buildEditField('Occupation', _occupationController),
            _buildEditField('Annual Income (₹)', _incomeController),
            _buildEditField('Permanent Address', _permanentAddressController),
            if (!isProfessional) ...[
              _buildEditField('Number of Children', _childrenController),
              _buildDatePickerField('Marriage Date', _marriageDate, (date) => setState(() => _marriageDate = date)),
            ],
          ],
        ),
        const SizedBox(height: 32),
        _buildDeleteAccountButton(),
      ],
    );
  }

  Widget _buildLitigantPlanCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                child: Icon(LucideIcons.layoutDashboard, size: 16, color: Colors.blue.shade600),
              ),
              const SizedBox(width: 12),
              Text('YOUR PLAN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900, letterSpacing: 1)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20)),
                child: const Text('FREE', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blueGrey)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildLitigantLimit(LucideIcons.brainCircuit, 'AI Analyses', '3 per day'),
          _buildLitigantLimit(LucideIcons.briefcase, 'Active Cases', 'Up to 5'),
          _buildLitigantLimit(LucideIcons.folderLock, 'Vault Storage', '500 MB'),
          _buildLitigantLimit(LucideIcons.users, 'Advisor Matching', 'Browse only'),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isPremiumProcessing ? null : _showPlanPickerSheet,
              icon: _isPremiumProcessing
                  ? const SizedBox(width: 15, height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(LucideIcons.star, size: 15),
              label: const Text('Upgrade to Premium'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLitigantLimit(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.grey.shade400),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
          Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade500)),
        ],
      ),
    );
  }

  Widget _buildDiscoverabilityCard() {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final auth = Provider.of<AuthService>(context, listen: false);
    final isDiscoverable = _profile!.isDiscoverable;
    final termsAccepted = _profile!.discoveryTermsAccepted;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.search, size: 15, color: Colors.blueGrey.shade700),
              const SizedBox(width: 8),
              const Text('DISCOVERABILITY',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF1E293B), letterSpacing: 0.5)),
              const Spacer(),
              Switch(
                value: isDiscoverable,
                activeColor: const Color(0xFF1E293B),
                onChanged: (val) async {
                  if (val && !termsAccepted) {
                    DiscoverabilityTermsSheet.show(context, onAccept: () async {
                      await firestore.acceptDiscoveryTermsAndEnable(auth.currentUserId!);
                      _loadProfile();
                    });
                  } else {
                    await firestore.setDiscoverable(auth.currentUserId!, val);
                    _loadProfile();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isDiscoverable
                ? 'Verified lawyers can currently find your anonymised profile.'
                : 'Enable to let verified lawyers find you and send connection requests.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.4),
          ),
          if (isDiscoverable) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.shieldCheck, size: 13, color: Colors.green.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your name and contact are hidden. Only city, dispute type, and marital status are visible.',
                      style: TextStyle(fontSize: 11, color: Colors.green.shade800, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildIncomingRequestsCard() {
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final auth = Provider.of<AuthService>(context, listen: false);

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: firestore.streamConnectionRequests(auth.currentUserId!),
      builder: (context, snap) {
        final requests = snap.data ?? [];
        if (requests.isEmpty) return const SizedBox.shrink();

        final pending = requests.where((r) => r['status'] == 'pending').toList();
        final others = requests.where((r) => r['status'] != 'pending').toList();

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.grey.shade100),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.bell, size: 15, color: Colors.blueGrey.shade700),
                  const SizedBox(width: 8),
                  const Text('CONNECTION REQUESTS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF1E293B), letterSpacing: 0.5)),
                  if (pending.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.red, borderRadius: BorderRadius.circular(10)),
                      child: Text('${pending.length}',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              ...pending.map((r) => _buildRequestTile(r, firestore, isPending: true)),
              if (others.isNotEmpty) ...[
                if (pending.isNotEmpty) const Divider(height: 20),
                Text('PREVIOUS',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.grey.shade400, letterSpacing: 0.8)),
                const SizedBox(height: 8),
                ...others.take(3).map((r) => _buildRequestTile(r, firestore, isPending: false)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildRequestTile(Map<String, dynamic> req, FirestoreService firestore, {required bool isPending}) {
    final role = (req['fromRole'] as String? ?? 'lawyer')
        .replaceAll('_', ' ')
        .split(' ')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
    final status = req['status'] as String? ?? 'pending';

    Color statusColor = Colors.orange;
    if (status == 'accepted') statusColor = Colors.green;
    if (status == 'rejected') statusColor = Colors.grey;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isPending ? Colors.blue.shade50 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(LucideIcons.userCheck, size: 14, color: Colors.blueGrey.shade700),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(req['fromName'] ?? 'A professional',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                    Text(role,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8)),
                child: Text(status.toUpperCase(),
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: statusColor)),
              ),
            ],
          ),
          if (isPending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      await firestore.respondToConnectionRequest(req['id'], false);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.grey,
                      side: BorderSide(color: Colors.grey.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Decline', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      await firestore.respondToConnectionRequest(req['id'], true);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Accept', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVerificationBanner() {
    if (!_profile!.isProfessional) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(LucideIcons.checkCircle2, size: 16, color: Colors.blue.shade600),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('VERIFICATION STATUS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blue.shade800)),
                  const SizedBox(height: 4),
                  Text('Your profile is 100% verified via Aadhaar e-KYC.', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.blue.shade600)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final state = _profile!.professionalState;
    Color bg; Color fg; IconData icon; String label; String detail;

    switch (state) {
      case ProfessionalState.unsubmitted:
        bg = Colors.amber.shade50; fg = Colors.amber.shade800;
        icon = LucideIcons.alertTriangle; label = 'CREDENTIALS REQUIRED';
        detail = 'Submit your credential form to activate your professional profile.';
        break;
      case ProfessionalState.pending:
        bg = Colors.blue.shade50; fg = Colors.blue.shade700;
        icon = LucideIcons.clock; label = 'UNDER REVIEW';
        detail = 'Your application is being reviewed. This usually takes 2–3 business days.';
        break;
      case ProfessionalState.verifiedFree:
        bg = Colors.green.shade50; fg = Colors.green.shade700;
        icon = LucideIcons.badgeCheck; label = 'VERIFIED PROFESSIONAL';
        detail = 'Your profile is live and visible to clients. Upgrade to Premium for priority features.';
        break;
      case ProfessionalState.verifiedPremium:
        bg = const Color(0xFFFFF8E1); fg = const Color(0xFFD97706);
        icon = LucideIcons.star; label = 'PREMIUM PROFESSIONAL';
        detail = 'You have full access to all premium features and priority listing.';
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: fg)),
                const SizedBox(height: 4),
                Text(detail, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: fg.withOpacity(0.8))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalStatusCard() {
    final state = _profile!.professionalState;
    final accent = _profile!.roleAccentColor;
    final role = _profile!.roleDisplayName;

    if (state == ProfessionalState.unsubmitted) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.amber.shade50,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.amber.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(10)),
                  child: Icon(LucideIcons.fileWarning, size: 18, color: Colors.amber.shade700),
                ),
                const SizedBox(width: 12),
                Text('COMPLETE YOUR APPLICATION', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.amber.shade800, letterSpacing: 0.5)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'You registered as a $role but haven\'t submitted your credential documents yet. Your profile is inactive until you complete the application.',
              style: TextStyle(fontSize: 13, color: Colors.amber.shade800, height: 1.5),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => context.go(_profile!.credentialRoute),
                icon: const Icon(LucideIcons.fileText, size: 16),
                label: Text('Submit $role Credentials'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (state == ProfessionalState.pending) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.blue.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.blue.shade100, borderRadius: BorderRadius.circular(10)),
                  child: Icon(LucideIcons.hourglass, size: 18, color: Colors.blue.shade700),
                ),
                const SizedBox(width: 12),
                Text('APPLICATION UNDER REVIEW', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blue.shade800, letterSpacing: 0.5)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Your $role credential application has been submitted and is being reviewed by our verification team. This typically takes 2–3 business days.',
              style: TextStyle(fontSize: 13, color: Colors.blue.shade800, height: 1.5),
            ),
            const SizedBox(height: 16),
            _buildStatusStep('Documents Submitted', true),
            _buildStatusStep('Admin Review', false),
            _buildStatusStep('Profile Activated', false),
          ],
        ),
      );
    }

    if (state == ProfessionalState.verifiedFree || state == ProfessionalState.verifiedPremium) {
      final isPrem = state == ProfessionalState.verifiedPremium;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isPrem ? const Color(0xFFFFF8E1) : Colors.green.shade50,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isPrem ? const Color(0xFFD97706) : Colors.green.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isPrem ? const Color(0xFFD97706).withOpacity(0.15) : Colors.green.shade100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(isPrem ? LucideIcons.star : LucideIcons.badgeCheck, size: 18,
                    color: isPrem ? const Color(0xFFD97706) : Colors.green.shade700),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isPrem ? 'PREMIUM $role'.toUpperCase() : 'VERIFIED $role'.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 0.5,
                      color: isPrem ? const Color(0xFFD97706) : Colors.green.shade800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isPrem ? const Color(0xFFD97706) : Colors.green.shade700,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(isPrem ? 'PREMIUM' : 'FREE', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              isPrem
                  ? 'You have full premium access. Your profile is listed with priority in advisor search.'
                  : 'Your profile is live and visible to clients. Upgrade to Premium for priority listing and advanced features.',
              style: TextStyle(
                fontSize: 13, height: 1.5,
                color: isPrem ? const Color(0xFF92400E) : Colors.green.shade800,
              ),
            ),
            const SizedBox(height: 16),
            _buildFeatureRow(isPrem, 'Profile visible to clients'),
            _buildFeatureRow(isPrem, 'Accept consultations & calls'),
            _buildFeatureRow(isPrem, 'Community & case tools'),
            _buildFeatureRow(true, isPrem ? 'Priority listing in search' : 'Priority listing in search', locked: !isPrem),
            _buildFeatureRow(true, isPrem ? 'Premium badge & analytics' : 'Premium badge & analytics', locked: !isPrem),
            if (!isPrem) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _showPremiumUpgradeSheet(),
                  icon: const Icon(LucideIcons.star, size: 16),
                  label: const Text('Upgrade to Premium — ₹999/year'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildStatusStep(String label, bool done) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(done ? LucideIcons.checkCircle2 : LucideIcons.circle, size: 16,
            color: done ? Colors.green.shade600 : Colors.blue.shade300),
          const SizedBox(width: 10),
          Text(label, style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.bold,
            color: done ? Colors.green.shade700 : Colors.blue.shade400,
          )),
        ],
      ),
    );
  }

  Widget _buildFeatureRow(bool available, String label, {bool locked = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            locked ? LucideIcons.lock : LucideIcons.check,
            size: 14,
            color: locked ? Colors.grey.shade400 : Colors.green.shade600,
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.bold,
              color: locked ? Colors.grey.shade400 : Colors.blueGrey.shade700,
            ),
          ),
          if (locked) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFD97706).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
              child: const Text('PREMIUM', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: Color(0xFFD97706))),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPremiumPlanCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF334155)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.star, size: 16, color: Color(0xFFD97706)),
              const SizedBox(width: 8),
              const Text('PREMIUM PLAN', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0xFFD97706), borderRadius: BorderRadius.circular(20)),
                child: const Text('₹999 / year', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildPremiumFeature('Priority listing in advisor search'),
          _buildPremiumFeature('Verified premium badge on profile'),
          _buildPremiumFeature('Advanced case analytics dashboard'),
          _buildPremiumFeature('Priority support from LexAni team'),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _showPremiumUpgradeSheet,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                textStyle: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
              child: const Text('Unlock Premium — ₹999/year'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumFeature(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(LucideIcons.check, size: 14, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
        ],
      ),
    );
  }

  // ── Plan picker — shown for both litigants and advisors ──────────────────
  void _showPlanPickerSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 24, right: 24, top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFFFFF7ED), shape: BoxShape.circle),
              child: const Icon(LucideIcons.star, color: Color(0xFFD97706), size: 32),
            ),
            const SizedBox(height: 14),
            const Text('Upgrade to Premium', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1E293B))),
            const SizedBox(height: 6),
            Text('Unlock all features — same plan for everyone',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
            const SizedBox(height: 28),
            // Monthly plan
            _buildPlanTile(
              ctx: ctx,
              label: 'Monthly',
              price: '₹${PaymentConfig.premiumMonthlyAmount}',
              sub: 'per month, billed monthly',
              badge: null,
              amount: PaymentConfig.premiumMonthlyAmount.toDouble(),
            ),
            const SizedBox(height: 12),
            // Yearly plan
            _buildPlanTile(
              ctx: ctx,
              label: 'Yearly',
              price: '₹${PaymentConfig.premiumYearlyAmount}',
              sub: 'per year — save 37%',
              badge: 'BEST VALUE',
              amount: PaymentConfig.premiumYearlyAmount.toDouble(),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Maybe later', style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanTile({
    required BuildContext ctx,
    required String label,
    required String price,
    required String sub,
    required String? badge,
    required double amount,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(ctx);
        _openRazorpayForPremium(amount);
      },
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: badge != null ? const Color(0xFFFFF7ED) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: badge != null ? const Color(0xFFD97706) : Colors.grey.shade200,
            width: badge != null ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF1E293B))),
                      if (badge != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: const Color(0xFFD97706), borderRadius: BorderRadius.circular(20)),
                          child: Text(badge, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(price, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF1E293B))),
                const Icon(LucideIcons.chevronRight, size: 16, color: Color(0xFFD97706)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openRazorpayForPremium(double amount) {
    if (!mounted) return;
    setState(() => _isPremiumProcessing = true);
    final options = {
      'key': PaymentConfig.razorpayKey,
      'amount': (amount * 100).toInt(),
      'name': PaymentConfig.businessName,
      'description': amount == PaymentConfig.premiumYearlyAmount
          ? 'LexAni Premium — 1 Year'
          : 'LexAni Premium — Monthly',
      'timeout': 300,
      'prefill': {
        'email': _profile?.email ?? '',
        'contact': _profile?.mobile ?? '',
      },
      'theme': {'color': '#D97706'},
    };
    try {
      _razorpay.open(options);
    } catch (_) {
      if (mounted) setState(() => _isPremiumProcessing = false);
    }
  }

  void _onPremiumPaymentSuccess(PaymentSuccessResponse response) async {
    if (mounted) setState(() => _isPremiumProcessing = false);
    final auth = Provider.of<AuthService>(context, listen: false);
    final firestore = Provider.of<FirestoreService>(context, listen: false);
    final uid = auth.currentUserId;
    if (uid == null) return;
    setState(() => _isLoading = true);
    try {
      await firestore.upgradeToPremium(uid);
      final updated = await firestore.getUserProfile(uid);
      if (mounted) {
        setState(() { _profile = updated; _isLoading = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Welcome to Premium! All features are now unlocked.'),
            backgroundColor: Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onPremiumPaymentError(PaymentFailureResponse response) {
    if (mounted) setState(() => _isPremiumProcessing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment failed: ${response.message}'),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Advisor premium upgrade — reuses the same plan picker ─────────────────
  void _showPremiumUpgradeSheet() => _showPlanPickerSheet();

  Widget _buildPremiumFeatureRow(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const Icon(LucideIcons.check, size: 14, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // ── Wallet card — visible for ALL users (litigants + advisors) ────────────
  Widget _buildWalletCard() {
    final balance = _profile?.walletBalance ?? 0.0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blueGrey.shade800, Colors.blueGrey.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), shape: BoxShape.circle),
            child: const Icon(LucideIcons.wallet, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Wallet Balance',
                    style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('₹${balance.toStringAsFixed(2)}',
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => context.push('/home/wallet'),
            icon: const Icon(LucideIcons.plus, size: 14),
            label: const Text('Add Money'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.blueGrey.shade900,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteAccountButton() {
    return SizedBox(
      width: double.infinity,
      child: TextButton.icon(
        onPressed: _confirmDeleteAccount,
        icon: const Icon(LucideIcons.trash2, size: 16, color: Colors.red),
        label: const Text('Delete Account & Data', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 20),
          backgroundColor: Colors.red.shade50,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account?', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
        content: const Text(
          'This action is irreversible. All your personal data, saved cases, and community posts will be permanently deleted.\n\nAre you sure you want to proceed?',
          style: TextStyle(height: 1.5),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final auth = Provider.of<AuthService>(context, listen: false);
        await auth.deleteUser();
        if (mounted) context.go('/login');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
        }
      }
    }
  }

  Widget _buildDatePickerField(String label, DateTime? value, Function(DateTime) onPicked) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade400, letterSpacing: 1)),
          const SizedBox(height: 8),
          _isEditing 
            ? InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: value ?? DateTime.now(),
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) onPicked(picked);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(value != null ? value.toString().split(' ')[0] : 'Select Date', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800)),
                      const Icon(LucideIcons.calendar, size: 16, color: Colors.grey),
                    ],
                  ),
                ),
              )
            : Text(
                value != null ? value.toString().split(' ')[0] : 'Not Set',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800),
              ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(String title, IconData icon, Color color, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 12),
              Text(title.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900, letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _buildCommunityPrivacyCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: const Icon(LucideIcons.shield, size: 16, color: Colors.teal),
              ),
              const SizedBox(width: 12),
              Text('COMMUNITY PRIVACY'.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900, letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Use alias in community', style: TextStyle(fontWeight: FontWeight.bold)),
                    SizedBox(height: 4),
                    Text('Hide your real name from other members', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              Switch(
                value: _useAlias,
                onChanged: _isEditing ? (val) => setState(() => _useAlias = val) : null,
                activeThumbColor: Colors.teal,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildEditField('Community Alias / Pseudonym', _aliasController),
          if (!_isEditing && _useAlias)
             Padding(
               padding: const EdgeInsets.only(top: 8),
               child: Text(
                 'Community will see you as: ${_aliasController.text.isNotEmpty ? _aliasController.text : "Anonymous Member"}',
                 style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal, fontSize: 13),
               ),
             ),
        ],
      ),
    );
  }

  Widget _buildField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade400, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800),
          ),
        ],
      ),
    );
  }

  Widget _buildEditField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade400, letterSpacing: 1)),
          const SizedBox(height: 4),
          _isEditing 
            ? TextField(
                controller: controller,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(vertical: 0),
                  isDense: true,
                ),
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800),
              )
            : Text(
                controller.text,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blueGrey.shade800),
              ),
        ],
      ),
    );
  }

  Widget _buildConsultationCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _advisorIsOnline ? Colors.green.shade50 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.phoneCall,
                  size: 18,
                  color: _advisorIsOnline ? Colors.green.shade700 : Colors.grey,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Consultation Availability', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text('Manage your availability and rate', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STATUS',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade500, letterSpacing: 1),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _advisorIsOnline ? Colors.green : Colors.grey,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _advisorIsOnline ? 'Available for Consultation' : 'Not Available',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: _advisorIsOnline ? Colors.green.shade700 : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Switch(
                value: _advisorIsOnline,
                activeColor: Colors.green,
                onChanged: (val) => setState(() => _advisorIsOnline = val),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'CONSULTATION RATE',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey.shade500, letterSpacing: 1),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _rateController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              prefixText: '₹  ',
              suffixText: '/ min',
              hintText: '0',
              filled: true,
              fillColor: Colors.grey.shade50,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.blueGrey.shade700)),
            ),
            onChanged: (val) => _advisorPricePerMin = double.tryParse(val) ?? 0.0,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSavingAvailability
                  ? null
                  : () async {
                      final auth = Provider.of<AuthService>(context, listen: false);
                      final firestore = Provider.of<FirestoreService>(context, listen: false);
                      final uid = auth.currentUserId ?? '';
                      final messenger = ScaffoldMessenger.of(context);

                      setState(() => _isSavingAvailability = true);
                      try {
                        await firestore.updateAdvisorAvailability(
                          uid,
                          isOnline: _advisorIsOnline,
                          pricePerMin: _advisorPricePerMin,
                        );
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(_advisorIsOnline
                                ? 'You are now visible to clients for consultation.'
                                : 'You are now offline. Clients cannot book you.'),
                            backgroundColor: _advisorIsOnline ? Colors.green.shade700 : Colors.grey.shade700,
                          ),
                        );
                      } catch (e) {
                        messenger.showSnackBar(SnackBar(content: Text('Failed to save: $e')));
                      } finally {
                        if (mounted) setState(() => _isSavingAvailability = false);
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueGrey.shade900,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isSavingAvailability
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('SAVE AVAILABILITY', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageCard() {
    final languageProvider = Provider.of<LanguageProvider>(context);
    final l10n = AppLocalizations.of(context);

    final List<Map<String, String>> languages = [
      {'code': 'en', 'name': 'English'},
      {'code': 'hi', 'name': 'हिन्दी (Hindi)'},
      {'code': 'pa', 'name': 'ਪੰਜਾਬੀ (Punjabi)'},
      {'code': 'ta', 'name': 'தமிழ் (Tamil)'},
      {'code': 'te', 'name': 'తెలుగు (Telugu)'},
      {'code': 'kn', 'name': 'ಕನ್ನಡ (Kannada)'},
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: const Icon(LucideIcons.globe, color: Colors.blue, size: 16),
              ),
              const SizedBox(width: 12),
              Text(
                (l10n?.translate('language') ?? 'Language').toUpperCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.blueGrey.shade900, letterSpacing: 1),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: languages.map((lang) {
              final isSelected = languageProvider.locale.languageCode == lang['code'];
              return ChoiceChip(
                label: Text(lang['name']!, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 12)),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) {
                    languageProvider.setLocale(Locale(lang['code']!));
                  }
                },
                selectedColor: Colors.blue.shade100,
                backgroundColor: Colors.grey.shade50,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? Colors.transparent : Colors.grey.shade200)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}