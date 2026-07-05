import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';

class LawyerRegistrationScreen extends StatefulWidget {
  const LawyerRegistrationScreen({super.key});

  @override
  State<LawyerRegistrationScreen> createState() =>
      _LawyerRegistrationScreenState();
}

class _LawyerRegistrationScreenState extends State<LawyerRegistrationScreen> {
  int _currentStep = 0;
  bool _isLoading = false;
  BuildContext? _dialogContext;

  // ─── Step 1: Personal Details ─────────────────────────────────────────────
  final _fullNameController = TextEditingController();
  final _fatherNameController = TextEditingController();
  DateTime? _dateOfBirth;
  String _gender = 'Male';
  final String _nationality = 'Indian';

  // ─── Step 2: Professional Details ────────────────────────────────────────
  final _enrollmentNumberController = TextEditingController();
  DateTime? _dateOfEnrollment;
  String? _stateBarCouncil;
  final _barAssociationController = TextEditingController();
  final _yearsOfPracticeController = TextEditingController();
  String? _areaOfPractice;

  // ─── Step 3: Contact & Office ─────────────────────────────────────────────
  final _chamberAddressController = TextEditingController();
  final _contactNumberController = TextEditingController();
  final _professionalEmailController = TextEditingController();

  // ─── Step 4: Identification ───────────────────────────────────────────────
  final _aadhaarController = TextEditingController();
  final _panController = TextEditingController();

  // ─── Step 5: Documents ───────────────────────────────────────────────────
  _PickedFile? _sanadFile;
  _PickedFile? _identityProofFile;
  _PickedFile? _photographFile;
  _PickedFile? _chamberProofFile; // optional

  // ─── Step 6: Declaration ─────────────────────────────────────────────────
  bool _declarationAgreed = false;
  DateTime? _declarationDate;
  final _declarationPlaceController = TextEditingController();

  static const _stateBarCouncils = [
    'Andhra Pradesh', 'Assam', 'Bihar', 'Chhattisgarh', 'Delhi',
    'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jharkhand', 'Karnataka',
    'Kerala', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya',
    'Odisha', 'Punjab', 'Rajasthan', 'Tamil Nadu', 'Telangana',
    'Uttar Pradesh', 'Uttarakhand', 'West Bengal',
  ];

  static const _practiceAreas = [
    'Divorce', 'Child Custody', 'Alimony & Maintenance', 'Domestic Violence',
    'Property Dispute', 'Inheritance', 'Criminal Law', 'Family Law', 'Other',
  ];

