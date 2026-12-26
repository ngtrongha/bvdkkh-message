part of 'hospital_api_client.dart';

mixin _HospitalApiAuthMixin on _HospitalApiClientBase {
  Future<ServerHealthReport?> fetchServerHealth(String baseUrl) async {
    try {
      final res = await _callJsonObject(
        baseUrl: baseUrl,
        method: 'GET',
        path: '/api/v1/health',
      );
      final rawComponents = res['components'] as Map<String, dynamic>?;
      final components = <String, String>{};
      if (rawComponents != null) {
        for (final entry in rawComponents.entries) {
          components[entry.key] = '${entry.value}';
        }
      }
      return ServerHealthReport(
        ok: res['status'] == 'ok',
        version: res['version'] as String? ?? '',
        components: components,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> checkHealth(String baseUrl) async {
    final report = await fetchServerHealth(baseUrl);
    return report?.ok ?? false;
  }

  Future<AuthTokenPayload> login({
    required String baseUrl,
    required String employeeCode,
    required String password,
    required String deviceId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/auth/login',
      body: {
        'employee_code': employeeCode.trim().toUpperCase(),
        'password': password,
        'totp_code': null,
        'device': {
          'device_id': deviceId,
          'machine_name': Platform.localHostname,
          'os_platform': Platform.operatingSystem,
          'app_version': '0.1.0',
        },
      },
    );
    return _parseAuth(json);
  }

  Future<AuthTokenPayload> activate({
    required String baseUrl,
    required String employeeCode,
    required String activationCode,
    required String newPassword,
    required String deviceId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/auth/activate',
      body: {
        'employee_code': employeeCode.trim().toUpperCase(),
        'activation_code': activationCode.trim(),
        'new_password': newPassword,
        'device': {
          'device_id': deviceId,
          'machine_name': Platform.localHostname,
          'os_platform': Platform.operatingSystem,
          'app_version': '0.1.0',
        },
      },
    );
    return _parseAuth(json);
  }

  Future<AuthTokenPayload> refreshToken({
    required String baseUrl,
    required String deviceId,
    required String refreshToken,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/auth/refresh',
      body: {
        'device_id': deviceId,
        'refresh_token': refreshToken.trim(),
      },
    );
    return _parseAuth(json);
  }

  Future<StaffUser> fetchMe({
    required String baseUrl,
    required String accessToken,
  }) async {
    final m = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/auth/me',
      bearerToken: accessToken,
    );
    return StaffUser(
      id: m['id'] as String,
      employeeCode: m['employee_code'] as String,
      fullName: m['full_name'] as String,
      title: m['title'] as String? ?? '',
      departmentId: m['department_id'] as String? ?? '',
      role: _parseRole(m['role'] as String? ?? 'staff'),
      presence: _parsePresence(m['presence'] as String? ?? 'online'),
      positionId: m['position_id'] as String?,
      positionName: m['position_name'] as String? ?? '',
      avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      permissions: _parsePermissions(m['permissions']),
      effectiveVisibilityScope: VisibilityScopeX.fromWire(
        m['effective_visibility_scope'] as String? ?? 'same_department',
      ),
      visibleDepartmentIds: _parseStringList(m['visible_department_ids']),
    );
  }

  Future<void> logout({
    required String baseUrl,
    required String accessToken,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/auth/logout',
      bearerToken: accessToken,
    );
  }

  Future<PresenceStatus> updateMyPresence({
    required String baseUrl,
    required String accessToken,
    required PresenceStatus presence,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/users/me/presence',
      bearerToken: accessToken,
      body: {'presence': _presenceToWire(presence)},
    );
    return _parsePresence(json['presence'] as String? ?? 'offline');
  }

  Future<AvatarUploadResult> uploadMyAvatar({
    required String baseUrl,
    required String accessToken,
    required String filename,
    required Uint8List bytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/users/me/avatar',
      bearerToken: accessToken,
      body: {
        'filename': filename,
        'content_base64': base64Encode(bytes),
      },
    );
    return AvatarUploadResult(
      userId: json['user_id'] as String,
      avatarVersion: (json['avatar_version'] as num).toInt(),
      mimeType: json['mime_type'] as String? ?? 'image/png',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? bytes.length,
    );
  }

  Future<void> deleteMyAvatar({
    required String baseUrl,
    required String accessToken,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/users/me/avatar',
      bearerToken: accessToken,
    );
  }

  Future<StaffUser> updateMyProfile({
    required String baseUrl,
    required String accessToken,
    required String fullName,
    required String title,
  }) async {
    final m = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/users/me/profile',
      bearerToken: accessToken,
      body: {
        'full_name': fullName.trim(),
        'title': title.trim(),
      },
    );
    return StaffUser(
      id: m['id'] as String,
      employeeCode: m['employee_code'] as String,
      fullName: m['full_name'] as String,
      title: m['title'] as String? ?? '',
      departmentId: m['department_id'] as String? ?? '',
      role: _parseRole(m['role'] as String? ?? 'staff'),
      presence: _parsePresence(m['presence'] as String? ?? 'online'),
      positionId: m['position_id'] as String?,
      positionName: m['position_name'] as String? ?? '',
      avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      permissions: _parsePermissions(m['permissions']),
      effectiveVisibilityScope: VisibilityScopeX.fromWire(
        m['effective_visibility_scope'] as String? ?? 'same_department',
      ),
      visibleDepartmentIds: _parseStringList(m['visible_department_ids']),
    );
  }

  Future<void> changeMyPassword({
    required String baseUrl,
    required String accessToken,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/users/me/password',
      bearerToken: accessToken,
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  Future<AvatarUploadResult> adminUploadUserAvatar({
    required String baseUrl,
    required String accessToken,
    required String userId,
    required String filename,
    required Uint8List bytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/admin/users/$userId/avatar',
      bearerToken: accessToken,
      body: {
        'filename': filename,
        'content_base64': base64Encode(bytes),
      },
    );
    return AvatarUploadResult(
      userId: json['user_id'] as String,
      avatarVersion: (json['avatar_version'] as num).toInt(),
      mimeType: json['mime_type'] as String? ?? 'image/png',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? bytes.length,
    );
  }

  Future<void> adminDeleteUserAvatar({
    required String baseUrl,
    required String accessToken,
    required String userId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/admin/users/$userId/avatar',
      bearerToken: accessToken,
    );
  }

  Future<Uint8List?> fetchUserAvatar({
    required String baseUrl,
    required String accessToken,
    required String userId,
  }) async {
    try {
      final json = await _callJsonObject(
        baseUrl: baseUrl,
        method: 'GET',
        path: '/api/v1/users/$userId/avatar',
        bearerToken: accessToken,
      );
      final b64 = json['content_base64'] as String?;
      if (b64 == null || b64.isEmpty) return null;
      return base64Decode(b64);
    } on HospitalApiException catch (err) {
      if (err.statusCode == 404 || err.statusCode == 403) return null;
      rethrow;
    }
  }

  Future<List<Department>> fetchDepartments({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/org/departments',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseDepartment).toList();
  }

  Future<List<StaffUser>> fetchStaff({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/org/staff',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map((m) {
      return StaffUser(
        id: m['id'] as String,
        employeeCode: m['employee_code'] as String,
        fullName: m['full_name'] as String,
        title: m['title'] as String? ?? '',
        departmentId: m['department_id'] as String,
        role: _parseRole(m['role'] as String? ?? 'staff'),
        presence: _parsePresence(m['presence'] as String? ?? 'offline'),
        positionId: m['position_id'] as String?,
        positionName: m['position_name'] as String? ?? '',
        avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      );
    }).toList();
  }

}
