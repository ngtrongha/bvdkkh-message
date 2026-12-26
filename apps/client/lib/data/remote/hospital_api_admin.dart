part of 'hospital_api_client.dart';

mixin _HospitalApiAdminMixin on _HospitalApiClientBase {
  // --- Admin Users ---

  Future<List<AdminStaffEntry>> adminListUsers({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/admin/users',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseAdminStaff).toList();
  }

  Future<ProvisionResult> adminProvisionUser({
    required String baseUrl,
    required String accessToken,
    required String employeeCode,
    required String fullName,
    required String title,
    required String departmentId,
    required UserRole role,
    String? positionId,
    VisibilityScope? visibilityScopeOverride,
    List<String>? visibleDepartmentIdsOverride,
    int? storageQuotaBytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/users',
      bearerToken: accessToken,
      body: {
        'employee_code': employeeCode.trim().toUpperCase(),
        'full_name': fullName.trim(),
        'title': title.trim(),
        'department_id': departmentId,
        'role': _roleToWire(role),
        'activation_ttl_hours': 24,
        'position_id': positionId,
        'visibility_scope_override': visibilityScopeOverride?.wireValue,
        'visible_department_ids_override': visibleDepartmentIdsOverride,
        'storage_quota_bytes': ?storageQuotaBytes,
      },
    );
    return ProvisionResult(
      userId: json['user_id'] as String,
      employeeCode: json['employee_code'] as String,
      activationCode: json['activation_code'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }

  Future<AdminStaffEntry> adminUpdateUser({
    required String baseUrl,
    required String accessToken,
    required String userId,
    required String fullName,
    required String title,
    required String departmentId,
    required UserRole role,
    String? positionId,
    VisibilityScope? visibilityScopeOverride,
    List<String>? visibleDepartmentIdsOverride,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/admin/users/$userId',
      bearerToken: accessToken,
      body: {
        'full_name': fullName.trim(),
        'title': title.trim(),
        'department_id': departmentId,
        'role': _roleToWire(role),
        'position_id': positionId,
        'visibility_scope_override': visibilityScopeOverride?.wireValue,
        'visible_department_ids_override': visibleDepartmentIdsOverride,
      },
    );
    return _parseAdminStaff(json);
  }

  Future<({int storageQuotaBytes, int storageUsedBytes})>
  adminUpdateUserStorageQuota({
    required String baseUrl,
    required String accessToken,
    required String userId,
    required int storageQuotaBytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/admin/users/$userId/storage-quota',
      bearerToken: accessToken,
      body: {'storage_quota_bytes': storageQuotaBytes},
    );
    return (
      storageQuotaBytes:
          (json['storage_quota_bytes'] as num?)?.toInt() ?? storageQuotaBytes,
      storageUsedBytes: (json['storage_used_bytes'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> adminUpdateUserStatus({
    required String baseUrl,
    required String accessToken,
    required String userId,
    required AccountStatus status,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/users/$userId/status',
      bearerToken: accessToken,
      body: {'status': _statusToWire(status)},
    );
  }

  Future<ProvisionResult> adminResetActivation({
    required String baseUrl,
    required String accessToken,
    required String userId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/users/$userId/reset-activation',
      bearerToken: accessToken,
    );
    return ProvisionResult(
      userId: json['user_id'] as String,
      employeeCode: json['employee_code'] as String,
      activationCode: json['activation_code'] as String,
      expiresAt: DateTime.parse(json['expires_at'] as String),
    );
  }

  Future<void> adminRevokeSessions({
    required String baseUrl,
    required String accessToken,
    required String userId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/users/$userId/revoke-sessions',
      bearerToken: accessToken,
    );
  }

  // --- Admin Departments CRUD ---

  Future<List<Department>> adminListDepartments({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/admin/departments',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseDepartment).toList();
  }

  Future<Department> adminCreateDepartment({
    required String baseUrl,
    required String accessToken,
    String? parentId,
    required String code,
    required String name,
    required DepartmentUnitType unitType,
    String description = '',
    int sortOrder = 0,
    bool autoCreateRoom = true,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/departments',
      bearerToken: accessToken,
      body: {
        'parent_id': parentId,
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'unit_type': unitType.wireValue,
        'description': description.trim(),
        'sort_order': sortOrder,
        'is_active': true,
        'auto_create_room': autoCreateRoom,
      },
    );
    return _parseDepartment(json);
  }

  Future<Department> adminUpdateDepartment({
    required String baseUrl,
    required String accessToken,
    required String departmentId,
    String? parentId,
    required String code,
    required String name,
    required DepartmentUnitType unitType,
    String description = '',
    int sortOrder = 0,
    bool isActive = true,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/admin/departments/$departmentId',
      bearerToken: accessToken,
      body: {
        'parent_id': parentId,
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'unit_type': unitType.wireValue,
        'description': description.trim(),
        'sort_order': sortOrder,
        'is_active': isActive,
      },
    );
    return _parseDepartment(json);
  }

  Future<void> adminDeleteDepartment({
    required String baseUrl,
    required String accessToken,
    required String departmentId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/admin/departments/$departmentId',
      bearerToken: accessToken,
    );
  }

  // --- Admin Positions CRUD ---

  Future<List<HospitalPosition>> adminListPositions({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/admin/positions',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parsePosition).toList();
  }

  Future<HospitalPosition> adminCreatePosition({
    required String baseUrl,
    required String accessToken,
    required String code,
    required String name,
    String description = '',
    int level = 100,
    required List<AppPermission> permissions,
    required VisibilityScope defaultVisibilityScope,
    List<String> defaultVisibleDepartmentIds = const <String>[],
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/admin/positions',
      bearerToken: accessToken,
      body: {
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'description': description.trim(),
        'level': level,
        'permissions': permissions.map((p) => p.wireValue).toList(),
        'default_visibility_scope': defaultVisibilityScope.wireValue,
        'default_visible_department_ids': defaultVisibleDepartmentIds,
      },
    );
    return _parsePosition(json);
  }

  Future<HospitalPosition> adminUpdatePosition({
    required String baseUrl,
    required String accessToken,
    required String positionId,
    required String code,
    required String name,
    String description = '',
    int level = 100,
    required List<AppPermission> permissions,
    required VisibilityScope defaultVisibilityScope,
    List<String> defaultVisibleDepartmentIds = const <String>[],
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/admin/positions/$positionId',
      bearerToken: accessToken,
      body: {
        'code': code.trim().toUpperCase(),
        'name': name.trim(),
        'description': description.trim(),
        'level': level,
        'permissions': permissions.map((p) => p.wireValue).toList(),
        'default_visibility_scope': defaultVisibilityScope.wireValue,
        'default_visible_department_ids': defaultVisibleDepartmentIds,
      },
    );
    return _parsePosition(json);
  }

  Future<void> adminDeletePosition({
    required String baseUrl,
    required String accessToken,
    required String positionId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/admin/positions/$positionId',
      bearerToken: accessToken,
    );
  }

  AuditLogEntry _parseAuditLogEntry(Map<String, dynamic> m) => AuditLogEntry(
    id: m['id'] as String,
    seqNo: (m['seq_no'] as num?)?.toInt() ?? 0,
    actorUserId: m['actor_user_id'] as String?,
    actorEmployeeCode: m['actor_employee_code'] as String?,
    actorFullName: m['actor_full_name'] as String?,
    actorDeviceId: m['actor_device_id'] as String?,
    actorIp: m['actor_ip'] as String?,
    userAgent: m['user_agent'] as String?,
    requestId: m['request_id'] as String?,
    category: AuditCategory.fromWire(m['category'] as String?),
    severity: AuditSeverity.fromWire(m['severity'] as String?),
    outcome: AuditOutcome.fromWire(m['outcome'] as String?),
    action: m['action'] as String,
    targetType: m['target_type'] as String,
    targetId: m['target_id'] as String?,
    metadataJson: m['metadata_json'] as String? ?? '{}',
    prevHash: m['prev_hash'] as String? ?? '',
    entryHash: m['entry_hash'] as String? ?? '',
    createdAt: DateTime.parse(m['created_at'] as String),
  );

  String _buildAuditQueryString(
    AuditLogFilter? filter, {
    int? limit,
    int? offset,
    String? format,
  }) {
    final params = <String, String>{};
    if (limit != null) params['limit'] = '$limit';
    if (offset != null && offset > 0) params['offset'] = '$offset';
    if (format != null && format.isNotEmpty) params['format'] = format;
    if (filter != null) {
      final q = filter.query.trim();
      if (q.isNotEmpty) params['q'] = q;
      if (filter.category != null) {
        params['category'] = filter.category!.wireValue;
      }
      if (filter.severity != null) {
        params['severity'] = filter.severity!.wireValue;
      }
      if (filter.outcome != null) {
        params['outcome'] = filter.outcome!.wireValue;
      }
      if (filter.from != null) {
        params['from'] = filter.from!.toUtc().toIso8601String();
      }
      if (filter.to != null) {
        params['to'] = filter.to!.toUtc().toIso8601String();
      }
    }
    if (params.isEmpty) return '';
    return '?${Uri(queryParameters: params).query}';
  }

  Future<List<AuditLogEntry>> adminListAuditLogs({
    required String baseUrl,
    required String accessToken,
    AuditLogFilter? filter,
    int limit = 100,
  }) async {
    final qs = _buildAuditQueryString(filter, limit: limit);
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/admin/audit-logs$qs',
      bearerToken: accessToken,
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseAuditLogEntry)
        .toList();
  }

  Future<AuditLogPage> adminSearchAuditLogs({
    required String baseUrl,
    required String accessToken,
    AuditLogFilter? filter,
    int limit = 50,
    int offset = 0,
  }) async {
    final qs = _buildAuditQueryString(filter, limit: limit, offset: offset);
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/admin/audit-logs/search$qs',
      bearerToken: accessToken,
    );
    final rawItems = (json['items'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final rawSummary =
        json['summary'] as Map<String, dynamic>? ?? const <String, dynamic>{};
    return AuditLogPage(
      items: rawItems.map(_parseAuditLogEntry).toList(),
      total: (json['total'] as num?)?.toInt() ?? rawItems.length,
      limit: (json['limit'] as num?)?.toInt() ?? limit,
      offset: (json['offset'] as num?)?.toInt() ?? offset,
      hasMore: json['has_more'] as bool? ?? false,
      summary: AuditLogSummary(
        total24h: (rawSummary['total_24h'] as num?)?.toInt() ?? 0,
        critical24h: (rawSummary['critical_24h'] as num?)?.toInt() ?? 0,
        warning24h: (rawSummary['warning_24h'] as num?)?.toInt() ?? 0,
        failure24h: (rawSummary['failure_24h'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  Future<String> adminExportAuditLogs({
    required String baseUrl,
    required String accessToken,
    AuditLogFilter? filter,
    String format = 'csv',
  }) async {
    final qs = _buildAuditQueryString(filter, limit: 5000, format: format);
    final res = await _rustCore.lanHttpRequest(
      method: 'GET',
      url: '${_normalizeBaseUrl(baseUrl)}/api/v1/admin/audit-logs/export$qs',
      bearerToken: accessToken,
    );
    if (res.statusCode >= 400) {
      ClientLogService.instance.warn(
        'api',
        'GET /api/v1/admin/audit-logs/export -> HTTP ${res.statusCode}',
      );
      throw HospitalApiException(
        res.statusCode,
        'Không thể xuất nhật ký kiểm toán (${res.statusCode})',
      );
    }
    return res.body;
  }

  Future<AuditChainVerifyResult> adminVerifyAuditChain({
    required String baseUrl,
    required String accessToken,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/admin/audit-logs/verify',
      bearerToken: accessToken,
    );
    return AuditChainVerifyResult(
      valid: json['valid'] as bool? ?? false,
      checkedCount: (json['checked_count'] as num?)?.toInt() ?? 0,
      legacyCount: (json['legacy_count'] as num?)?.toInt() ?? 0,
      firstBrokenSeq: (json['first_broken_seq'] as num?)?.toInt(),
      firstBrokenId: json['first_broken_id'] as String?,
      latestSeq: (json['latest_seq'] as num?)?.toInt() ?? 0,
      latestHash: json['latest_hash'] as String?,
      message: json['message'] as String? ?? '',
    );
  }

}
