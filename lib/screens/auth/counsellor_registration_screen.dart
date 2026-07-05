import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';

class CounsellorRegistrationScreen extends StatefulWidget {
  const CounsellorRegistrationScreen({super.key});

  @override
  State<CounsellorRegistrationScreen> createState() =>
      _CounsellorRegistrationScreenState();
}

class _CounsellorRegistrationScreenState
    extends State<CounsellorRegistrationScreen> {
  int _currentStep = 0;
  bool _isLoading = false;
  BuildContext? _dialogContext;

  // ─── Step 1: Personal Details ─────────────────────────────────────────────
  final _fullNameController = TextEditingController();
  DateTime? _dateOfBirth;
  String _gender = 'Male';

  // ─── Step 2: Academic & Professional ─────────────────────────────────────
  String? _qualification;
  final _institutionController = TextEditingController();
  final _graduationYearController = TextEditingController();
  String? _specialisation;
  final _yearsOfPracticeController = TextEditingController();
  final _currentOrganisationController = TextEditingController();

  // ─── Step 3: RCI & Other Certifications ──────────────────────────────────
  bool _rciRegistered = false;
  final _rciNumberController = TextEditingController();
  final _otherCertBodyController = TextEditingController();
  final _otherCertNumberController = TextEditingController();

  // ─── Step 4: Contact & Office ─────────────────────────────────────────────
  final _officeAddressController = TextEditingController();
  final _contactNumberController = TextEditingController();
  final _professionalEmailController = TextEditingController();

  // ─── Step 5: Identification ───────────────────────────────────────────────
  final _aadhaarController = TextEditingController();
  final _panController = TextEditingController();

  // ─── Step 6: Documents ───────────────────────────────────────────────────
  _PickedFile? _degreeCertFile;
  _PickedFile? _rciCertFile;
  _PickedFile? _identityProofFile;
  _PickedFile? _photographFile;
  _PickedFile? _additionalCertFile; // optional

  // ─── Step 7: Declaration ─────────────────────────────────────────────────
  bool _declarationAgreed = false;
  DateTime? _declarationDate;
  final _declarationPlaceController = TextEditingController();

  static const _qualifications = [
    'M.A. Psychology', 'M.Sc. Psychology', 'MSW (Master of Social Work)',
    'M.Phil. Clinical Psychology', 'Ph.D. Psychology', 'B.A. Psychology',
    'Post Graduate Diploma in Counselling', 'Other',
  ];

  static const _specialisations = [
    'Divorce & Separation', 'Child Psychology', 'Family Therapy',
    'Domestic Violence', 'Trauma Counselling', 'Co-Parenting',
    'Grief Counselling', 'Couples Therapy', 'Other',
  ];

  @override
  void initState() {
    super.initState();
    final email =
        Provider.of<AuthService>(context, listen: false).currentUser?.email;
    if (email != null) _professionalEmailController.text = email;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _institutionController.dispose();
    _graduationYearController.dispose();
    _yearsOfPracticeController.dispose();
    _currentOrganisationController.dispose();
    _rciNumberController.dispose();
    _otherCertBodyController.dispose();
    _otherCertNumberController.dispose();
    _officeAddressController.dispose();
    _contactNumberController.dispose();
    _professionalEmailController.dispose();
    _aadhaarController.dispose();
    _panController.dispose();
    _declarationPlaceController.dispose();
    super.dispose();
  }

  // ─── File picker ─────────────────────────────────────────────────────────

  Future<void> _pickFile(String docKey) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    if (file.bytes == null) {
      _showError('Could not read file. Please try again.');
      return;
    }
    if (file.bytes!.length > 250000) {
      final kb = (file.bytes!.length / 1024).toStringAsFixed(0);
      _showError(
        '"${file.name}" is $kb KB. Maximum allowed size is 250 KB.\n'
        'Please compress the file and try again.',
      );
      return;
    }

    final ext = file.extension?.toLowerCase() ?? 'jpg';
    final contentType = ext == 'pdf' ? 'application/pdf' : 'image/jpeg';

    setState(() {
      final picked = _PickedFile(
        name: file.name,
        bytes: file.bytes!,
        contentType: contentType,
      );
      switch (docKey) {
        case 'degreeCert':
          _degreeCertFile = picked;
          break;
        case 'rciCert':
          _rciCertFile = picked;
          break;
        case 'identityProof':
          _identityProofFile = picked;
          break;
        case 'photograph':
          _photographFile = picked;
          break;
        case 'additionalCert':
          _additionalCertFile = picked;
          break;
      }
    });
  }

  // ─── Validation ──────────────────────────────────────────────────────────

  String? _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        if (_fullNameController.text.trim().isEmpty) {
          return 'Please enter your full name.';
        }
        if (_dateOfBirth == null) return 'Please select your date of birth.';
        break;
      case 1:
        if (_qualification == null) {
          return 'Please select your highest qualification.';
        }
        if (_institutionController.text.trim().isEmpty) {
          return 'Please enter your institution name.';
        }
        if (_graduationYearController.text.trim().isEmpty) {
          return 'Please enter your graduation year.';
        }
        if (_specialisation == null) {
          return 'Please select your specialisation.';
        }
        if (_yearsOfPracticeController.text.trim().isEmpty) {
          return 'Please enter your years of practice.';
        }
        break;
      case 2:
        if (_rciRegistered && _rciNumberController.text.trim().isEmpty) {
          return 'Please enter your RCI registration number.';
        }
        break;
      case 3:
        if (_officeAddressController.text.trim().isEmpty) {
          return 'Please enter your office/practice address.';
        }
        if (_contactNumberController.text.trim().isEmpty) {
          return 'Please enter your contact number.';
        }
        if (_professionalEmailController.text.trim().isEmpty) {
          return 'Please enter your professional email.';
        }
        break;
      case 4:
        if (_aadhaarController.text.trim().isEmpty &&
            _panController.text.trim().isEmpty) {
          return 'Please provide at least your Aadhaar or PAN number.';
        }
        break;
      case 5:
        if (_degreeCertFile == null) {
          return 'Please upload your degree certificate.';
        }
        if (_rciRegistered && _rciCertFile == null) {
          return 'You declared RCI registration. Please upload your RCI certificate.';
        }
        if (_identityProofFile == null) {
          return 'Please upload an identity proof document.';
        }
        if (_photographFile == null) {
          return 'Please upload your passport photograph.';
        }
        break;
      case 6:
        if (!_declarationAgreed) {
          return 'Please agree to the declaration to proceed.';
        }
        if (_declarationDate == null) {
          return 'Please select the date of declaration.';
        }
        if (_declarationPlaceController.text.trim().isEmpty) {
          return 'Please enter the place of declaration.';
        }
        break;
    }
    return null;
  }

  // ─── Submission ──────────────────────────────────────────────────────────

  Future<void> _submit() async {
    setState(() => _isLoading = true);

    try {
      final auth = Provider.of<AuthService>(context, listen: false);
      final fs = Provider.of<FirestoreService>(context, listen: false);
      final uid = auth.currentUserId!;

      _showProgressDialog('Uploading documents…');

      final Map<String, String> docUrls = {};

      if (_degreeCertFile != null) {
        docUrls['degreeCert'] = await fs.uploadAdvisorApplicationFile(
          uid, 'degreeCert', _degreeCertFile!.bytes,
          _degreeCertFile!.contentType,
        );
      }
      if (_rciCertFile != null) {
        docUrls['rciCert'] = await fs.uploadAdvisorApplicationFile(
          uid, 'rciCert', _rciCertFile!.bytes, _rciCertFile!.contentType,
        );
      }
      if (_identityProofFile != null) {
        docUrls['identityProof'] = await fs.uploadAdvisorApplicationFile(
          uid, 'identityProof', _identityProofFile!.bytes,
          _identityProofFile!.contentType,
        );
      }
      if (_photographFile != null) {
        docUrls['photograph'] = await fs.uploadAdvisorApplicationFile(
          uid, 'photograph', _photographFile!.bytes,
          _photographFile!.contentType,
        );
      }
      if (_additionalCertFile != null) {
        docUrls['additionalCert'] = await fs.uploadAdvisorApplicationFile(
          uid, 'additionalCert', _additionalCertFile!.bytes,
          _additionalCertFile!.contentType,
        );
      }

      _updateProgressDialog('Saving application…');

      await fs.submitAdvisorApplication(uid, {
        'userRole': 'counsellor',
        'fullName': _fullNameController.text.trim(),
        'dateOfBirth': _dateOfBirth?.toIso8601String(),
        'gender': _gender,
        'qualification': _qualification,
        'qualifyingInstitution': _institutionController.text.trim(),
        'graduationYear':
            int.tryParse(_graduationYearController.text.trim()) ?? 0,
        'specialisation': _specialisation,
        'yearsOfPractice':
            int.tryParse(_yearsOfPracticeController.text.trim()) ?? 0,
        'currentOrganisation': _currentOrganisationController.text.trim(),
        'rciRegistered': _rciRegistered,
        'rciNumber': _rciRegistered ? _rciNumberController.text.trim() : null,
        'otherCertBody': _otherCertBodyController.text.trim(),
        'otherCertNumber': _otherCertNumberController.text.trim(),
        'officeAddress': _officeAddressController.text.trim(),
        'contactNumber': _contactNumberController.text.trim(),
        'professionalEmail': _professionalEmailController.text.trim(),
        'aadhaarNumber': _aadhaarController.text.trim(),
        'panNumber': _panController.text.trim(),
        'declarationAgreed': _declarationAgreed,
        'declarationDate': _declarationDate?.toIso8601String(),
        'declarationPlace': _declarationPlaceController.text.trim(),
        'documentUrls': docUrls,
      });

      _closeProgressDialog();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Credentials submitted! Please verify your email to complete signup.',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 4),
          ),
        );
        context.go('/verify-email');
      }
    } catch (e) {
      _closeProgressDialog();
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── Dialog helpers ───────────────────────────────────────────────────────

  String _progressMessage = '';

  void _showProgressDialog(String message) {
    if (!mounted) return;
    _progressMessage = message;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        _dialogContext = ctx;
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Color(0xFF059669)),
              const SizedBox(height: 20),
              Text(
                _progressMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 6),
              Text(
                'Please keep the app open',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
        );
      },
    );
  }

  void _updateProgressDialog(String message) {
    setState(() => _progressMessage = message);
  }

  void _closeProgressDialog() {
    if (_dialogContext != null && mounted) {
      Navigator.of(_dialogContext!).pop();
      _dialogContext = null;
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: Colors.red.shade700,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 5),
    ));
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Counsellor Credentials',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: Theme(
        data: Theme.of(context).copyWith(useMaterial3: false),
        child: Stepper(
          type: StepperType.vertical,
          currentStep: _currentStep,
          onStepContinue: () {
            final err = _validateCurrentStep();
            if (err != null) {
              _showError(err);
              return;
            }
            if (_currentStep < 6) {
              setState(() => _currentStep++);
            } else {
              _submit();
            }
          },
          onStepCancel: () {
            if (_currentStep > 0) setState(() => _currentStep--);
          },
          controlsBuilder: (context, details) => Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Row(
              children: [
                ElevatedButton(
                  onPressed: details.onStepContinue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 28, vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Text(
                    _currentStep == 6 ? 'SUBMIT' : 'NEXT',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                if (_currentStep > 0)
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text(
                      'BACK',
                      style: TextStyle(
                          fontWeight: FontWeight.w900, color: Colors.grey),
                    ),
                  ),
              ],
            ),
          ),
          steps: [
            _buildStep1PersonalDetails(),
            _buildStep2AcademicProfessional(),
            _buildStep3RciCertifications(),
            _buildStep4ContactOffice(),
            _buildStep5Identification(),
            _buildStep6Documents(),
            _buildStep7Declaration(),
          ],
        ),
      ),
    );
  }

  // ─── Steps ────────────────────────────────────────────────────────────────

  Step _buildStep1PersonalDetails() {
    return Step(
      title: const Text('Personal Details',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Name, DOB, Gender'),
      isActive: _currentStep >= 0,
      state: _currentStep > 0 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Full Name (as on degree/certification) *',
              LucideIcons.user, _fullNameController),
          _gap(),
          _datePicker(
            label: _dateOfBirth == null
                ? 'Date of Birth *'
                : 'DOB: ${DateFormat('dd MMM yyyy').format(_dateOfBirth!)}',
            onPick: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _dateOfBirth ?? DateTime(1980),
                firstDate: DateTime(1950),
                lastDate: DateTime.now().subtract(const Duration(days: 6570)),
              );
              if (d != null) setState(() => _dateOfBirth = d);
            },
          ),
          _gap(),
          _dropdown<String>(
            label: 'Gender *',
            icon: LucideIcons.userCheck,
            value: _gender,
            items: const ['Male', 'Female', 'Other'],
            onChanged: (v) => setState(() => _gender = v!),
          ),
        ],
      ),
    );
  }

  Step _buildStep2AcademicProfessional() {
    return Step(
      title: const Text('Academic & Professional',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Degree, specialisation, years of practice'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _dropdownList<String>(
            label: 'Highest Qualification *',
            value: _qualification,
            items: _qualifications,
            onChanged: (v) => setState(() => _qualification = v),
          ),
          _gap(),
          _field('Issuing University / Institution *', LucideIcons.building,
              _institutionController),
          _gap(),
          _field('Year of Graduation *', LucideIcons.calendar,
              _graduationYearController,
              keyboardType: TextInputType.number),
          _gap(),
          _dropdownList<String>(
            label: 'Specialisation *',
            value: _specialisation,
            items: _specialisations,
            onChanged: (v) => setState(() => _specialisation = v),
          ),
          _gap(),
          _field('Years of Practice *', LucideIcons.briefcase,
              _yearsOfPracticeController,
              keyboardType: TextInputType.number),
          _gap(),
          _field('Current Organisation / Practice (Optional)',
              LucideIcons.landmark, _currentOrganisationController),
        ],
      ),
    );
  }

  Step _buildStep3RciCertifications() {
    return Step(
      title: const Text('RCI & Other Certifications',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Rehabilitation Council of India registration'),
      isActive: _currentStep >= 2,
      state: _currentStep > 2 ? StepState.complete : StepState.indexed,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline,
                    color: Color(0xFF16A34A), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'RCI registration is not mandatory for all counsellors. '
                    'Declare your status honestly. The admin will review your '
                    'qualifications accordingly.',
                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            value: _rciRegistered,
            onChanged: (v) => setState(() => _rciRegistered = v),
            title: const Text('I am registered with the RCI',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text(
              'Rehabilitation Council of India',
              style: TextStyle(fontSize: 12),
            ),
            activeColor: const Color(0xFF059669),
            contentPadding: EdgeInsets.zero,
          ),
          if (_rciRegistered) ...[
            _gap(),
            _field('RCI Registration Number *', LucideIcons.hash,
                _rciNumberController),
          ],
          const Divider(height: 32),
          const Text(
            'OTHER CERTIFICATION (OPTIONAL)',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: Color(0xFF94A3B8),
              letterSpacing: 1,
            ),
          ),
          _gap(),
          _field('Certification Body (e.g. IACP, ICA, BACP)',
              LucideIcons.award, _otherCertBodyController),
          _gap(),
          _field('Certification Number', LucideIcons.hash,
              _otherCertNumberController),
        ],
      ),
    );
  }

  Step _buildStep4ContactOffice() {
    return Step(
      title: const Text('Contact & Office',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Practice address, contact, email'),
      isActive: _currentStep >= 3,
      state: _currentStep > 3 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Office / Practice Address *', LucideIcons.mapPin,
              _officeAddressController,
              maxLines: 3),
          _gap(),
          _field('Contact Number *', LucideIcons.phone, _contactNumberController,
              keyboardType: TextInputType.phone),
          _gap(),
          _field('Professional Email *', LucideIcons.mail,
              _professionalEmailController,
              keyboardType: TextInputType.emailAddress),
        ],
      ),
    );
  }

  Step _buildStep5Identification() {
    return Step(
      title: const Text('Identification',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Aadhaar or PAN (at least one required)'),
      isActive: _currentStep >= 4,
      state: _currentStep > 4 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Aadhaar Number', LucideIcons.shield, _aadhaarController,
              keyboardType: TextInputType.number),
          _gap(),
          _field('PAN Number', LucideIcons.creditCard, _panController),
        ],
      ),
    );
  }

  Step _buildStep6Documents() {
    return Step(
      title: const Text('Upload Documents',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('PDF or JPEG · Max 250 KB each'),
      isActive: _currentStep >= 5,
      state: _currentStep > 5 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _docTile('Degree Certificate *', _degreeCertFile, 'degreeCert'),
          _gap(),
          _docTile(
            _rciRegistered
                ? 'RCI Certificate *'
                : 'RCI Certificate (Not applicable — RCI not declared)',
            _rciCertFile,
            'rciCert',
            required: _rciRegistered,
            enabled: _rciRegistered,
          ),
          _gap(),
          _docTile('Identity Proof (Aadhaar / PAN scan) *', _identityProofFile,
              'identityProof'),
          _gap(),
          _docTile('Passport Photograph *', _photographFile, 'photograph'),
          _gap(),
          _docTile('Additional Certification (Optional)', _additionalCertFile,
              'additionalCert',
              required: false),
          const SizedBox(height: 8),
          _sizeNote(),
        ],
      ),
    );
  }

  Step _buildStep7Declaration() {
    return Step(
      title: const Text('Declaration',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Confirm accuracy of submitted information'),
      isActive: _currentStep >= 6,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: const Text(
              'I hereby declare that the information and documents provided above '
              'are true and correct to the best of my knowledge and belief. I '
              'understand that any false information may result in rejection of my '
              'application and removal from the Lexami platform.',
              style: TextStyle(fontSize: 13, height: 1.5),
            ),
          ),
          const SizedBox(height: 16),
          _datePicker(
            label: _declarationDate == null
                ? 'Date of Declaration *'
                : 'Date: ${DateFormat('dd MMM yyyy').format(_declarationDate!)}',
            onPick: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 30)),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _declarationDate = d);
            },
          ),
          _gap(),
          _field('Place of Declaration *', LucideIcons.mapPin,
              _declarationPlaceController),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _declarationAgreed,
            onChanged: (v) => setState(() => _declarationAgreed = v!),
            title: const Text(
              'I agree to the declaration above *',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            activeColor: const Color(0xFF059669),
            contentPadding: EdgeInsets.zero,
          ),
        ],
      ),
    );
  }

  // ─── Widget helpers ───────────────────────────────────────────────────────

  SizedBox _gap() => const SizedBox(height: 12);

  Widget _field(
    String label,
    IconData icon,
    TextEditingController ctrl, {
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _datePicker({required String label, required VoidCallback onPick}) {
    return OutlinedButton.icon(
      onPressed: onPick,
      icon: const Icon(LucideIcons.calendar, size: 16),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required IconData icon,
    required T value,
    required List<T> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: items
          .map((i) => DropdownMenuItem<T>(value: i, child: Text(i.toString())))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _dropdownList<T>({
    required String label,
    required T? value,
    required List<T> items,
    required ValueChanged<T?> onChanged,
  }) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      items: items
          .map((i) => DropdownMenuItem<T>(value: i, child: Text(i.toString())))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _docTile(
    String title,
    _PickedFile? file,
    String docKey, {
    bool required = true,
    bool enabled = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: !enabled
            ? Colors.grey.shade100
            : file != null
                ? Colors.green.shade50
                : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: !enabled
              ? Colors.grey.shade200
              : file != null
                  ? Colors.green.shade300
                  : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: !enabled ? Colors.grey.shade400 : null,
                  ),
                ),
                const SizedBox(height: 3),
                if (file != null)
                  Text(
                    '${file.name}  •  ${(file.bytes.length / 1024).toStringAsFixed(0)} KB',
                    style: TextStyle(
                        color: Colors.green.shade700,
                        fontSize: 11,
                        fontWeight: FontWeight.w500),
                  )
                else
                  Text(
                    !enabled
                        ? 'Not applicable'
                        : required
                            ? 'Required'
                            : 'Optional',
                    style: TextStyle(
                      color: !enabled
                          ? Colors.grey.shade400
                          : required
                              ? Colors.orange.shade700
                              : Colors.grey.shade500,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              file != null ? LucideIcons.checkCircle : LucideIcons.upload,
              color: !enabled
                  ? Colors.grey.shade300
                  : file != null
                      ? Colors.green
                      : Colors.grey.shade500,
            ),
            onPressed: enabled ? () => _pickFile(docKey) : null,
          ),
        ],
      ),
    );
  }

  Widget _sizeNote() {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        'Maximum file size: 250 KB per document. Accepted formats: PDF, JPG, PNG.',
        style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
      ),
    );
  }
}

class _PickedFile {
  final String name;
  final Uint8List bytes;
  final String contentType;

  const _PickedFile({
    required this.name,
    required this.bytes,
    required this.contentType,
  });
}
