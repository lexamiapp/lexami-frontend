import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class CnrCaseData {
  final String caseNumber;
  final String caseType;
  final String petitionerName;
  final String respondentName;
  final String courtName;
  final String district;
  final String state;
  final String caseStatus;
  final DateTime? nextHearingDate;
  final DateTime? lastHearingDate;

  CnrCaseData({
    required this.caseNumber,
    required this.caseType,
    required this.petitionerName,
    required this.respondentName,
    required this.courtName,
    required this.district,
    required this.state,
    required this.caseStatus,
    this.nextHearingDate,
    this.lastHearingDate,
  });

  factory CnrCaseData.fromEcourtsJson(Map<String, dynamic> json) {
    DateTime? parseDate(String? raw) {
      if (raw == null || raw.trim().isEmpty) return null;
      final cleaned = raw.trim();
      for (final fmt in ['dd-MM-yyyy', 'yyyy-MM-dd', 'dd/MM/yyyy', 'MM/dd/yyyy']) {
        try {
          return DateFormat(fmt).parseStrict(cleaned);
        } catch (_) {}
      }
      return null;
    }

    final details = (json['case_details'] as List?)?.isNotEmpty == true
        ? (json['case_details'] as List).first as Map<String, dynamic>
        : <String, dynamic>{};

    final petitioner = (json['petitioner_details'] as List?)?.isNotEmpty == true
        ? (json['petitioner_details'] as List).first['pet_name'] as String? ?? ''
        : '';

    final respondent = (json['respondent_details'] as List?)?.isNotEmpty == true
        ? (json['respondent_details'] as List).first['res_name'] as String? ?? ''
        : '';

    final history = (json['history_records'] as List?) ?? [];
    DateTime? nextHearing;
    DateTime? lastHearing;
    for (final h in history) {
      final d = parseDate(h['next_date'] as String?);
      if (d != null) {
        if (d.isAfter(DateTime.now())) {
          if (nextHearing == null || d.isBefore(nextHearing)) nextHearing = d;
        } else {
          if (lastHearing == null || d.isAfter(lastHearing)) lastHearing = d;
        }
      }
    }

    return CnrCaseData(
      caseNumber: details['case_no'] as String? ?? details['cino'] as String? ?? '',
      caseType: details['case_type'] as String? ?? '',
      petitionerName: petitioner,
      respondentName: respondent,
      courtName: details['court_name'] as String? ?? details['court_code'] as String? ?? '',
      district: details['dist_name'] as String? ?? '',
      state: details['state_name'] as String? ?? '',
      caseStatus: details['case_status'] as String? ?? '',
      nextHearingDate: nextHearing,
      lastHearingDate: lastHearing,
    );
  }
}

class EcourtsService {
  static const _baseUrl = 'https://services.ecourts.gov.in/ecourtindia_v6';

  static bool isValidCnr(String cnr) {
    final cleaned = cnr.trim().toUpperCase().replaceAll(RegExp(r'\s'), '');
    return cleaned.length >= 10 &&
        cleaned.length <= 20 &&
        RegExp(r'^[A-Z0-9]+$').hasMatch(cleaned);
  }

  static String webUrl(String cnr) =>
      '$_baseUrl/?p=casestatus/searchByCNRNumber&cino=${cnr.trim().toUpperCase()}';

  /// Returns null if the fetch fails for any reason (CAPTCHA, network, etc.).
  Future<CnrCaseData?> fetchByCnr(String cnr) async {
    final cleaned = cnr.trim().toUpperCase().replaceAll(RegExp(r'\s'), '');
    if (!isValidCnr(cleaned)) return null;

    try {
      // eCourts AJAX endpoint used by the mobile app
      final response = await http.post(
        Uri.parse('$_baseUrl/cases/searchByCNRNumber'),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Accept': 'application/json',
          'X-Requested-With': 'XMLHttpRequest',
          'Origin': _baseUrl,
          'Referer': '$_baseUrl/',
        },
        body: jsonEncode({'cino': cleaned, 'ajax_req': true}),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final body = response.body.trim();
        if (body.startsWith('{') || body.startsWith('[')) {
          final decoded = jsonDecode(body) as Map<String, dynamic>;
          return CnrCaseData.fromEcourtsJson(decoded);
        }
      }
    } catch (_) {}

    // Fallback: try alternate form-encoded endpoint
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/index.php'),
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'X-Requested-With': 'XMLHttpRequest',
        },
        body: 'p=casestatus%2FsearchByCNRNumber&cino=$cleaned&ajax_req=true',
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final body = response.body.trim();
        if (body.startsWith('{') || body.startsWith('[')) {
          final decoded = jsonDecode(body) as Map<String, dynamic>;
          return CnrCaseData.fromEcourtsJson(decoded);
        }
      }
    } catch (_) {}

    return null;
  }
}