  @override
  void initState() {
    super.initState();
    // Pre-fill professional email from Firebase Auth
    final email =
        Provider.of<AuthService>(context, listen: false).currentUser?.email;
    if (email != null) _professionalEmailController.text = email;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _fatherNameController.dispose();
    _enrollmentNumberController.dispose();
    _barAssociationController.dispose();
    _yearsOfPracticeController.dispose();
    _chamberAddressController.dispose();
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
        case 'sanad':
          _sanadFile = picked;
          break;
        case 'identityProof':
          _identityProofFile = picked;
          break;
        case 'photograph':
          _photographFile = picked;
          break;
        case 'chamberProof':
          _chamberProofFile = picked;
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
        if (_enrollmentNumberController.text.trim().isEmpty) {
          return 'Please enter your Bar Council enrollment number.';
        }
        if (_dateOfEnrollment == null) {
          return 'Please select your date of enrollment.';
        }
        if (_stateBarCouncil == null) {
          return 'Please select your State Bar Council.';
        }
        if (_yearsOfPracticeController.text.trim().isEmpty) {
          return 'Please enter your years of practice.';
        }
        if (_areaOfPractice == null) {
          return 'Please select your area of practice.';
        }
        break;
      case 2:
        if (_chamberAddressController.text.trim().isEmpty) {
          return 'Please enter your chamber/office address.';
        }
        if (_contactNumberController.text.trim().isEmpty) {
          return 'Please enter your contact number.';
        }
        if (_professionalEmailController.text.trim().isEmpty) {
          return 'Please enter your professional email.';
        }
        break;
      case 3:
        if (_aadhaarController.text.trim().isEmpty &&
            _panController.text.trim().isEmpty) {
          return 'Please provide at least your Aadhaar or PAN number.';
        }
        break;
      case 4:
        if (_sanadFile == null) {
          return 'Please upload your Bar Council Enrollment Certificate (Sanad).';
        }
        if (_identityProofFile == null) {
          return 'Please upload an identity proof document.';
        }
        if (_photographFile == null) {
          return 'Please upload your passport photograph.';
        }
        break;
      case 5:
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

      if (_sanadFile != null) {
        docUrls['sanad'] = await fs.uploadAdvisorApplicationFile(
          uid, 'sanad', _sanadFile!.bytes, _sanadFile!.contentType,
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
      if (_chamberProofFile != null) {
        docUrls['chamberProof'] = await fs.uploadAdvisorApplicationFile(
          uid, 'chamberProof', _chamberProofFile!.bytes,
          _chamberProofFile!.contentType,
        );
      }

      _updateProgressDialog('Saving application…');

      await fs.submitAdvisorApplication(uid, {
        'userRole': 'lawyer',
        'fullName': _fullNameController.text.trim(),
        'fatherName': _fatherNameController.text.trim(),
        'dateOfBirth': _dateOfBirth?.toIso8601String(),
        'gender': _gender,
        'nationality': _nationality,
        'enrollmentNumber': _enrollmentNumberController.text.trim(),
        'dateOfEnrollment': _dateOfEnrollment?.toIso8601String(),
        'stateBarCouncil': _stateBarCouncil,
        'barAssociationName': _barAssociationController.text.trim(),
        'yearsOfPractice':
            int.tryParse(_yearsOfPracticeController.text.trim()) ?? 0,
        'areaOfPractice': _areaOfPractice,
        'chamberAddress': _chamberAddressController.text.trim(),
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
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Color(0xFF1E293B)),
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
                  style:
                      TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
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
          'Lawyer Credentials',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: _isLoading && _currentStep == 5
          ? const Center(child: CircularProgressIndicator())
          : Theme(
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
                  if (_currentStep < 5) {
                    setState(() => _currentStep++);
                  } else {
                    _submit();
                  }
                },
                onStepCancel: () {
                  if (_currentStep > 0) {
                    setState(() => _currentStep--);
                  }
                },
                controlsBuilder: (context, details) => Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Row(
                    children: [
                      ElevatedButton(
                        onPressed: details.onStepContinue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1E293B),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 28, vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          _currentStep == 5 ? 'SUBMIT' : 'NEXT',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (_currentStep > 0)
                        TextButton(
                          onPressed: details.onStepCancel,
                          child: const Text(
                            'BACK',
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: Colors.grey),
                          ),
                        ),
                    ],
                  ),
                ),
                steps: [
                  _buildStep1PersonalDetails(),
                  _buildStep2ProfessionalDetails(),
                  _buildStep3ContactOffice(),
                  _buildStep4Identification(),
                  _buildStep5Documents(),
                  _buildStep6Declaration(),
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
          _field('Full Name (as on Bar Council records) *',
              LucideIcons.user, _fullNameController),
          _gap(),
          _field("Father's / Husband's Name *", LucideIcons.users,
              _fatherNameController),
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
          _gap(),
          _readOnlyField('Nationality', LucideIcons.globe, _nationality),
        ],
      ),
    );
  }

  Step _buildStep2ProfessionalDetails() {
    return Step(
      title: const Text('Professional Details',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Bar Council, Enrollment, Practice Area'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Bar Council Enrollment Number *', LucideIcons.hash,
              _enrollmentNumberController),
          _gap(),
          _datePicker(
            label: _dateOfEnrollment == null
                ? 'Date of Enrollment *'
                : 'Enrolled: ${DateFormat('dd MMM yyyy').format(_dateOfEnrollment!)}',
            onPick: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _dateOfEnrollment ?? DateTime(2000),
                firstDate: DateTime(1980),
                lastDate: DateTime.now(),
              );
              if (d != null) setState(() => _dateOfEnrollment = d);
            },
          ),
          _gap(),
          _dropdownList<String>(
            label: 'State Bar Council *',
            value: _stateBarCouncil,
            items: _stateBarCouncils,
            onChanged: (v) => setState(() => _stateBarCouncil = v),
          ),
          _gap(),
          _field('Bar Association Name *', LucideIcons.building,
              _barAssociationController),
          _gap(),
          _field(
            'Years of Practice *',
            LucideIcons.briefcase,
            _yearsOfPracticeController,
            keyboardType: TextInputType.number,
          ),
          _gap(),
          _dropdownList<String>(
            label: 'Primary Area of Practice *',
            value: _areaOfPractice,
            items: _practiceAreas,
            onChanged: (v) => setState(() => _areaOfPractice = v),
          ),
        ],
      ),
    );
  }

  Step _buildStep3ContactOffice() {
    return Step(
      title: const Text('Contact & Office',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Address, contact number, email'),
      isActive: _currentStep >= 2,
      state: _currentStep > 2 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Chamber / Office Address *', LucideIcons.mapPin,
              _chamberAddressController,
              maxLines: 3),
          _gap(),
          _field('Contact Number *', LucideIcons.phone,
              _contactNumberController,
              keyboardType: TextInputType.phone),
          _gap(),
          _field('Professional Email *', LucideIcons.mail,
              _professionalEmailController,
              keyboardType: TextInputType.emailAddress),
        ],
      ),
    );
  }

  Step _buildStep4Identification() {
    return Step(
      title: const Text('Identification',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Aadhaar or PAN (at least one required)'),
      isActive: _currentStep >= 3,
      state: _currentStep > 3 ? StepState.complete : StepState.indexed,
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

  Step _buildStep5Documents() {
    return Step(
      title: const Text('Upload Documents',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('PDF or JPEG · Max 250 KB each'),
      isActive: _currentStep >= 4,
      state: _currentStep > 4 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _docTile('Bar Council Enrollment Certificate (Sanad) *',
              _sanadFile, 'sanad'),
          _gap(),
          _docTile('Identity Proof (Aadhaar / PAN scan) *',
              _identityProofFile, 'identityProof'),
          _gap(),
          _docTile('Passport Photograph *', _photographFile, 'photograph'),
          _gap(),
          _docTile('Chamber / Office Address Proof (Optional)',
              _chamberProofFile, 'chamberProof', required: false),
          const SizedBox(height: 8),
          _sizeNote(),
        ],
      ),
    );
  }

  Step _buildStep6Declaration() {
    return Step(
      title: const Text('Declaration',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Confirm accuracy of submitted information'),
      isActive: _currentStep >= 5,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue.shade200),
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
            activeColor: const Color(0xFF1E293B),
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

  Widget _readOnlyField(String label, IconData icon, String value) {
    return TextField(
      readOnly: true,
      controller: TextEditingController(text: value),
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
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
      isExpanded: true,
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
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: file != null
            ? Colors.green.shade50
            : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: file != null ? Colors.green.shade300 : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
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
                    required ? 'Required' : 'Optional',
                    style: TextStyle(
                        color: required
                            ? Colors.orange.shade700
                            : Colors.grey.shade500,
                        fontSize: 11),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              file != null ? LucideIcons.checkCircle : LucideIcons.upload,
              color: file != null ? Colors.green : Colors.grey.shade500,
            ),
            onPressed: () => _pickFile(docKey),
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
