import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:flutter/material.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/utils/shared_pref.dart';
import 'package:flutter_app/features/auth/login/cubit/login_cubit.dart';
import 'package:flutter_app/features/auth/login/cubit/login_state.dart';
import 'package:flutter_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter_app/main.dart';
import 'package:flutter_app/routes.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class OdooService {
  static bool _isShowingSessionExpiredDialog = false;
  final String baseUrl;
  OdooClient _client;
  Set<String>? _supportedNotificationFields;

  OdooService(this.baseUrl, {OdooSession? session})
    : _client = OdooClient(baseUrl, sessionId: session);

  /// Sets the session for the Odoo client.
  void setSession(OdooSession session) {
    _client.close();
    _client = OdooClient(baseUrl, sessionId: session);
    // Clear cache when session/user changes
    _supportedNotificationFields = null;
  }

  void close() {
    _client.close();
  }

  /// Fetches the supported fields for the mail.notification model dynamically and caches them.
  Future<Set<String>> getSupportedNotificationFields() async {
    if (_supportedNotificationFields != null) {
      return _supportedNotificationFields!;
    }
    try {
      final response = await executeModelMethod(
        'mail.notification',
        'fields_get',
        [],
        kwargs: {
          'attributes': ['type'],
        },
        silent: true,
      );
      if (response is Map) {
        _supportedNotificationFields = response.keys.map((k) => k.toString()).toSet();
        debugPrint('OdooService: mail.notification supported fields detected: $_supportedNotificationFields');
      } else {
        _supportedNotificationFields = {};
      }
    } catch (e) {
      debugPrint('OdooService: fields_get for mail.notification failed: $e');
      _supportedNotificationFields = {};
    }
    return _supportedNotificationFields!;
  }

  /// Authenticates the user with the Odoo backend.
  Future<OdooSession> authenticate(
    String db,
    String username,
    String password,
  ) async {
    debugPrint('OdooService: authenticate db=$db username=$username');
    return _client.authenticate(db, username, password);
  }

  /// Fetches the employee record ID associated with a specific user ID.
  Future<List<dynamic>> getEmployeeRecordsForUser(int userId) async {
    debugPrint('OdooService: getEmployeeRecordsForUser userId=$userId');
    final response = await executeModelMethod(
      'hr.employee',
      'search_read',
      [],
      kwargs: {
        'context': {'bin_size': true},
        'domain': [
          ['user_id', '=', userId],
        ],
        'fields': ['id', 'department_id'],
      },
    );

    if (response == null || response is! List || response.isEmpty) {
      throw Exception('Employee not found for this user');
    }

    return response;
  }

  /// Fetches detailed employee information from the backend.
  Future<Map<String, dynamic>> fetchEmployeeDetails(
    int employeeId,
    int userId,
  ) async {
    debugPrint(
      'OdooService: fetchEmployeeDetails employeeId=$employeeId userId=$userId',
    );
    final response = await executeModelMethod(
      'hr.employee',
      'fetch_all_employees_info',
      [employeeId, userId],
      kwargs: {},
    );

    if (response == null || response is! Map<String, dynamic>) {
      throw Exception('Failed to fetch complete employee details');
    }

    return response;
  }

  /// Checks if the user belongs to the 'Internal User' group (group ID 96).
  Future<bool> isInternalUser(int userId) async {
    debugPrint('OdooService: isInternalUser userId=$userId');
    final response = await executeModelMethod(
      'res.users',
      'search_read',
      [],
      kwargs: {
        'context': {'bin_size': true},
        'domain': [
          ['id', '=', userId],
        ],
        'fields': ['groups_id'],
      },
    );

    if (response == null || response is! List || response.isEmpty) {
      return false;
    }

    final groups = response[0]['groups_id'] as List<dynamic>? ?? [];
    const internalUserGroupId = 96;
    final isInternal = groups.contains(internalUserGroupId);
    debugPrint('OdooService: isInternalUser=$isInternal');
    return isInternal;
  }

  /// Generic helper method to execute any Odoo model method using callKw.
  Future<dynamic> executeModelMethod(
    String model,
    String method,
    List<dynamic> args, {
    Map<String, dynamic>? kwargs,
    bool silent = false,
  }) async {
    debugPrint(
      'OdooService: executeModelMethod model=$model method=$method args=$args kwargs=$kwargs',
    );
    final payload = {
      'model': model,
      'method': method,
      'args': args,
      'kwargs': kwargs ?? {},
    };
    
    try {
      return await _client.callKw(payload);
    } catch (e) {
      String errorStr = e.toString().toLowerCase();
      if (!silent) {
        debugPrint('================ ODOO RPC EXCEPTION ================');
        debugPrint('Payload: $payload');
        debugPrint('Error: $e');
        debugPrint('====================================================');
      } else {
        debugPrint('OdooService: silent method call failed for $model.$method');
      }

      if (!silent && e is OdooSessionExpiredException) {
        _handleSessionExpired();
        rethrow;
      }

      if (!silent && (errorStr.contains('socketexception') || 
          errorStr.contains('connection refused') || 
          errorStr.contains('failed host lookup') || 
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('timeout'))) {
        
        if (navigatorKey.currentContext != null) {
          ScaffoldMessenger.of(navigatorKey.currentContext!).hideCurrentSnackBar();
          ScaffoldMessenger.of(navigatorKey.currentContext!).showSnackBar(
            SnackBar(
              content: const Text("Server is currently unavailable. Please check your connection or try again later."),
              backgroundColor: Colors.red.shade600,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
        }
        
        throw Exception("Server unavailable");
      }
      rethrow;
    }
  }

  /// Alternative way to call a method using a pre-built payload.
  Future<dynamic> callKw(Map<String, dynamic> payload) async {
    return executeModelMethod(
      payload['model'] as String,
      payload['method'] as String,
      payload['args'] as List<dynamic>,
      kwargs: payload['kwargs'] as Map<String, dynamic>?,
    );
  }

  /// Performs mobile check-in or check-out.
  Future<Map<String, dynamic>> mobileCheckInOut({
    required int employeeId,
    required bool isCheckIn,
    required double longitude,
    required double latitude,
    required String ipAddress,
  }) async {
    final response = await executeModelMethod(
      'hr.employee',
      'mobile_check_in_out',
      [employeeId, isCheckIn, longitude, latitude, ipAddress],
      kwargs: {},
    );

    if (response == null || response is! Map<String, dynamic>) {
      throw Exception('Failed to perform check in/out');
    }

    return response;
  }

  /// Fetches attendance records for a specific employee within a date range.
  Future<List<dynamic>> getAttendanceReport({
    required int employeeId,
    required DateTime fromDate,
    required DateTime toDate,
  }) async {
    final DateTime localStart = DateTime(fromDate.year, fromDate.month, fromDate.day);
    final DateTime localEnd = DateTime(toDate.year, toDate.month, toDate.day, 23, 59, 59);

    final String fromStr = localStart.toUtc().toIso8601String().replaceAll('T', ' ').substring(0, 19);
    final String toStr = localEnd.toUtc().toIso8601String().replaceAll('T', ' ').substring(0, 19);

    final response = await executeModelMethod(
      'hr.attendance',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['employee_id', '=', employeeId],
          ['check_in', '>=', fromStr],
          ['check_in', '<=', toStr],
        ],
        'fields': [
          'id',
          'check_in',
          'check_out',
          'worked_hours',
          'overtime_hours',
          'validated_overtime_hours',
          'overtime_status',
          'expected_hours',
          'resource_calendar_id',
          'in_mode',
          'out_mode',
          'in_latitude',
          'in_longitude',
          'out_latitude',
          'out_longitude'
        ],
        'order': 'check_in desc',
      },
    );

    return response is List ? response : [];
  }

  /// Fetches resume lines for a specific employee.
  Future<List<dynamic>> getResumeLines(int employeeId) async {
    final response = await executeModelMethod(
      'hr.resume.line',
      'search_read',
      [],
      kwargs: {
        'domain': [['employee_id', '=', employeeId]],
        'fields': [
          'id',
          'name',
          'line_type_id',
          'date_start',
          'date_end',
          'display_type',
          'description',
        ],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches skills for a specific employee.
  Future<List<dynamic>> getEmployeeSkills(int employeeId) async {
    final response = await executeModelMethod(
      'hr.employee.skill',
      'search_read',
      [],
      kwargs: {
        'domain': [['employee_id', '=', employeeId]],
        'fields': [
          'id',
          'skill_type_id',
          'skill_id',
          'skill_level_id',
          'level_progress',
          'color',
        ],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches leave requests for a specific employee.
  Future<List<dynamic>> fetchMyLeaves(int employeeId) async {
    final response = await executeModelMethod(
      'hr.leave',
      'search_read',
      [],
      kwargs: {
        'domain': [['employee_id', '=', employeeId]],
        'fields': [
          'id',
          'display_name',
          'holiday_status_id',
          'payslip_state',
          'request_date_from',
          'request_date_to',
          'duration_display',
          'name',
          'supported_attachment_ids',
          'request_unit_half',
          'request_date_from_period',
          'request_unit_hours',
          'request_hour_from',
          'request_hour_to',
          'working_schedule_name',
          'half_day_time_display',
          'state',
        ],
        'order': 'request_date_from desc',
      },
    );
    return response is List ? response : [];
  }

  /// Fetches public holidays from resource.calendar.leaves.
  Future<List<dynamic>> fetchHolidays({int? calendarId}) async {
    final List<dynamic> domain = [
      ['resource_id', '=', false],
    ];

    if (calendarId != null) {
      domain.insert(0, '|');
      domain.add(['calendar_id', '=', false]);
      domain.add(['calendar_id', '=', calendarId]);
    }

    final response = await executeModelMethod(
      'resource.calendar.leaves',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'name',
          'calendar_id',
          'date_from',
          'date_to',
          // 'work_entry_type_id',
        ],
        'order': 'date_from asc',
      },
    );
    return response is List ? response : [];
  }

  /// Fetches expenses for a specific employee.
  Future<List<dynamic>> fetchExpenses(int employeeId) async {
    final response = await executeModelMethod(
      'hr.expense',
      'search_read',
      [],
      kwargs: {
        'domain': [['employee_id', '=', employeeId]],
        'fields': [
          'id',
          'name',
          'product_id',
          'total_amount_currency',
          'currency_id',
          'tax_ids',
          'tax_amount_currency',
          'employee_id',
          'payment_mode',
          'vendor_id',
          'date',
          'description',
          'state',
        ],
        'order': 'date desc',
      },
    );
    return response is List ? response : [];
  }

  /// Creates a new expense.
  Future<int> createExpense(Map<String, dynamic> data) async {
    final sanitizedData = Map<String, dynamic>.from(data);
    sanitizedData.forEach((key, value) {
      if (value == null) {
        sanitizedData[key] = false;
      }
    });
    final response = await executeModelMethod(
      'hr.expense',
      'create',
      [sanitizedData],
    );
    return response is int ? response : 0;
  }

  /// Fetches products that can be used for expenses.
  Future<List<dynamic>> fetchExpenseProducts() async {
    final response = await executeModelMethod(
      'product.product',
      'search_read',
      [],
      kwargs: {
        'domain': [['can_be_expensed', '=', true]],
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches currencies.
  Future<List<dynamic>> fetchCurrencies() async {
    final response = await executeModelMethod(
      'res.currency',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name', 'symbol'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches taxes.
  Future<List<dynamic>> fetchTaxes() async {
    final response = await executeModelMethod(
      'account.tax',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name', 'amount'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches vendors.
  Future<List<dynamic>> fetchVendors() async {
    final response = await executeModelMethod(
      'res.partner',
      'search_read',
      [],
      kwargs: {
        'domain': ['|', ['supplier_rank', '>', 0], ['is_company', '=', true]],
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Submits expenses (creates expense sheet).
  Future<dynamic> actionSubmitExpenses(List<int> ids) async {
    return await executeModelMethod(
      'hr.expense',
      'action_submit_expenses',
      [ids],
    );
  }

  /// Uploads an attachment to an expense.
  Future<int> uploadAttachment({
    required String name,
    required String base64Content,
    required String resModel,
    required int resId,
  }) async {
    final response = await executeModelMethod(
      'ir.attachment',
      'create',
      [{
        'name': name,
        'datas': base64Content,
        'res_model': resModel,
        'res_id': resId,
      }],
    );
    return response is int ? response : 0;
  }

  /// Opens the split wizard for an expense.
  Future<dynamic> actionSplitWizard(int expenseId) async {
    return await executeModelMethod(
      'hr.expense',
      'action_split_wizard',
      [expenseId],
    );
  }

  /// Fetches available leave types.
  Future<List<dynamic>> fetchLeaveTypes({int? employeeId}) async {
    final response = await executeModelMethod(
      'hr.leave.type',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name', 'virtual_remaining_leaves', 'max_leaves'],
        'context': employeeId != null ? {'employee_id': employeeId} : {},
      },
    );
    debugPrint('OdooService: fetchLeaveTypes RAW RESPONSE: $response');
    return response is List ? response : [];
  }

  /// Creates a new leave request.
  Future<int> createLeaveRequest(Map<String, dynamic> data, {int? employeeId}) async {
    final sanitizedData = Map<String, dynamic>.from(data);
    sanitizedData.forEach((key, value) {
      if (value == null) {
        sanitizedData[key] = false;
      }
    });

    final Map<String, dynamic> contextMap = {
      'mail_create_nosubscribe': true,
    };
    final targetEmpId = employeeId ?? (sanitizedData['employee_id'] is int ? sanitizedData['employee_id'] as int : null);
    if (targetEmpId != null && targetEmpId > 0) {
      contextMap['employee_id'] = targetEmpId;
      contextMap['default_employee_id'] = targetEmpId;
    }
    if (sanitizedData['date_from'] != null && sanitizedData['date_from'] != false) {
      contextMap['default_date_from'] = sanitizedData['date_from'];
    }
    if (sanitizedData['date_to'] != null && sanitizedData['date_to'] != false) {
      contextMap['default_date_to'] = sanitizedData['date_to'];
    }

    try {
      final response = await executeModelMethod(
        'hr.leave',
        'create',
        [sanitizedData],
        kwargs: {'context': contextMap},
        silent: true,
      );
      if (response is int) return response;
      if (response is List && response.isNotEmpty && response.first is int) return response.first;
    } catch (e) {
      debugPrint('createLeaveRequest standard create failed: $e. Trying Odoo 17/18 web_save fallback...');
      try {
        final response = await executeModelMethod(
          'hr.leave',
          'web_save',
          [[], sanitizedData],
          kwargs: {'context': contextMap},
          silent: true,
        );
        if (response is List && response.isNotEmpty && response.first is Map && response.first['id'] != null) {
          return response.first['id'] as int;
        }
      } catch (we) {
        debugPrint('createLeaveRequest web_save fallback error: $we');
        rethrow;
      }
    }
    return 0;
  }

  /// Executes a leave action (submit, cancel, etc.)
  Future<dynamic> executeLeaveAction(int leaveId, String action) async {
    debugPrint('OdooService: executeLeaveAction leaveId=$leaveId action=$action');
    
    // Odoo 18 action_cancel returns a wizard (hr.holidays.cancel.leave)
    // We need to create the wizard and call its action_cancel_leave method
    if (action == 'action_cancel') {
      try {
        debugPrint('OdooService: Handling cancellation wizard for Odoo 18');
        final wizardId = await executeModelMethod(
          'hr.holidays.cancel.leave',
          'create',
          [{'leave_id': leaveId, 'reason': 'Cancelled via Mobile App'}],
        );
        
        if (wizardId is int) {
          return await executeModelMethod(
            'hr.holidays.cancel.leave',
            'action_cancel_leave',
            [[wizardId]],
          );
        }
      } catch (e) {
        debugPrint('OdooService: Wizard cancellation failed, trying direct action: $e');
        // Fallback to direct action if wizard fails (some setups might differ)
      }
    }

    final response = await executeModelMethod(
      'hr.leave',
      action,
      [[leaveId]],
    );
    debugPrint('OdooService: action response: $response');
    return response;
  }

  /// Fetches maintenance equipment assigned to a specific employee or department.
  Future<List<dynamic>> fetchAssignedEquipment({int? employeeId, int? departmentId}) async {
    final List<dynamic> domain = [];
    if (employeeId != null && departmentId != null) {
      domain.addAll(['|', ['employee_id', '=', employeeId], ['department_id', '=', departmentId]]);
    } else if (employeeId != null) {
      domain.add(['employee_id', '=', employeeId]);
    } else if (departmentId != null) {
      domain.add(['department_id', '=', departmentId]);
    } else {
      debugPrint('OdooService: fetchAssignedEquipment - Both IDs are null, returning empty list');
      return [];
    }
    
    debugPrint('OdooService: fetchAssignedEquipment DOMAIN: $domain');

    var response = await executeModelMethod(
      'maintenance.equipment',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id', 'name', 'category_id', 'company_id', 'equipment_assign_to',
          'department_id', 'employee_id', 'maintenance_team_id', 'technician_user_id',
          'scrap_date', 'note', 'partner_id', 'partner_ref', 'model', 'serial_no',
           'effective_date', 'cost', 'warranty_date',
          'expected_mtbf', 'mtbf', 'estimated_next_failure', 'latest_failure_date', 'mttr'
        ],
      },
    );

    debugPrint('OdooService: fetchAssignedEquipment RAW RESPONSE: $response');

    // DEBUG: If empty, let's fetch any 3 records to see what the data looks like
    if (response is List && response.isEmpty) {
      debugPrint('OdooService: Primary search empty. Fetching any 3 records for debugging...');
      final debugResponse = await executeModelMethod(
        'maintenance.equipment',
        'search_read',
        [],
        kwargs: {
          'domain': [],
          'limit': 3,
          'fields': ['id', 'name', 'employee_id', 'department_id', 'equipment_assign_to'],
        },
      );
      debugPrint('OdooService: DEBUG FALLBACK RESPONSE: $debugResponse');
    }

    return response is List ? response : [];
  }

  /// Fetches equipment categories.
  Future<List<dynamic>> fetchEquipmentCategories() async {
    final response = await executeModelMethod(
      'maintenance.equipment.category',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches maintenance teams.
  Future<List<dynamic>> fetchMaintenanceTeams() async {
    final response = await executeModelMethod(
      'maintenance.team',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches departments.
  Future<List<dynamic>> fetchDepartments() async {
    final response = await executeModelMethod(
      'hr.department',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches notifications for a specific partner.
  Future<List<dynamic>> fetchNotifications(int partnerId) async {
    debugPrint('OdooService: fetchNotifications partnerId=$partnerId - Fetching metadata...');
    
    // Check supported fields dynamically
    final supportedFields = await getSupportedNotificationFields();
    final requestedFields = [
      'id', 
      'notification_status', 
      'mail_message_id', 
      'notification_type',
      'failure_type', 
      'failure_reason', 
      'res_partner_id'
    ];
    if (supportedFields.contains('is_read')) {
      requestedFields.add('is_read');
    }
    if (supportedFields.contains('read_date')) {
      requestedFields.add('read_date');
    }

    // 1. Fetch notification metadata
    final notifications = await executeModelMethod(
      'mail.notification',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['res_partner_id', '=', partnerId],
          ['notification_type', '=', 'inbox']
        ],
        'fields': requestedFields,
        'order': 'id desc',
        'limit': 50,
      },
      silent: true,
    );

    debugPrint('OdooService: fetchNotifications Metadata Response: $notifications');

    if (notifications is! List || notifications.isEmpty) {
      debugPrint('OdooService: fetchNotifications - No notifications found.');
      return [];
    }

    // 2. Extract message IDs and fetch their details (Subject, Body, Date)
    final messageIds = notifications
        .map((n) => n['mail_message_id'])
        .where((m) => m is List && m.isNotEmpty)
        .map((m) => m[0] as int)
        .toSet()
        .toList();

    debugPrint('OdooService: fetchNotifications - Fetching details for ${messageIds.length} messages...');

    if (messageIds.isEmpty) return notifications;

    final messages = await executeModelMethod(
      'mail.message',
      'search_read',
      [],
      kwargs: {
        'domain': [['id', 'in', messageIds]],
        'fields': ['id', 'subject', 'body', 'date'],
      },
      silent: true,
    );

    debugPrint('OdooService: fetchNotifications Message Details Response: $messages');

    // 3. Map message details back to notifications
    if (messages is List) {
      final messageMap = {for (var m in messages) m['id']: m};
      for (var n in notifications) {
        final mId = n['mail_message_id'];
        if (mId is List && mId.isNotEmpty) {
          final mDetails = messageMap[mId[0]];
          if (mDetails != null) {
            n['message_subject'] = mDetails['subject'];
            n['message_body'] = mDetails['body'];
            n['message_date'] = mDetails['date'];
          }
        }
      }
    }

    return notifications;
  }

  /// Marks a notification as read.
  Future<void> markNotificationAsRead(int notificationId) async {
    debugPrint('OdooService: markNotificationAsRead notificationId=$notificationId');
    
    // Check supported fields dynamically
    final supportedFields = await getSupportedNotificationFields();
    final Map<String, dynamic> writeValues = {};
    
    if (supportedFields.contains('is_read')) {
      writeValues['is_read'] = true;
    }
    if (supportedFields.contains('read_date')) {
      writeValues['read_date'] = DateTime.now().toUtc().toIso8601String();
    }

    if (writeValues.isNotEmpty) {
      await executeModelMethod(
        'mail.notification',
        'write',
        [[notificationId], writeValues],
        silent: true,
      );
      debugPrint('OdooService: markNotificationAsRead - Success with $writeValues');
    } else {
      debugPrint('OdooService: markNotificationAsRead - Skipping write since no read status fields are supported on the server');
    }
  }

  /// Fetches companies.
  Future<List<dynamic>> fetchCompanies() async {
    final response = await executeModelMethod(
      'res.company',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches employees.
  Future<List<dynamic>> fetchEmployees() async {
    final response = await executeModelMethod(
      'hr.employee',
      'search_read',
      [],
      kwargs: {
        'fields': ['id', 'name'],
      },
    );
    return response is List ? response : [];
  }

  /// Creates a new maintenance equipment.
  Future<int> createEquipment(Map<String, dynamic> data) async {
    final sanitizedData = Map<String, dynamic>.from(data);
    sanitizedData.forEach((key, value) {
      if (value == null) {
        sanitizedData[key] = false;
      }
    });
    final response = await executeModelMethod(
      'maintenance.equipment',
      'create',
      [sanitizedData],
    );
    return response is int ? response : 0;
  }

  /// Changes the user's password using direct res.users methods.
  Future<void> changePassword({
    required String db,
    required int userId,
    required String userLogin,
    required String currentPassword,
    required String newPassword,
  }) async {
    debugPrint('OdooService: changePassword userId=$userId login=$userLogin db=$db');
    
    // 1. Check current credentials by authenticating against Odoo (bypasses _check_credentials remote check)
    final tempClient = OdooClient(baseUrl);
    try {
      await tempClient.authenticate(db, userLogin, currentPassword);
    } catch (e) {
      throw Exception('Incorrect current password.');
    } finally {
      tempClient.close();
    }

    // 2. Change password if verification succeeded
    try {
      await executeModelMethod(
        'res.users',
        '_change_password',
        [[userId], newPassword],
      );
    } on OdooException catch (e) {
      final errStr = e.toString();
      // If _change_password is also blocked due to being a private method, try public change_password or wizard
      if (errStr.contains('Private methods') || errStr.contains('AccessError')) {
        debugPrint('OdooService: _change_password blocked. Trying public change_password method...');
        try {
          await executeModelMethod(
            'res.users',
            'change_password',
            [currentPassword, newPassword],
          );
        } catch (fallbackErr) {
          debugPrint('OdooService: Public change_password fallback failed: $fallbackErr. Retrying wizard...');
          // Fallback to wizard
          final wizardId = await executeModelMethod('change.password.wizard', 'create', [{}]);
          await executeModelMethod('change.password.user', 'create', [{
            'wizard_id': wizardId,
            'user_id': userId,
            'user_login': userLogin,
            'new_passwd': newPassword,
          }]);
          await executeModelMethod('change.password.wizard', 'change_password_button', [[wizardId]]);
        }
      } else {
        rethrow;
      }
    }
    
    debugPrint('OdooService: changePassword successful');
  }

  /// Fetches events from event.event.
  Future<List<dynamic>> fetchEvents() async {
    debugPrint('OdooService: fetchEvents - Requesting data from event.event');
    try {
      final response = await executeModelMethod(
        'event.event',
        'search_read',
        [],
        kwargs: {
          'fields': [
            'id',
            'name',
            'date_begin',
            'date_end',
            'date_tz',
            'lang',
            'event_type_id',
            'tag_ids',
            'organizer_id',
            'user_id',
            'company_id',
            'address_id',
            'website_published',
            'website_visibility',
            'seats_limited',
            'seats_max',
            'seats_taken',
            'badge_format',
            'badge_image',
            'event_ticket_ids',
            'question_ids',
            'note',
            'ticket_instructions'
          ],
          'order': 'date_begin asc',
        },
        silent: true,
      );
      return response is List ? response : [];
    } catch (e) {
      debugPrint('OdooService: fetchEvents error: $e');
      return [];
    }
  }

  /// Fetches details for specific event tickets.
  Future<List<dynamic>> fetchEventTickets(List<int> ticketIds) async {
    if (ticketIds.isEmpty) return [];
    try {
      final response = await executeModelMethod(
        'event.event.ticket',
        'search_read',
        [],
        kwargs: {
          'domain': [['id', 'in', ticketIds]],
          'fields': [
            'id', 'name', 'product_id', 'description', 'price',
            'start_sale_datetime', 'end_sale_datetime', 'seats_max', 'seats_reserved'
          ],
        },
        silent: true,
      );
      return response is List ? response : [];
    } catch (e) {
      debugPrint('OdooService: fetchEventTickets error: $e');
      return [];
    }
  }

  /// Fetches details for specific event questions.
  Future<List<dynamic>> fetchEventQuestions(List<int> questionIds) async {
    if (questionIds.isEmpty) return [];
    try {
      final response = await executeModelMethod(
        'event.question',
        'search_read',
        [],
        kwargs: {
          'domain': [['id', 'in', questionIds]],
          'fields': ['id', 'title', 'is_mandatory_answer', 'once_per_order', 'question_type', 'answer_ids'],
        },
        silent: true,
      );
      return response is List ? response : [];
    } catch (e) {
      debugPrint('OdooService: fetchEventQuestions error: $e');
      return [];
    }
  }

  /// Registers a user for an event.
  Future<int> eventRegister({
    required int eventId,
    required String name,
    required String email,
    int? partnerId,
    int? ticketId,
  }) async {
    final data = {
      'event_id': eventId,
      'name': name,
      'email': email,
    };
    if (partnerId != null) {
      data['partner_id'] = partnerId;
    }
    if (ticketId != null) {
      data['event_ticket_id'] = ticketId;
    }

    try {
      final response = await executeModelMethod(
        'event.registration',
        'create',
        [data],
        silent: true,
      );
      return response is int ? response : 0;
    } catch (e) {
      debugPrint('OdooService: eventRegister error: $e');
      return 0;
    }
  }

  /// Fetches registrations for the current user across all events or a specific event.
  Future<List<dynamic>> fetchUserRegistrations({int? partnerId, int? eventId}) async {
    final List<dynamic> domain = [];
    if (partnerId != null) {
      domain.add(['partner_id', '=', partnerId]);
    }
    if (eventId != null) {
      domain.add(['event_id', '=', eventId]);
    }
    // Exclude cancelled registrations
    domain.add(['state', '!=', 'cancel']);

    try {
      final response = await executeModelMethod(
        'event.registration',
        'search_read',
        [],
        kwargs: {
          'domain': domain,
          'fields': ['id', 'event_id', 'state', 'name', 'email', 'event_ticket_id'],
        },
        silent: true,
      );
      return response is List ? response : [];
    } catch (_) {
      return [];
    }
  }

  /// Fetches document records from documents.document.
  Future<List<dynamic>> fetchDocuments({int? userId}) async {
    final List<dynamic> domain = [
      '|',
      ['active', '=', true],
      ['active', '=', false],
    ];
    if (userId != null) {
      domain.add(['owner_id', '=', userId]);
    }

    final response = await executeModelMethod(
      'documents.document',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'name',
          'owner_id',
          'folder_id',
          'tag_ids',
          'partner_id',
          'type',
          'url',
          'create_uid',
          'create_date',
          'write_uid',
          'write_date',
          'active',
          'company_id',
          'thumbnail'
        ],
      },
    );
    return response is List ? response : [];
  }

  /// Fetches a single document's file data (datas).
  Future<Map<String, dynamic>?> fetchDocumentData(int documentId) async {
    final response = await executeModelMethod(
      'documents.document',
      'search_read',
      [],
      kwargs: {
        'domain': [['id', '=', documentId], '|', ['active', '=', true], ['active', '=', false]],
        'fields': ['id', 'name', 'datas', 'type', 'url'],
      },
    );
    if (response is List && response.isNotEmpty) {
      return response.first as Map<String, dynamic>;
    }
    return null;
  }

  /// Creates a new document in documents.document.
  Future<int> createDocument(Map<String, dynamic> data) async {
    final response = await executeModelMethod(
      'documents.document',
      'create',
      [data],
    );
    return response is int ? response : 0;
  }

  /// Updates an existing document (write).
  Future<bool> writeDocument(int documentId, Map<String, dynamic> data) async {
    final response = await executeModelMethod(
      'documents.document',
      'write',
      [[documentId], data],
    );
    return response == true;
  }

  /// Deletes a document (unlink).
  Future<bool> unlinkDocument(int documentId) async {
    final response = await executeModelMethod(
      'documents.document',
      'unlink',
      [[documentId]],
    );
    return response == true;
  }

  /// Download action for documents.document.
  Future<dynamic> actionDownloadDocument(int documentId) async {
    return await executeModelMethod(
      'documents.document',
      'action_download',
      [[documentId]],
    );
  }

  /// Open action for documents.document.
  Future<dynamic> actionOpenDocument(int documentId) async {
    return await executeModelMethod(
      'documents.document',
      'action_open',
      [[documentId]],
    );
  }

  /// Share action for documents.document.
  Future<dynamic> actionShareDocument(int documentId) async {
    return await executeModelMethod(
      'documents.document',
      'action_share',
      [[documentId]],
    );
  }

  /// Toggle active (Archive/Unarchive) for documents.document.
  Future<dynamic> toggleActiveDocument(int documentId) async {
    return await executeModelMethod(
      'documents.document',
      'toggle_active',
      [[documentId]],
    );
  }

  /// Checks access rights for documents.document.
  Future<dynamic> checkAccessDocument() async {
    return await executeModelMethod(
      'documents.document',
      'check_access_rights',
      ['read'],
    );
  }

  // ===========================================================================
  // SHIFT TIMING & ROSTER RPCs
  // ===========================================================================

  /// Fetches shift fields for an employee plus their assigned `resource.calendar`
  /// and `resource.calendar.attendance` lines.
  Future<Map<String, dynamic>> fetchEmployeeShiftRaw(int employeeId) async {
    final empRes = await executeModelMethod(
      'hr.employee',
      'search_read',
      [],
      kwargs: {
        'domain': [['id', '=', employeeId]],
        'fields': [
          'id',
          'resource_calendar_id',
          'available_resource_calendar_ids',
          'attendance_mode',
          'work_mode',
          'profile_shift_timing',
          'profile_shift_display',
          'profile_shift_hours',
        ],
        'limit': 1,
      },
      silent: true,
    );

    if (empRes is! List || empRes.isEmpty) {
      return {};
    }

    final empMap = Map<String, dynamic>.from(empRes.first as Map);
    final calVal = empMap['resource_calendar_id'];
    int? calendarId;
    if (calVal is List && calVal.isNotEmpty && calVal.first is int) {
      calendarId = calVal.first as int;
    }

    if (calendarId != null && calendarId > 0) {
      final calendars = await fetchShiftCalendars(ids: [calendarId]);
      if (calendars.isNotEmpty) {
        empMap['calendar_detail'] = calendars.first;
      }
    }
    return empMap;
  }

  /// Fetches `resource.calendar` records along with their `resource.calendar.attendance` lines.
  Future<List<Map<String, dynamic>>> fetchShiftCalendars({List<int>? ids}) async {
    final List<dynamic> domain = [['active', '=', true]];
    if (ids != null && ids.isNotEmpty) {
      domain.add(['id', 'in', ids]);
    }
    final calRes = await executeModelMethod(
      'resource.calendar',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'name',
          'shift_start_time',
          'shift_end_time',
          'break_hours',
          'hours_per_day',
          'late_login_grace_period',
          'early_logout_grace_period',
          'minimum_overtime_hours',
          'flexible_hours',
          'tz',
        ],
      },
      silent: true,
    );

    if (calRes is! List || calRes.isEmpty) return [];

    final List<int> calIds = calRes
        .map((c) => c['id'])
        .whereType<int>()
        .toList();

    final linesRes = await executeModelMethod(
      'resource.calendar.attendance',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['calendar_id', 'in', calIds],
          ['display_type', '=', false],
        ],
        'fields': [
          'id',
          'name',
          'dayofweek',
          'hour_from',
          'hour_to',
          'day_period',
          'work_mode',
          'week_type',
          'calendar_id',
        ],
        'order': 'dayofweek asc, hour_from asc',
      },
      silent: true,
    );

    final Map<int, List<dynamic>> linesByCal = {};
    if (linesRes is List) {
      for (final line in linesRes) {
        final cal = line['calendar_id'];
        if (cal is List && cal.isNotEmpty && cal.first is int) {
          linesByCal.putIfAbsent(cal.first as int, () => []).add(line);
        }
      }
    }

    return calRes.map((c) {
      final map = Map<String, dynamic>.from(c as Map);
      map['attendance_lines'] = linesByCal[map['id']] ?? [];
      return map;
    }).toList();
  }

  /// Updates an employee's assigned shift (`resource_calendar_id`).
  Future<bool> updateEmployeeShift(int employeeId, int calendarId) async {
    final res = await executeModelMethod(
      'hr.employee',
      'write',
      [
        [employeeId],
        {'resource_calendar_id': calendarId},
      ],
    );
    return res == true;
  }

  // ===========================================================================
  // ATTENDANCE ANALYTICS CALENDAR (attendance.grace.analytics)
  // ===========================================================================

  /// Fetches daily analytics records from `attendance.grace.analytics` for calendar views.
  Future<List<Map<String, dynamic>>> fetchAttendanceAnalytics({
    required int employeeId,
    required DateTime fromDate,
    required DateTime toDate,
  }) async {
    final fromStr =
        '${fromDate.year}-${fromDate.month.toString().padLeft(2, '0')}-${fromDate.day.toString().padLeft(2, '0')}';
    final toStr =
        '${toDate.year}-${toDate.month.toString().padLeft(2, '0')}-${toDate.day.toString().padLeft(2, '0')}';

    final response = await executeModelMethod(
      'attendance.grace.analytics',
      'search_read',
      [],
      kwargs: {
        'domain': [
          ['employee_id', '=', employeeId],
          ['date', '>=', fromStr],
          ['date', '<=', toStr],
        ],
        'fields': [
          'employee_id',
          'department_id',
          'date',
          'min_check_in',
          'max_check_out',
          'worked_hours',
          'out_time',
          'expected_check_in',
          'expected_check_out',
          'late_minutes',
          'early_out_minutes',
          'is_late',
          'is_early_out',
          'late_time',
          'early_out_time',
          'is_holiday',
          'holiday_name',
          'is_week_off',
          'status',
          'late_request_id',
          'late_approved',
          'hours_per_day',
          'allowed_ot_limit',
          'ot_eligible',
          'overtime_hours',
          'shift_id',
          'shift_name',
          'work_mode',
          'is_half_day_leave',
          'can_request_late',
          'can_request_ot',
          'applicable_late_grace_period',
          'applicable_early_logout_grace_period',
          'applicable_minimum_ot_hours',
        ],
        'order': 'date desc',
      },
      silent: true,
    );

    if (response is List) {
      return response.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  // ===========================================================================
  // GRACE REQUESTS (attendance.grace.late.request)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> fetchGraceRequests({
    int? employeeId,
    bool teamApprovals = false,
  }) async {
    final List<dynamic> domain = [];
    if (teamApprovals) {
      domain.add(['state', '=', 'submitted']);
      if (employeeId != null) {
        domain.add(['employee_id', '!=', employeeId]);
      }
    } else if (employeeId != null) {
      domain.add(['employee_id', '=', employeeId]);
    }

    final response = await executeModelMethod(
      'attendance.grace.late.request',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'request_type',
          'employee_id',
          'department_id',
          'manager_id',
          'attendance_date',
          'check_in',
          'check_out',
          'worked_hours',
          'expected_check_in_display',
          'expected_check_out_display',
          'request_minutes',
          'applicable_grace_period',
          'reason',
          'manager_comment',
          'responsible_approver_id',
          'rejection_reason',
          'status_message',
          'state',
        ],
        'order': 'attendance_date desc, id desc',
      },
      silent: true,
    );

    if (response is List) {
      return response.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Creates and submits a Grace Request (`attendance.grace.late.request`).
  Future<int> createAndSubmitGraceRequest({
    required int employeeId,
    required String requestType, // 'late_checkin' or 'early_checkout'
    required String attendanceDate, // yyyy-MM-dd
    required String reason,
  }) async {
    final id = await executeModelMethod(
      'attendance.grace.late.request',
      'create',
      [
        {
          'employee_id': employeeId,
          'request_type': requestType,
          'attendance_date': attendanceDate,
          'reason': reason,
        }
      ],
    );
    if (id is int && id > 0) {
      await executeModelMethod(
        'attendance.grace.late.request',
        'action_submit',
        [[id]],
      );
      return id;
    }
    throw Exception('Failed to create grace request');
  }

  // ===========================================================================
  // ATTENDANCE REGULARISATION (attendance.grace.request)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> fetchRegularisationRequests({
    int? employeeId,
    bool teamApprovals = false,
  }) async {
    final List<dynamic> domain = [];
    if (teamApprovals) {
      domain.add(['state', '=', 'submitted']);
      if (employeeId != null) {
        domain.add(['employee_id', '!=', employeeId]);
      }
    } else if (employeeId != null) {
      domain.add(['employee_id', '=', employeeId]);
    }

    final response = await executeModelMethod(
      'attendance.grace.request',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'employee_id',
          'department_id',
          'manager_id',
          'attendance_date',
          'check_in',
          'check_out',
          'is_half_day',
          'half_day_period',
          'reason',
          'rejection_reason',
          'shift_id',
          'shift_source',
          'state',
          'responsible_approver_id',
          'attendance_id',
          'is_approver',
        ],
        'order': 'attendance_date desc, id desc',
      },
      silent: true,
    );

    if (response is List) {
      return response.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Creates and submits an Attendance Regularisation Request (`attendance.grace.request`).
  Future<int> createAndSubmitRegularisation({
    required int employeeId,
    required String attendanceDate, // yyyy-MM-dd
    required String checkInUtc,
    required String checkOutUtc,
    required String reason,
    bool isHalfDay = false,
    String? halfDayPeriod, // 'first_half' or 'second_half'
  }) async {
    final payload = <String, dynamic>{
      'employee_id': employeeId,
      'attendance_date': attendanceDate,
      'check_in': checkInUtc,
      'check_out': checkOutUtc,
      'is_half_day': isHalfDay,
      'reason': reason,
    };
    if (isHalfDay && halfDayPeriod != null) {
      payload['half_day_period'] = halfDayPeriod;
    }

    final id = await executeModelMethod(
      'attendance.grace.request',
      'create',
      [payload],
    );
    if (id is int && id > 0) {
      await executeModelMethod(
        'attendance.grace.request',
        'action_submit',
        [[id]],
      );
      return id;
    }
    throw Exception('Failed to create regularisation request');
  }

  // ===========================================================================
  // OVERTIME REQUESTS (attendance.grace.overtime.request)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> fetchOvertimeRequests({
    int? employeeId,
    bool teamApprovals = false,
  }) async {
    final List<dynamic> domain = [];
    if (teamApprovals) {
      domain.add(['state', '=', 'submitted']);
      if (employeeId != null) {
        domain.add(['employee_id', '!=', employeeId]);
      }
    } else if (employeeId != null) {
      domain.add(['employee_id', '=', employeeId]);
    }

    final response = await executeModelMethod(
      'attendance.grace.overtime.request',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'employee_id',
          'department_id',
          'manager_id',
          'attendance_date',
          'check_in',
          'check_out',
          'worked_hours',
          'hours_per_day',
          'allowed_ot_limit',
          'applicable_minimum_ot_hours',
          'overtime_hours',
          'reason',
          'responsible_approver_id',
          'rejection_reason',
          'state',
          'is_approver',
        ],
        'order': 'attendance_date desc, id desc',
      },
      silent: true,
    );

    if (response is List) {
      return response.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Creates and submits an Overtime Request (`attendance.grace.overtime.request`).
  Future<int> createAndSubmitOvertimeRequest({
    required int employeeId,
    required String attendanceDate,
    required String reason,
    double? overtimeHours,
  }) async {
    final payload = <String, dynamic>{
      'employee_id': employeeId,
      'attendance_date': attendanceDate,
      'reason': reason,
    };
    if (overtimeHours != null) {
      payload['overtime_hours'] = overtimeHours;
    }
    final id = await executeModelMethod(
      'attendance.grace.overtime.request',
      'create',
      [payload],
    );
    if (id is int && id > 0) {
      await executeModelMethod(
        'attendance.grace.overtime.request',
        'action_submit',
        [[id]],
      );
      return id;
    }
    throw Exception('Failed to create overtime request');
  }

  // ===========================================================================
  // ON-DUTY REQUESTS (on.duty.form)
  // ===========================================================================

  Future<List<Map<String, dynamic>>> fetchOnDutyRequests({
    int? employeeId,
    bool teamApprovals = false,
  }) async {
    final List<dynamic> domain = [];
    if (teamApprovals) {
      domain.add(['state', '=', 'submitted']);
      if (employeeId != null) {
        domain.add(['employee_id', '!=', employeeId]);
      }
    } else if (employeeId != null) {
      domain.add(['employee_id', '=', employeeId]);
    }

    final response = await executeModelMethod(
      'on.duty.form',
      'search_read',
      [],
      kwargs: {
        'domain': domain,
        'fields': [
          'id',
          'unique_id',
          'employee_id',
          'department_id',
          'start_date',
          'end_date',
          'reason',
          'rejection_reason',
          'state',
        ],
        'order': 'start_date desc, id desc',
      },
      silent: true,
    );

    if (response is List) {
      return response.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  /// Creates and submits an On-Duty Request (`on.duty.form`).
  Future<int> createAndSubmitOnDuty({
    required int employeeId,
    required String startDateUtc,
    required String endDateUtc,
    required String reason,
  }) async {
    final id = await executeModelMethod(
      'on.duty.form',
      'create',
      [
        {
          'employee_id': employeeId,
          'start_date': startDateUtc,
          'end_date': endDateUtc,
          'reason': reason,
        }
      ],
    );
    if (id is int && id > 0) {
      await executeModelMethod(
        'on.duty.form',
        'action_submit',
        [[id]],
      );
      return id;
    }
    throw Exception('Failed to create On-Duty request');
  }

  // ===========================================================================
  // SHARED APPROVAL & REJECTION WIZARD (attendance.grace.rejection.wizard)
  // ===========================================================================

  /// Approves a request on `attendance.grace.late.request`,
  /// `attendance.grace.request`, `attendance.grace.overtime.request`, or `on.duty.form`.
  Future<void> approveAttendanceSubRequest(String model, int requestId) async {
    await executeModelMethod(model, 'action_approve', [[requestId]]);
  }

  /// Rejects a request via `attendance.grace.rejection.wizard`.
  Future<void> rejectAttendanceSubRequest({
    required String wizardField, // 'late_request_id', 'overtime_request_id', 'attendance_request_id', 'on_duty_request_id'
    required int requestId,
    required String rejectionReason,
  }) async {
    final wizardId = await executeModelMethod(
      'attendance.grace.rejection.wizard',
      'create',
      [
        {
          wizardField: requestId,
          'rejection_reason': rejectionReason,
        }
      ],
    );
    if (wizardId is int && wizardId > 0) {
      await executeModelMethod(
        'attendance.grace.rejection.wizard',
        'action_confirm_rejection',
        [[wizardId]],
      );
    } else {
      throw Exception('Failed to open rejection wizard');
    }
  }

  // ===========================================================================
  // LEAVE DURATION HELPER
  // ===========================================================================

  /// Calls `hr.leave.calculate_leave_duration` on the backend.
  Future<Map<String, dynamic>?> calculateLeaveDuration({
    required String dateFrom,
    required String dateTo,
    required int employeeId,
  }) async {
    final res = await executeModelMethod(
      'hr.leave',
      'calculate_leave_duration',
      [dateFrom, dateTo, employeeId],
      silent: true,
    );
    if (res is Map) {
      return Map<String, dynamic>.from(res);
    }
    return null;
  }

  /// Displays a single global "Session Expired" popup and redirects to LoginScreen.
  static Future<void> _handleSessionExpired() async {
    if (_isShowingSessionExpiredDialog) return;
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;

    // Do not show Session Expired while user is actively logging in
    try {
      if (ctx.read<LoginCubit>().state.status == LoginStatus.loading) return;
    } catch (_) {}

    // Only show if user actually had an active session stored
    final prefs = SharedPref();
    final isLoggedIn = await prefs.getBool('isLoggedIn') ?? false;
    final existingSession = await prefs.getObject('session');
    if (!isLoggedIn || existingSession == null) return;

    _isShowingSessionExpiredDialog = true;
    try {
      final dialogCtx = navigatorKey.currentContext;
      if (dialogCtx == null || !dialogCtx.mounted) return;

      await showDialog<void>(
        context: dialogCtx,
        barrierDismissible: false,
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            backgroundColor: Theme.of(context).cardTheme.color ??
                Theme.of(context).colorScheme.surface,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.indigo.withValues(alpha: isDark ? 0.35 : 0.14),
                            AppColors.brightBlue.withValues(alpha: isDark ? 0.25 : 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_clock_rounded,
                        size: 40,
                        color: AppColors.indigo,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Session Expired',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your session has expired due to inactivity or a security update. Please sign in again to continue.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.indigo,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text(
                          'Sign In Again',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

      final navCtx = navigatorKey.currentContext;
      if (navCtx != null && navCtx.mounted) {
        try {
          await navCtx.read<LoginCubit>().logout();
        } catch (_) {
          await prefs.remove('session');
          await prefs.remove('employee_data');
        }
        try {
          if (navCtx.mounted) navCtx.read<ProfileCubit>().resetProfile();
        } catch (_) {}
      } else {
        await prefs.remove('session');
        await prefs.remove('employee_data');
      }

      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        Routes.login,
        (route) => false,
      );
    } finally {
      _isShowingSessionExpiredDialog = false;
    }
  }
}
