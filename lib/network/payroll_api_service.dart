import 'dart:io';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_app/network/odoo_service.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';

class PayrollApiService {
  final OdooService _odooService;

  OdooService get odooService => _odooService;

  PayrollApiService(this._odooService);

  String? _extractDownloadUrl(dynamic response) {
    if (response is String && response.isNotEmpty) {
      if (response.startsWith('/') || response.startsWith('http') || response.startsWith('JVBERi')) {
        return response;
      }
      return null;
    }

    if (response is Map) {
      if (response.containsKey('url')) {
        final url = response['url'];
        if (url is String && url.isNotEmpty) {
          return url;
        }
      }

      if (response.containsKey('result')) {
        final result = response['result'];
        if (result is String && result.isNotEmpty) {
          if (result.startsWith('/') || result.startsWith('http') || result.startsWith('JVBERi')) {
            return result;
          }
        }
        if (result is Map) {
          final resultUrl = result['url'];
          if (resultUrl is String && resultUrl.isNotEmpty) {
            return resultUrl;
          }
        }
      }

      for (final value in response.values) {
        if (value is String && value.isNotEmpty) {
          if (value.startsWith('/') || value.startsWith('http') || value.startsWith('JVBERi')) {
            return value;
          }
        }
        if (value is Map) {
          final nestedUrl = value['url'];
          if (nestedUrl is String && nestedUrl.isNotEmpty) {
            return nestedUrl;
          }
        }
      }
    }

    return null;
  }

  bool _isSuccessfulDownloadResponse(dynamic response) {
    if (response == null) {
      return false;
    }
    if (response is bool) {
      return response;
    }
    if (response is String) {
      return response.isNotEmpty;
    }
    if (response is List) {
      return response.isNotEmpty;
    }
    if (response is Map) {
      return _extractDownloadUrl(response) != null || response.containsKey('result') || response.containsKey('url');
    }
    return true;
  }

