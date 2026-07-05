import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';

class RetiredJudgeRegistrationScreen extends StatefulWidget {
  const RetiredJudgeRegistrationScreen({super.key});

  @override
  State<RetiredJudgeRegistrationScreen> createState() =>
      _RetiredJudgeRegistrationScreenState();
}

class _RetiredJudgeRegistrationScreenState
    extends State<RetiredJudgeRegistrationScreen> {
  int _currentStep = 0;
  bool _isLoading = false;
  BuildContext? _dialogContext;

  // ─── Step 1: Personal Details ─────────────────────────────────────────────
  final _fullNameController = TextEditingController();
  DateTime? _dateOfBirth;
  String _gender = 'Male';

  // ─── Step 2: Judicial Service ─────────────────────────────────────────────
  String? _lastCourtType;
  final _lastCourtNameController = TextEditingController();
  final _lastDesignationController = TextEditingController();
  String? _jurisdictionState;
  final _retirementYearController = TextEditingController();
  final _totalServiceYearsController = TextEditingController();
  String? _judicialSpecialisation;

  // ─── Step 3: Post-Retirement (optional) ──────────────────────────────────
  final _postRetirementRoleController = TextEditingController();
  final _affiliatedOrganisationController = TextEditingController();

  // ─── Step 4: Contact & Office ─────────────────────────────────────────────
  final _correspondenceAddressController = TextEditingController();
  final _contactNumberController = TextEditingController();
  final _professionalEmailController = TextEditingController();

  // ─── Step 5: Identification ───────────────────────────────────────────────
  final _aadhaarController = TextEditingController();
  final _panController = TextEditingController();

  // ─── Step 6: Documents ───────────────────────────────────────────────────
  _PickedFile? _retirementOrderFile;
  _PickedFile? _serviceCertFile;
  _PickedFile? _identityProofFile;
  _PickedFile? _photographFile;
  _PickedFile? _commendationFile; // optional

  // ─── Step 7: Declaration ─────────────────────────────────────────────────
  bool _declarationAgreed = false;
  DateTime? _declarationDate;
  final _declarationPlaceController = TextEditingController();

  static const _courtTypes = [
    'Supreme Court of India',
    'High Court',
    'District & Sessions Court',
    'Family Court',
    'Magistrate Court',
    'Civil Court',
    'Other',
  ];

  static const _indianStates = [
    'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chhattisgarh',
    'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jharkhand', 'Karnataka',
    'Kerala', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya',
    'Mizoram', 'Nagaland', 'Odisha', 'Punjab', 'Rajasthan', 'Sikkim',
    'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand',
    'West Bengal', 'Delhi', 'Other',
  ];

  static const _judicialSpecialisations = [
    'Family Law', 'Civil Law', 'Criminal Law', 'Constitutional Law',
    'Property Law', 'Revenue Law', 'Service Law', 'Other',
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
    _lastCourtNameController.dispose();
    _lastDesignationController.dispose();
    _retirementYearController.dispose();
    _totalServiceYearsController.dispose();
    _postRetirementRoleController.dispose();
    _affiliatedOrganisationController.dispose();
    _correspondenceAddressController.dispose();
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
        case 'retirementOrder':
          _retirementOrderFile = picked;
          break;
        case 'serviceCert':
          _serviceCertFile = picked;
          break;
        case 'identityProof':
          _identityProofFile = picked;
          break;
        case 'photograph':
          _photographFile = picked;
          break;
        case 'commendation':
          _commendationFile = picked;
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
        if (_lastCourtType == null) {
          return 'Please select the type of court you last served in.';
        }
        if (_lastCourtNameController.text.trim().isEmpty) {
          return 'Please enter the name of the court.';
        }
        if (_lastDesignationController.text.trim().isEmpty) {
          return 'Please enter your last designation.';
        }
        if (_jurisdictionState == null) {
          return 'Please select your state/jurisdiction.';
        }
        if (_retirementYearController.text.trim().isEmpty) {
          return 'Please enter your year of retirement.';
        }
        if (_totalServiceYearsController.text.trim().isEmpty) {
          return 'Please enter your total years of judicial service.';
        }
        if (_judicialSpecialisation == null) {
          return 'Please select your judicial specialisation.';
        }
        break;
      case 3:
        if (_correspondenceAddressController.text.trim().isEmpty) {
          return 'Please enter your correspondence address.';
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
        if (_retirementOrderFile == null) {
          return 'Please upload your Retirement / Superannuation Order.';
        }
        if (_serviceCertFile == null) {
          return 'Please upload your Service Certificate.';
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

      if (_retirementOrderFile != null) {
        docUrls['retirementOrder'] = await fs.uploadAdvisorApplicationFile(
          uid, 'retirementOrder', _retirementOrderFile!.bytes,
          _retirementOrderFile!.contentType,
        );
      }
      if (_serviceCertFile != null) {
        docUrls['serviceCert'] = await fs.uploadAdvisorApplicationFile(
          uid, 'serviceCert', _serviceCertFile!.bytes,
          _serviceCertFile!.contentType,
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
      if (_commendationFile != null) {
        docUrls['commendation'] = await fs.uploadAdvisorApplicationFile(
          uid, 'commendation', _commendationFile!.bytes,
          _commendationFile!.contentType,
        );
      }

      _updateProgressDialog('Saving application…');

      await fs.submitAdvisorApplication(uid, {
        'userRole': 'retired_judge',
        'fullName': _fullNameController.text.trim(),
        'dateOfBirth': _dateOfBirth?.toIso8601String(),
        'gender': _gender,
        'lastCourtType': _lastCourtType,
        'lastCourtName': _lastCourtNameController.text.trim(),
        'lastDesignation': _lastDesignationController.text.trim(),
        'jurisdictionState': _jurisdictionState,
        'retirementYear':
            int.tryParse(_retirementYearController.text.trim()) ?? 0,
        'totalYearsOfService':
            int.tryParse(_totalServiceYearsController.text.trim()) ?? 0,
        'judicialSpecialisation': _judicialSpecialisation,
        'postRetirementRole': _postRetirementRoleController.text.trim(),
        'affiliatedOrganisation':
            _affiliatedOrganisationController.text.trim(),
        'correspondenceAddress': _correspondenceAddressController.text.trim(),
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
              const CircularProgressIndicator(color: Color(0xFFD97706)),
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
          'Retired Judge Credentials',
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
                    backgroundColor: const Color(0xFFD97706),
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
            _buildStep2JudicialService(),
            _buildStep3PostRetirement(),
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
          _field('Full Name (as on service records) *', LucideIcons.user,
              _fullNameController),
          _gap(),
          _datePicker(
            label: _dateOfBirth == null
                ? 'Date of Birth *'
                : 'DOB: ${DateFormat('dd MMM yyyy').format(_dateOfBirth!)}',
            onPick: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _dateOfBirth ?? DateTime(1960),
                firstDate: DateTime(1940),
                lastDate: DateTime.now().subtract(const Duration(days: 9125)),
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

  Step _buildStep2JudicialService() {
    return Step(
      title: const Text('Judicial Service Details',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Court, designation, retirement, service years'),
      isActive: _currentStep >= 1,
      state: _currentStep > 1 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _dropdownList<String>(
            label: 'Last Court Type *',
            value: _lastCourtType,
            items: _courtTypes,
            onChanged: (v) => setState(() => _lastCourtType = v),
          ),
          _gap(),
          _field('Last Court Name *', LucideIcons.landmark,
              _lastCourtNameController),
          _gap(),
          _field('Last Designation *', LucideIcons.briefcase,
              _lastDesignationController,
              hint: 'e.g. District Judge, Additional Sessions Judge'),
          _gap(),
          _dropdownList<String>(
            label: 'State / Jurisdiction *',
            value: _jurisdictionState,
            items: _indianStates,
            onChanged: (v) => setState(() => _jurisdictionState = v),
          ),
          _gap(),
          _field('Year of Retirement *', LucideIcons.calendar,
              _retirementYearController,
              keyboardType: TextInputType.number),
          _gap(),
          _field('Total Years of Judicial Service *', LucideIcons.clock,
              _totalServiceYearsController,
              keyboardType: TextInputType.number),
          _gap(),
          _dropdownList<String>(
            label: 'Judicial Specialisation *',
            value: _judicialSpecialisation,
            items: _judicialSpecialisations,
            onChanged: (v) => setState(() => _judicialSpecialisation = v),
          ),
        ],
      ),
    );
  }

  Step _buildStep3PostRetirement() {
    return Step(
      title: const Text('Post-Retirement (Optional)',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Current role or affiliation, if any'),
      isActive: _currentStep >= 2,
      state: _currentStep > 2 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field(
            'Current Role (Optional)',
            LucideIcons.briefcase,
            _postRetirementRoleController,
            hint: 'e.g. Mediator, Arbitrator, Legal Consultant',
          ),
          _gap(),
          _field(
            'Affiliated Organisation (Optional)',
            LucideIcons.building,
            _affiliatedOrganisationController,
            hint: 'e.g. Mediation Centre, Law Firm',
          ),
        ],
      ),
    );
  }

  Step _buildStep4ContactOffice() {
    return Step(
      title: const Text('Contact Details',
          style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('Correspondence address, contact, email'),
      isActive: _currentStep >= 3,
      state: _currentStep > 3 ? StepState.complete : StepState.indexed,
      content: Column(
        children: [
          _field('Correspondence Address *', LucideIcons.mapPin,
              _correspondenceAddressController,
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
          _docTile('Retirement / Superannuation Order *',
              _retirementOrderFile, 'retirementOrder'),
          _gap(),
          _docTile('Service Certificate *', _serviceCertFile, 'serviceCert'),
          _gap(),
          _docTile('Identity Proof (Aadhaar / PAN scan) *', _identityProofFile,
              'identityProof'),
          _gap(),
          _docTile('Passport Photograph *', _photographFile, 'photograph'),
          _gap(),
          _docTile('Commendation / Award (Optional)', _commendationFile,
              'commendation',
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
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade300),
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
            activeColor: const Color(0xFFD97706),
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
    String? hint,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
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
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: file != null ? Colors.amber.shade50 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: file != null ? Colors.amber.shade300 : Colors.grey.shade200,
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
                        color: Colors.amber.shade700,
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
              color: file != null ? Colors.amber.shade700 : Colors.grey.shade500,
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