  Future<Map<String, dynamic>?> fetchLatestPayslipDetails(int employeeId) async {
    debugPrint('PayrollApiService: fetchLatestPayslipDetails employeeId=$employeeId');
    try {
      final payslips = await _odooService.executeModelMethod(
        'hr.payslip',
        'search_read',
        [],
        kwargs: {
          'domain': [
            ['employee_id', '=', employeeId],
            ['state', '!=', 'cancel'],
          ],
          'fields': ['id', 'name', 'line_ids', 'date_from', 'date_to'],
          'order': 'date_to desc',
          'limit': 1,
        },
        silent: true,
      );

      if (payslips is List && payslips.isNotEmpty) {
        final payslip = Map<String, dynamic>.from(payslips.first as Map);
        final lineIds = payslip['line_ids'] as List<dynamic>? ?? [];
        if (lineIds.isNotEmpty) {
          final lines = await _odooService.executeModelMethod(
            'hr.payslip.line',
            'search_read',
            [],
            kwargs: {
              'domain': [
                ['id', 'in', lineIds],
              ],
              'fields': ['name', 'code', 'total', 'category_id', 'appears_on_payslip'],
            },
            silent: true,
          );
          if (lines is List) {
            payslip['lines'] = lines.where((l) => l['appears_on_payslip'] != false).toList();
          }
        }
        return payslip;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> fetchEmployeeContractDetails(int employeeId) async {
    debugPrint('PayrollApiService: fetchEmployeeContractDetails employeeId=$employeeId');
    try {
      final contracts = await _odooService.executeModelMethod(
        'hr.contract',
        'search_read',
        [],
        kwargs: {
          'domain': [
            ['employee_id', '=', employeeId],
          ],
          'fields': ['id', 'wage', 'name', 'state'],
          'order': 'id desc',
          'limit': 1,
        },
        silent: true,
      );
      if (contracts is List && contracts.isNotEmpty) {
        return Map<String, dynamic>.from(contracts.first as Map);
      }
    } catch (e) {
      debugPrint('Error fetching employee contract details: $e');
    }
    return null;
  }

  static Future<PayrollApiService> create() async {
    final prefs = SharedPref();
    final baseUrl = await prefs.getString('baseUrl');
    final db = await prefs.getString('db');
    final sessionData = await prefs.getObject('session');

    if (baseUrl == null || db == null || sessionData == null) {
      throw Exception("Missing session data. Please log in again.");
    }

    final session = OdooSession(
      id: sessionData['id']?.toString() ?? '',
      userId: sessionData['userId'] is int
          ? sessionData['userId']
          : int.parse(sessionData['userId']?.toString() ?? '0'),
      partnerId: sessionData['partnerId'] is int
          ? sessionData['partnerId']
          : int.parse(sessionData['partnerId']?.toString() ?? '0'),
      companyId: sessionData['companyId'] is int
          ? sessionData['companyId']
          : int.parse(sessionData['companyId']?.toString() ?? '0'),
      allowedCompanies: const <Company>[],
      userLogin: sessionData['userLogin']?.toString() ?? '',
      userName: sessionData['userName']?.toString() ?? '',
      userLang: sessionData['userLang']?.toString() ?? "en_US",
      userTz: sessionData['userTz']?.toString() ?? "UTC",
      isSystem: sessionData['isSystem'] is bool ? sessionData['isSystem'] : false,
      dbName: sessionData['dbName']?.toString() ?? db,
      serverVersion: sessionData['serverVersion']?.toString() ?? "",
    );

    final odooService = OdooService(baseUrl, session: session);
    return PayrollApiService(odooService);
  }

  // ==========================================
  // 1. IT Declarations (emp.it.declaration)
  // ==========================================

  Future<List<dynamic>> fetchItDeclarations(int employeeId) async {
    debugPrint('PayrollApiService: fetchItDeclarations employeeId=$employeeId');
    final response = await _odooService.executeModelMethod(
      'emp.it.declaration',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['employee_id', '=', employeeId],
        ],
        'fields': [
          'id',
          'employee_id',
          'period_id',
          'total_investment',
          'return_reason',
          'house_rent_costing_id',
          'tax_regime',
          'state',
        ],
      },
    );
    return response is List ? response : [];
  }

  Future<int> createItDeclaration(Map<String, dynamic> vals) async {
    debugPrint('PayrollApiService: createItDeclaration vals=$vals');
    final response = await _odooService.executeModelMethod(
      'emp.it.declaration',
      'create',
      [vals],
    );
    return response is int ? response : (response is List && response.isNotEmpty ? response[0] as int : 0);
  }
  
  Future<bool> downloadItDeclaration(int declarationId, Map<String, dynamic> vals) async {
    debugPrint('PayrollApiService: downloadItDeclaration id=$declarationId vals=$vals');
    final response = await _odooService.executeModelMethod(
      'emp.it.declaration',
      'action_download_submission_pdf',
      [[declarationId]],
    );
    final isSuccessful = _isSuccessfulDownloadResponse(response);
    debugPrint('PayrollApiService: downloadItDeclaration responseType=${response.runtimeType} result=$isSuccessful');
    return isSuccessful;
  }

  Future<bool> writeItDeclaration(int declarationId, Map<String, dynamic> vals) async {
    debugPrint('PayrollApiService: writeItDeclaration id=$declarationId vals=$vals');
    final response = await _odooService.executeModelMethod(
      'emp.it.declaration',
      'write',
      [[declarationId], vals],
    );
    return response == true;
  }

  Future<bool> unlinkItDeclaration(int declarationId) async {
    debugPrint('PayrollApiService: unlinkItDeclaration id=$declarationId');
    final response = await _odooService.executeModelMethod(
      'emp.it.declaration',
      'unlink',
      [[declarationId]],
    );
    return response == true;
  }

  Future<dynamic> toggleSectionVisibility(int declarationId) async {
    debugPrint('PayrollApiService: toggleSectionVisibility id=$declarationId');
    return await _odooService.executeModelMethod(
      'emp.it.declaration',
      'toggle_section_visibility',
      [[declarationId]],
    );
  }

  Future<bool> submitItDeclaration(int declarationId) async {
    debugPrint('PayrollApiService: submitItDeclaration id=$declarationId');
    await _odooService.executeModelMethod(
      'emp.it.declaration',
      'action_submit',
      [[declarationId]],
    );
    return true;
  }

  Future<bool> returnItDeclarationToDraft(int declarationId, String returnReason) async {
    debugPrint('PayrollApiService: returnItDeclarationToDraft id=$declarationId reason=$returnReason');
    await _odooService.executeModelMethod(
      'emp.it.declaration',
      'action_return_to_draft',
      [[declarationId]],
      kwargs: {
        'context': {'return_reason': returnReason}
      }
    );
    return true;
  }

  Future<String> downloadSubmissionPdf(int declarationId) async {
    debugPrint('PayrollApiService: downloadSubmissionPdf id=$declarationId');
    
    // 1. Try to invoke action_download_submission_pdf directly
    try {
      final response = await _odooService.executeModelMethod(
        'emp.it.declaration',
        'action_download_submission_pdf',
        [[declarationId]],
      );
      if (response is Map) {
        if (response['type'] == 'ir.actions.report' && response.containsKey('report_name')) {
          final reportName = response['report_name'];
          final reportUrl = '/report/pdf/$reportName/$declarationId';
          debugPrint('Generated Odoo report URL: $reportUrl');
          return reportUrl;
        }
        if (response.containsKey('url')) {
          return response['url'] as String;
        }
      }
      final extracted = _extractDownloadUrl(response);
      if (extracted != null && extracted.isNotEmpty) {
        return extracted;
      }
    } catch (e) {
      debugPrint('action_download_submission_pdf failed: $e');
    }

    // 2. Try _render_qweb_pdf as secondary option
    try {
      final response = await _odooService.executeModelMethod(
        'ir.actions.report', '_render_qweb_pdf',
        ['emp_it_declaration.action_report_it_tax_statement', [declarationId]],
      );
      final downloadUrl = _extractDownloadUrl(response);
      if (downloadUrl != null && downloadUrl.isNotEmpty) {
        return downloadUrl;
      }
    } catch (e) {
      debugPrint('_render_qweb_pdf failed: $e');
    }

    // 3. Fallback: Search in ir.attachment for this declaration record
    try {
      debugPrint('Searching ir.attachment for res_model=emp.it.declaration, res_id=$declarationId');
      final attachments = await _odooService.executeModelMethod(
        'ir.attachment',
        'search_read',
        [],
        kwargs: {
          'domain': [
            ['res_model', '=', 'emp.it.declaration'],
            ['res_id', '=', declarationId],
          ],
          'fields': ['id', 'name', 'url', 'datas'],
          'limit': 1,
        },
      );
      if (attachments is List && attachments.isNotEmpty) {
        final attachment = attachments.first;
        final datas = attachment['datas'];
        if (datas is String && datas.isNotEmpty && datas != 'false') {
          return datas;
        }
        final attachmentId = attachment['id'] as int;
        return '/web/content/$attachmentId?download=true';
      }
    } catch (e) {
      debugPrint('Fallback search in ir.attachment failed: $e');
    }

    return '';
  }

  // ==========================================
  // 2. Payslip Download Wizard (employee.payslip.download.wizard)
  // ==========================================

  Future<List<dynamic>> fetchPayrollPeriods() async {
    final response = await _odooService.executeModelMethod(
      'payroll.period',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    if (response is List) {
      final List<dynamic> list = List<dynamic>.from(response);
      list.sort((a, b) {
        final aId = a['id'] as int? ?? 0;
        final bId = b['id'] as int? ?? 0;
        return bId.compareTo(aId);
      });
      return list;
    }
    return [];
  }

  Future<List<dynamic>> fetchPeriodLines(int periodId) async {
    final response = await _odooService.executeModelMethod(
      'payroll.period.line',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['period_id', '=', periodId]
        ],
        'fields': ['id', 'name'],
      },
    );
    if (response is List) {
      final List<dynamic> list = List<dynamic>.from(response);
      list.sort((a, b) {
        final aId = a['id'] as int? ?? 0;
        final bId = b['id'] as int? ?? 0;
        return bId.compareTo(aId);
      });
      return list;
    }
    return [];
  }

  Future<Map<String, dynamic>> createPayslipDownloadWizard(Map<String, dynamic> vals) async {
    debugPrint('PayrollApiService: createPayslipDownloadWizard vals=$vals');
    final Map<String, dynamic> updatedVals = Map<String, dynamic>.from(vals);
    if (!updatedVals.containsKey('employee_id') || updatedVals['employee_id'] == null || updatedVals['employee_id'] == 0) {
      final prefs = SharedPref();
      final empIdStr = await prefs.getString('employee_id');
      if (empIdStr != null && empIdStr.isNotEmpty) {
        final empId = int.tryParse(empIdStr);
        if (empId != null && empId > 0) {
          updatedVals['employee_id'] = empId;
        }
      }
    }
    final wizardId = await _odooService.executeModelMethod(
      'employee.payslip.download.wizard',
      'create',
      [updatedVals],
    );

    if (wizardId is int) {
      // Read computed payslip count
      final readRes = await _odooService.executeModelMethod(
        'employee.payslip.download.wizard',
        'read',
        [[wizardId]],
        kwargs: {
          'fields': ['id', 'payslip_count', 'employee_id', 'download_type', 'period_id', 'period_line']
        }
      );
      if (readRes is List && readRes.isNotEmpty) {
        return readRes[0] as Map<String, dynamic>;
      }
    }
    return {};
  }

  Future<String> actionDownloadPayslips(int wizardId) async {
    debugPrint('PayrollApiService: actionDownloadPayslips wizardId=$wizardId');
    final response = await _odooService.executeModelMethod(
      'employee.payslip.download.wizard',
      'action_download_payslips',
      [[wizardId]],
    );
    // Usually returns action dict with URL or binary string
    if (response is Map && response.containsKey('url')) {
      return response['url'] as String;
    }
    return response is String ? response : '';
  }

  // ==========================================
  // 3. IT Tax Statement Wizard (it.tax.statement.wizard)
  // ==========================================

  Future<Map<String, dynamic>> createTaxStatementWizard(Map<String, dynamic> vals) async {
    debugPrint('PayrollApiService: createTaxStatementWizard vals=$vals');
    final wizardId = await _odooService.executeModelMethod(
      'it.tax.statement.wizard',
      'create',
      [vals],
    );

    if (wizardId is int) {
      final readRes = await _odooService.executeModelMethod(
        'it.tax.statement.wizard',
        'read',
        [[wizardId]],
        kwargs: {
          'fields': [
            'id', 'employee_id', 'contract_id', 'taxpayer_age', 
            'residential_status', 'parent_age', 'emp_doj', 
            'period_id', 'period_line', 'tax_regime'
          ]
        }
      );
      if (readRes is List && readRes.isNotEmpty) {
        return readRes[0] as Map<String, dynamic>;
      }
    }
    return {};
  }

  Future<Map<String, dynamic>> checkRegimeComparison(int wizardId) async {
    debugPrint('PayrollApiService: checkRegimeComparison wizardId=$wizardId');
    final response = await _odooService.executeModelMethod(
      'it.tax.statement.wizard',
      'action_check_regime_comparison',
      [[wizardId]],
    );
    if (response is Map<String, dynamic>) {
      return response;
    }
    // Alternatively read comparison fields if computed
    final readRes = await _odooService.executeModelMethod(
      'it.tax.statement.wizard',
      'read',
      [[wizardId]],
      kwargs: {
        'fields': [
          'taxable_old', 'taxable_new',
          'tax_old', 'tax_new',
          'beneficial_regime', 'regime_difference'
        ]
      }
    );
    if (readRes is List && readRes.isNotEmpty) {
      return readRes[0] as Map<String, dynamic>;
    }
    return {};
  }

  Future<String> generateTaxReport(int wizardId) async {
    debugPrint('PayrollApiService: generateTaxReport wizardId=$wizardId');
    final response = await _odooService.executeModelMethod(
      'it.tax.statement.wizard',
      'action_generate_report',
      [[wizardId]],
    );
    if (response is Map && response.containsKey('url')) {
      return response['url'] as String;
    }
    return response is String ? response : '';
  }

  Future<String> generateComparisonReport(int wizardId) async {
    debugPrint('PayrollApiService: generateComparisonReport wizardId=$wizardId');
    final response = await _odooService.executeModelMethod(
      'it.tax.statement.wizard',
      'action_generate_comparison_report',
      [[wizardId]],
    );
    if (response is Map && response.containsKey('url')) {
      return response['url'] as String;
    }
    return response is String ? response : '';
  }

  Future<String> downloadAndOpenFile(String urlPath, {String? defaultFileName}) async {
    debugPrint('PayrollApiService: downloadAndOpenFile urlPath=${urlPath.length > 200 ? urlPath.substring(0, 200) + '...' : urlPath}');
    if (urlPath.isEmpty) throw Exception('URL path is empty');

    Uint8List? fileBytes;

    // Check if urlPath is actually a raw base64 data stream (e.g. from Odoo attachment)
    if (urlPath.startsWith('JVBERi') || (!urlPath.startsWith('/') && !urlPath.startsWith('http') && urlPath.length > 100)) {
      try {
        final cleaned = urlPath.trim().replaceAll(RegExp(r'\s+'), '');
        final actualBase64 = cleaned.contains(',') ? cleaned.split(',').last : cleaned;
        fileBytes = base64Decode(actualBase64);
        debugPrint('Decoded raw base64 PDF bytes (${fileBytes.length} bytes)');
      } catch (e) {
        debugPrint('Failed to decode raw base64 data stream: $e');
      }
    }

    String? model;
    int? recordId;
    String? fieldName;

    try {
      final pathRegex = RegExp(r'\/web\/content\/([a-zA-Z0-9\._]+)\/(\d+)\/([a-zA-Z0-9\_]+)');
      final pathMatch = pathRegex.firstMatch(urlPath);
      if (pathMatch != null) {
        model = pathMatch.group(1);
        recordId = int.tryParse(pathMatch.group(2) ?? '');
        fieldName = pathMatch.group(3);
      } else {
        final uri = Uri.parse(urlPath);
        model = uri.queryParameters['model'];
        recordId = int.tryParse(uri.queryParameters['id'] ?? '');
        fieldName = uri.queryParameters['field'];
      }
    } catch (e) {
      debugPrint('Failed to parse URL for RPC download: $e');
    }


    if (model != null && recordId != null && fieldName != null) {
      debugPrint('Attempting RPC read for model: $model, id: $recordId, field: $fieldName');
      try {
        final readRes = await _odooService.executeModelMethod(
          model,
          'read',
          [[recordId]],
          kwargs: {
            'fields': [fieldName],
          },
        );
        if (readRes is List && readRes.isNotEmpty) {
          final datas = readRes[0][fieldName];
          if (datas is String && datas.isNotEmpty && datas != "false") {
            final cleanedDatas = datas.trim().replaceAll(RegExp(r'\s+'), '');
            final actualBase64 = cleanedDatas.contains(',') ? cleanedDatas.split(',').last : cleanedDatas;
            fileBytes = base64Decode(actualBase64);
          }
        }
      } catch (e) {
        debugPrint('RPC read failed, falling back to HTTP download: $e');
      }
    }

    if (fileBytes == null) {
      final prefs = SharedPref();
      final sobj = await prefs.getObject('session');
      final baseUrl = await prefs.getString('baseUrl');
      if (baseUrl == null || sobj == null) throw Exception('Not logged in / Session not found');
      final session = OdooSession.fromJson(sobj);

      String fullUrl = urlPath;
      if (!fullUrl.startsWith('http')) {
        fullUrl = baseUrl + (urlPath.startsWith('/') ? '' : '/') + urlPath;
      }

      final uri = Uri.parse(fullUrl);
      final response = await http.get(
        uri,
        headers: {
          'Cookie': 'session_id=${session.id}',
        },
      );
      if (response.statusCode == 200) {
        fileBytes = response.bodyBytes;
      } else {
        throw Exception('Failed to download file (HTTP status ${response.statusCode})');
      }
    }

    final downloadDir = await _getBestDownloadDirectory();
    String fileName = defaultFileName ?? 'downloaded_file';
    if (urlPath.contains('.zip') || fileName.endsWith('.zip')) {
      if (!fileName.endsWith('.zip')) fileName += '.zip';
    } else if (urlPath.contains('.pdf') || fileName.endsWith('.pdf')) {
      if (!fileName.endsWith('.pdf')) fileName += '.pdf';
    } else {
      fileName += '.pdf';
    }

    final file = File('${downloadDir.path}/$fileName');
    await file.writeAsBytes(fileBytes);
    debugPrint('Saved file to ${file.path}, opening...');
    final openRes = await OpenFile.open(file.path);
    if (openRes.type != ResultType.done) {
      if (openRes.type == ResultType.noAppToOpen) {
        debugPrint('File saved to ${file.path} but no app found to open it.');
        return file.path;
      }
      throw Exception('Could not open file: ${openRes.message}');
    }
    return file.path;
  }

  Future<Directory> _getBestDownloadDirectory() async {
    if (Platform.isAndroid) {
      // Use the app's external files directory to avoid Scoped Storage / Permission issues on Android 10+
      try {
        final extDir = await getExternalStorageDirectory();
        if (extDir != null) {
          return extDir;
        }
      } catch (e) {
        debugPrint('Failed to get external storage directory: $e');
      }
    } else if (Platform.isIOS) {
      // On iOS, use App Documents which can be made visible in Files app
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        return docsDir;
      } catch (e) {
        debugPrint('Failed to get ApplicationDocumentsDirectory: $e');
      }
    }

    return await getTemporaryDirectory();
  }

  Future<List<dynamic>> fetchEmployeePayslips(int employeeId) async {
    debugPrint('PayrollApiService: fetchEmployeePayslips employeeId=$employeeId');
    if (employeeId <= 0) {
      debugPrint('PayrollApiService: fetchEmployeePayslips invalid employeeId=$employeeId');
      return [];
    }
    try {
      final response = await _odooService.executeModelMethod(
        'hr.payslip',
        'search_read',
        [],
        kwargs: {
          'domain': [
            ['employee_id', '=', employeeId],
            ['state', '!=', 'cancel'],
          ],
          'fields': ['id', 'name', 'date_from', 'date_to', 'line_ids'],
          'order': 'date_to desc',
        },
        silent: true,
      );
      return response is List ? response : [];
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> fetchPayslipLines(Map<String, dynamic> payslip) async {
    debugPrint('PayrollApiService: fetchPayslipLines payslipId=${payslip['id']}');
    try {
      final lineIds = payslip['line_ids'] as List<dynamic>? ?? [];
      if (lineIds.isNotEmpty) {
        final lines = await _odooService.executeModelMethod(
          'hr.payslip.line',
          'search_read',
          [],
          kwargs: {
            'domain': [
              ['id', 'in', lineIds],
            ],
            'fields': ['name', 'code', 'total', 'category_id', 'appears_on_payslip'],
          },
          silent: true,
        );
        if (lines is List) {
          final updated = Map<String, dynamic>.from(payslip);
          updated['lines'] = lines.where((l) => l['appears_on_payslip'] != false).toList();
          return updated;
        }
      }
    } catch (e) {
      debugPrint('Error fetching payslip lines: $e');
    }
    return payslip;
  }
}
