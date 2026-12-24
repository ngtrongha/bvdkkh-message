import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../core/services/client_log_service.dart';
import '../../domain/models/admin_models.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/department.dart';
import '../../domain/models/document_models.dart';
import '../../domain/models/message.dart';
import '../../domain/models/message_media_codec.dart';
import '../../domain/models/staff_user.dart';
import 'rust_core_service.dart';

class HospitalApiException implements Exception {
  const HospitalApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => 'HospitalApiException($statusCode): $message';
}

class AuthTokenPayload {
  const AuthTokenPayload({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.employeeCode,
    required this.fullName,
    required this.role,
    this.title = '',
    this.departmentId = '',
    this.positionId,
    this.positionName = '',
    this.permissions = const <AppPermission>[],
    this.effectiveVisibilityScope = VisibilityScope.sameDepartment,
    this.visibleDepartmentIds = const <String>[],
    this.avatarVersion = 0,
    this.presence = PresenceStatus.online,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String employeeCode;
  final String fullName;
  final UserRole role;
  final String title;
  final String departmentId;
  final String? positionId;
  final String positionName;
  final List<AppPermission> permissions;
  final VisibilityScope effectiveVisibilityScope;
  final List<String> visibleDepartmentIds;
  final int avatarVersion;
  final PresenceStatus presence;
}

class ServerHealthReport {
  const ServerHealthReport({
    required this.ok,
    required this.version,
    this.components = const <String, String>{},
  });

  final bool ok;
  final String version;
  final Map<String, String> components;
}

class CallTokenPayload {
  const CallTokenPayload({
    required this.livekitUrl,
    required this.roomName,
    required this.token,
    this.iceServers = const <Map<String, dynamic>>[],
  });

  final String livekitUrl;
  final String roomName;
  final String token;
  final List<Map<String, dynamic>> iceServers;
}

class ServerCallHistoryItem {
  const ServerCallHistoryItem({
    required this.id,
    required this.conversationId,
    required this.conversationTitle,
    required this.mediaType,
    required this.status,
    required this.startedAt,
  });

  final String id;
  final String conversationId;
  final String conversationTitle;
  final String mediaType;
  final String status;
  final DateTime startedAt;
}

class MediaInitResult {
  const MediaInitResult({
    required this.attachmentId,
    required this.detectedMime,
    required this.scanStatus,
    required this.deduplicated,
    required this.objectKey,
  });

  final String attachmentId;
  final String detectedMime;
  final String scanStatus;
  final bool deduplicated;
  final String objectKey;
}

class ConversationMemberInfo {
  const ConversationMemberInfo({
    required this.userId,
    required this.employeeCode,
    required this.fullName,
    required this.title,
    required this.departmentId,
    required this.role,
    required this.memberRole,
    required this.presence,
    required this.avatarVersion,
  });

  final String userId;
  final String employeeCode;
  final String fullName;
  final String title;
  final String departmentId;
  final UserRole role;
  final String memberRole;
  final PresenceStatus presence;
  final int avatarVersion;
}

class AvatarUploadResult {
  const AvatarUploadResult({
    required this.userId,
    required this.avatarVersion,
    required this.mimeType,
    required this.sizeBytes,
  });

  final String userId;
  final int avatarVersion;
  final String mimeType;
  final int sizeBytes;
}

/// REST API client routed through Rust `client_core` (with pinned Internal Root CA support).
class HospitalApiClient {
  HospitalApiClient({required RustCoreService rustCore}) : _rustCore = rustCore;

  final RustCoreService _rustCore;

  String _normalizeBaseUrl(String baseUrl) {
    final trimmed = baseUrl.trim();
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  String _safeLogPath(String path) {
    final qIdx = path.indexOf('?');
    return qIdx == -1 ? path : path.substring(0, qIdx);
  }

  Future<Map<String, dynamic>> _callJsonObject({
    required String baseUrl,
    required String method,
    required String path,
    String? bearerToken,
    Map<String, dynamic>? body,
  }) async {
    final safePath = _safeLogPath(path);
    final LanHttpResult res;
    try {
      res = await _rustCore.lanHttpRequest(
        method: method,
        url: '${_normalizeBaseUrl(baseUrl)}$path',
        bearerToken: bearerToken,
        bodyJson: body == null ? null : jsonEncode(body),
      );
    } catch (err, st) {
      ClientLogService.instance.error(
        'api',
        '$method $safePath transport error',
        error: err,
        stackTrace: st,
      );
      rethrow;
    }
    final decoded = res.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      final errObj = decoded['error'] as Map<String, dynamic>?;
      final reqId = errObj?['request_id'] as String?;
      final msg =
          errObj?['message'] as String? ?? 'Yêu cầu thất bại (${res.statusCode})';
      if (res.statusCode >= 500) {
        ClientLogService.instance.error(
          'api',
          '$method $safePath -> HTTP ${res.statusCode}: $msg',
          requestId: reqId,
        );
      } else {
        ClientLogService.instance.warn(
          'api',
          '$method $safePath -> HTTP ${res.statusCode}: $msg',
          requestId: reqId,
        );
      }
      throw HospitalApiException(res.statusCode, msg);
    }
    return decoded;
  }

  Future<List<dynamic>> _callJsonList({
    required String baseUrl,
    String method = 'GET',
    required String path,
    required String bearerToken,
    Map<String, dynamic>? body,
  }) async {
    final safePath = _safeLogPath(path);
    final LanHttpResult res;
    try {
      res = await _rustCore.lanHttpRequest(
        method: method,
        url: '${_normalizeBaseUrl(baseUrl)}$path',
        bearerToken: bearerToken,
        bodyJson: body == null ? null : jsonEncode(body),
      );
    } catch (err, st) {
      ClientLogService.instance.error(
        'api',
        '$method $safePath transport error',
        error: err,
        stackTrace: st,
      );
      rethrow;
    }
    if (res.statusCode >= 400) {
      ClientLogService.instance.warn(
        'api',
        '$method $safePath -> HTTP ${res.statusCode}',
      );
      throw HospitalApiException(res.statusCode, res.body);
    }
    return res.body.isEmpty ? const [] : jsonDecode(res.body) as List<dynamic>;
  }

  UserRole _parseRole(String raw) => switch (raw) {
    'admin' => UserRole.admin,
    'department_head' => UserRole.departmentHead,
    'doctor' => UserRole.doctor,
    'nurse' => UserRole.nurse,
    _ => UserRole.staff,
  };

  String _roleToWire(UserRole role) => switch (role) {
    UserRole.admin => 'admin',
    UserRole.departmentHead => 'department_head',
    UserRole.doctor => 'doctor',
    UserRole.nurse => 'nurse',
    UserRole.staff => 'staff',
  };

  AccountStatus _parseStatus(String raw) => switch (raw) {
    'active' => AccountStatus.active,
    'suspended' => AccountStatus.suspended,
    'deactivated' => AccountStatus.deactivated,
    _ => AccountStatus.pendingActivation,
  };

  String _statusToWire(AccountStatus status) => switch (status) {
    AccountStatus.pendingActivation => 'pending_activation',
    AccountStatus.active => 'active',
    AccountStatus.suspended => 'suspended',
    AccountStatus.deactivated => 'deactivated',
  };

  PresenceStatus _parsePresence(String raw) => switch (raw) {
    'online' => PresenceStatus.online,
    'on_duty' => PresenceStatus.onDuty,
    'busy' => PresenceStatus.busy,
    _ => PresenceStatus.offline,
  };

  String _presenceToWire(PresenceStatus status) => switch (status) {
    PresenceStatus.online => 'online',
    PresenceStatus.onDuty => 'on_duty',
    PresenceStatus.busy => 'busy',
    PresenceStatus.offline => 'offline',
  };

  List<AppPermission> _parsePermissions(dynamic raw) {
    if (raw is! List) return const <AppPermission>[];
    final out = <AppPermission>[];
    for (final item in raw) {
      if (item is String) {
        final parsed = AppPermissionX.fromWire(item);
        if (parsed != null) out.add(parsed);
      }
    }
    return out;
  }

  List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw.whereType<String>().toList();
  }

  AuthTokenPayload _parseAuth(Map<String, dynamic> json) => AuthTokenPayload(
    accessToken: json['access_token'] as String,
    refreshToken: json['refresh_token'] as String,
    userId: json['user_id'] as String,
    employeeCode: json['employee_code'] as String,
    fullName: json['full_name'] as String,
    role: _parseRole(json['role'] as String),
    title: json['title'] as String? ?? '',
    departmentId: json['department_id'] as String? ?? '',
    positionId: json['position_id'] as String?,
    positionName: json['position_name'] as String? ?? '',
    permissions: _parsePermissions(json['permissions']),
    effectiveVisibilityScope: VisibilityScopeX.fromWire(
      json['effective_visibility_scope'] as String? ?? 'same_department',
    ),
    visibleDepartmentIds: _parseStringList(json['visible_department_ids']),
    avatarVersion: (json['avatar_version'] as num?)?.toInt() ?? 0,
    presence: _parsePresence(json['presence'] as String? ?? 'online'),
  );

  Department _parseDepartment(Map<String, dynamic> m) => Department(
    id: m['id'] as String,
    parentId: m['parent_id'] as String?,
    code: m['code'] as String,
    name: m['name'] as String,
    sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
    unitType: DepartmentUnitTypeX.fromWire(
      m['unit_type'] as String? ?? 'khoa',
    ),
    description: m['description'] as String? ?? '',
    isActive: m['is_active'] as bool? ?? true,
    staffCount: (m['staff_count'] as num?)?.toInt() ?? 0,
  );

  HospitalPosition _parsePosition(Map<String, dynamic> m) => HospitalPosition(
    id: m['id'] as String,
    code: m['code'] as String,
    name: m['name'] as String,
    description: m['description'] as String? ?? '',
    level: (m['level'] as num?)?.toInt() ?? 100,
    isSystem: m['is_system'] as bool? ?? false,
    permissions: _parsePermissions(m['permissions']),
    defaultVisibilityScope: VisibilityScopeX.fromWire(
      m['default_visibility_scope'] as String? ?? 'same_department',
    ),
    defaultVisibleDepartmentIds: _parseStringList(
      m['default_visible_department_ids'],
    ),
    userCount: (m['user_count'] as num?)?.toInt() ?? 0,
  );

  AdminStaffEntry _parseAdminStaff(Map<String, dynamic> m) {
    final overrideRaw = m['visibility_scope_override'] as String?;
    final overrideIdsRaw = m['visible_department_ids_override'];
    return AdminStaffEntry(
      id: m['id'] as String,
      employeeCode: m['employee_code'] as String,
      fullName: m['full_name'] as String,
      title: m['title'] as String? ?? '',
      departmentId: m['department_id'] as String,
      departmentName: m['department_name'] as String? ?? '',
      role: _parseRole(m['role'] as String),
      status: _parseStatus(m['status'] as String),
      activeDevices: (m['active_devices'] as num?)?.toInt() ?? 0,
      updatedAt: DateTime.parse(m['updated_at'] as String),
      positionId: m['position_id'] as String?,
      positionName: m['position_name'] as String? ?? '',
      visibilityScopeOverride: overrideRaw == null
          ? null
          : VisibilityScopeX.fromWire(overrideRaw),
      visibleDepartmentIdsOverride: overrideIdsRaw is List
          ? overrideIdsRaw.whereType<String>().toList()
          : null,
      effectiveVisibilityScope: VisibilityScopeX.fromWire(
        m['effective_visibility_scope'] as String? ?? 'same_department',
      ),
      avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      presence: _parsePresence(m['presence'] as String? ?? 'offline'),
      storageQuotaBytes:
          (m['storage_quota_bytes'] as num?)?.toInt() ?? kDefaultStorageQuotaBytes,
      storageUsedBytes: (m['storage_used_bytes'] as num?)?.toInt() ?? 0,
    );
  }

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

  Future<CallTokenPayload> requestCallToken({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String mediaType,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/calls/token',
      bearerToken: accessToken,
      body: {'conversation_id': conversationId, 'media_type': mediaType},
    );
    final rawIce = json['ice_servers'] as List<dynamic>? ?? const [];
    return CallTokenPayload(
      livekitUrl: json['livekit_url'] as String,
      roomName: json['room_name'] as String,
      token: json['token'] as String,
      iceServers: rawIce.whereType<Map<String, dynamic>>().toList(),
    );
  }

  Future<List<ServerCallHistoryItem>> fetchCallHistory({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/calls/history',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map((m) {
      return ServerCallHistoryItem(
        id: m['id'] as String,
        conversationId: m['conversation_id'] as String,
        conversationTitle: m['conversation_title'] as String? ?? 'Cuộc gọi nội bộ',
        mediaType: m['media_type'] as String? ?? 'audio',
        status: m['status'] as String? ?? 'ringing',
        startedAt: DateTime.parse(m['started_at'] as String),
      );
    }).toList();
  }

  Future<MediaInitResult> initMediaUpload({
    required String baseUrl,
    required String accessToken,
    required String filename,
    required int sizeBytes,
    required String sha256,
    required Uint8List headerBytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/media/init',
      bearerToken: accessToken,
      body: {
        'filename': filename,
        'size_bytes': sizeBytes,
        'sha256': sha256,
        'header_base64': base64Encode(headerBytes),
      },
    );
    return MediaInitResult(
      attachmentId: json['attachment_id'] as String,
      detectedMime: json['detected_mime'] as String? ?? 'application/octet-stream',
      scanStatus: json['scan_status'] as String? ?? 'pending',
      deduplicated: json['deduplicated'] as bool? ?? false,
      objectKey: json['object_key'] as String? ?? '',
    );
  }

  Future<void> uploadMediaContent({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    required Uint8List bytes,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/media/$attachmentId/upload',
      bearerToken: accessToken,
      body: {'content_base64': base64Encode(bytes)},
    );
  }

  Future<Uint8List> downloadMediaContent({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/media/$attachmentId/download',
      bearerToken: accessToken,
    );
    return base64Decode(json['content_base64'] as String? ?? '');
  }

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

  ConversationType _parseConversationType(String raw) => switch (raw) {
    'group' => ConversationType.group,
    'department' => ConversationType.department,
    'secret_e2ee' => ConversationType.secretE2ee,
    _ => ConversationType.direct,
  };

  String _conversationTypeToWire(ConversationType type) => switch (type) {
    ConversationType.direct => 'direct',
    ConversationType.group => 'group',
    ConversationType.department => 'department',
    ConversationType.secretE2ee => 'secret_e2ee',
  };

  Conversation _parseConversation(Map<String, dynamic> m) => Conversation(
    id: m['id'] as String,
    type: _parseConversationType(m['conv_type'] as String? ?? 'direct'),
    title: m['title'] as String? ?? 'Cuộc trò chuyện',
    departmentId: m['department_id'] as String?,
    peerUserId: m['peer_user_id'] as String?,
    isE2ee: m['is_e2ee'] as bool? ?? false,
    lastSeqId: (m['last_seq_id'] as num?)?.toInt() ?? 0,
    lastMessagePreview: m['last_message_preview'] as String?,
    lastMessageAt: m['last_message_at'] == null
        ? null
        : DateTime.parse(m['last_message_at'] as String),
  );

  ChatMessage _parseMessage(Map<String, dynamic> m) {
    final kind = m['kind'] as String? ?? 'text';
    final rawBody = m['body'] as String? ?? '';
    final isUrgent = m['is_urgent'] as bool? ?? false;
    final recalledAt = m['recalled_at'];
    final body = MessageMediaCodec.decodeFromWire(
      kind: kind,
      rawBody: rawBody,
      isUrgent: isUrgent,
      isRecalled: recalledAt != null,
    );
    return ChatMessage(
      id: m['id'] as String,
      conversationId: m['conversation_id'] as String,
      clientMsgId: m['client_msg_id'] as String,
      senderId: m['sender_id'] as String,
      senderName: m['sender_name'] as String? ?? 'Nhân viên',
      seqId: (m['seq_id'] as num?)?.toInt() ?? 0,
      body: body,
      status: DeliveryStatus.delivered,
      createdAt: DateTime.parse(m['created_at'] as String),
      replyToId: m['reply_to_id'] as String?,
      isUrgent: isUrgent,
    );
  }

  Future<List<Conversation>> fetchConversations({
    required String baseUrl,
    required String accessToken,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseConversation).toList();
  }

  Future<Conversation> createConversation({
    required String baseUrl,
    required String accessToken,
    required ConversationType convType,
    required String title,
    List<String> memberIds = const [],
    String? departmentId,
    bool isE2ee = false,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations',
      bearerToken: accessToken,
      body: {
        'conv_type': _conversationTypeToWire(convType),
        'title': title.trim(),
        'member_ids': memberIds,
        'department_id': departmentId,
        'is_e2ee': isE2ee,
      },
    );
    return _parseConversation(json);
  }

  Future<List<ChatMessage>> fetchMessages({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    int afterSeqId = 0,
    int limit = 100,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path:
          '/api/v1/conversations/$conversationId/messages?after_seq_id=$afterSeqId&limit=$limit',
      bearerToken: accessToken,
    );
    return list.cast<Map<String, dynamic>>().map(_parseMessage).toList();
  }

  ConversationMemberInfo _parseConversationMember(Map<String, dynamic> m) =>
      ConversationMemberInfo(
        userId: m['user_id'] as String,
        employeeCode: m['employee_code'] as String? ?? '',
        fullName: m['full_name'] as String? ?? '',
        title: m['title'] as String? ?? '',
        departmentId: m['department_id'] as String? ?? '',
        role: _parseRole(m['role'] as String? ?? 'staff'),
        memberRole: m['member_role'] as String? ?? 'member',
        presence: _parsePresence(m['presence'] as String? ?? 'offline'),
        avatarVersion: (m['avatar_version'] as num?)?.toInt() ?? 0,
      );

  Future<List<ConversationMemberInfo>> fetchConversationMembers({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      path: '/api/v1/conversations/$conversationId/members',
      bearerToken: accessToken,
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<List<ConversationMemberInfo>> addConversationMembers({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required List<String> memberIds,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/members',
      bearerToken: accessToken,
      body: {'member_ids': memberIds},
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<List<ConversationMemberInfo>> removeConversationMember({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String userId,
  }) async {
    final list = await _callJsonList(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/conversations/$conversationId/members/$userId',
      bearerToken: accessToken,
    );
    return list
        .cast<Map<String, dynamic>>()
        .map(_parseConversationMember)
        .toList();
  }

  Future<ChatMessage> sendMessageHttp({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String clientMsgId,
    required String kind,
    required String body,
    String? replyToId,
    bool isUrgent = false,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/messages',
      bearerToken: accessToken,
      body: {
        'client_msg_id': clientMsgId,
        'kind': kind,
        'body': body,
        'reply_to_id': replyToId,
        'is_urgent': isUrgent,
      },
    );
    return _parseMessage(json);
  }

  Future<void> recallMessage({
    required String baseUrl,
    required String accessToken,
    required String conversationId,
    required String messageId,
  }) async {
    await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/conversations/$conversationId/messages/$messageId/recall',
      bearerToken: accessToken,
    );
  }

  // --- Personal Documents (My Document) ---

  StorageQuotaInfo _parseStorageQuota(Map<String, dynamic> m) {
    return StorageQuotaInfo(
      usedBytes: (m['used_bytes'] as num?)?.toInt() ?? 0,
      quotaBytes:
          (m['quota_bytes'] as num?)?.toInt() ?? kDefaultStorageQuotaBytes,
      fileCount: (m['file_count'] as num?)?.toInt() ?? 0,
      folderCount: (m['folder_count'] as num?)?.toInt() ?? 0,
    );
  }

  PersonalFolder _parsePersonalFolder(Map<String, dynamic> m) {
    return PersonalFolder(
      id: m['id'] as String,
      parentId: m['parent_id'] as String?,
      name: m['name'] as String? ?? '',
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  PersonalDocument _parsePersonalDocument(Map<String, dynamic> m) {
    return PersonalDocument(
      id: m['id'] as String,
      folderId: m['folder_id'] as String?,
      name: m['name'] as String? ?? '',
      mimeType: m['mime_type'] as String? ?? 'application/octet-stream',
      sizeBytes: (m['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: m['sha256'] as String? ?? '',
      scanStatus: m['scan_status'] as String? ?? 'clean',
      sourceAttachmentId: m['source_attachment_id'] as String?,
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  Future<DocumentsWorkspace> fetchDocumentsWorkspace({
    required String baseUrl,
    required String accessToken,
    String? query,
  }) async {
    final trimmed = query?.trim() ?? '';
    final path = trimmed.isEmpty
        ? '/api/v1/documents'
        : '/api/v1/documents?q=${Uri.encodeQueryComponent(trimmed)}';
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: path,
      bearerToken: accessToken,
    );
    final foldersList = (json['folders'] as List?) ?? const [];
    final docsList = (json['documents'] as List?) ?? const [];
    return DocumentsWorkspace(
      quota: _parseStorageQuota(
        (json['quota'] as Map<String, dynamic>?) ?? const {},
      ),
      folders: foldersList
          .whereType<Map<String, dynamic>>()
          .map(_parsePersonalFolder)
          .toList(),
      documents: docsList
          .whereType<Map<String, dynamic>>()
          .map(_parsePersonalDocument)
          .toList(),
    );
  }

  Future<StorageQuotaInfo> fetchDocumentQuota({
    required String baseUrl,
    required String accessToken,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/documents/quota',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<PersonalFolder> createDocumentFolder({
    required String baseUrl,
    required String accessToken,
    String? parentId,
    required String name,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/folders',
      bearerToken: accessToken,
      body: {'parent_id': parentId, 'name': name.trim()},
    );
    return _parsePersonalFolder(json);
  }

  Future<PersonalFolder> updateDocumentFolder({
    required String baseUrl,
    required String accessToken,
    required String folderId,
    required String name,
    String? parentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/documents/folders/$folderId',
      bearerToken: accessToken,
      body: {'name': name.trim(), 'parent_id': parentId},
    );
    return _parsePersonalFolder(json);
  }

  Future<StorageQuotaInfo> deleteDocumentFolder({
    required String baseUrl,
    required String accessToken,
    required String folderId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/documents/folders/$folderId',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<PersonalDocument> uploadDocument({
    required String baseUrl,
    required String accessToken,
    String? folderId,
    required String filename,
    required Uint8List bytes,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/upload',
      bearerToken: accessToken,
      body: {
        'folder_id': folderId,
        'filename': filename,
        'content_base64': base64Encode(bytes),
      },
    );
    return _parsePersonalDocument(json);
  }

  Future<PersonalDocument> saveAttachmentToDocuments({
    required String baseUrl,
    required String accessToken,
    required String attachmentId,
    String? folderId,
    String? filename,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/from-attachment',
      bearerToken: accessToken,
      body: {
        'attachment_id': attachmentId,
        'folder_id': folderId,
        if (filename != null && filename.trim().isNotEmpty)
          'filename': filename.trim(),
      },
    );
    return _parsePersonalDocument(json);
  }

  Future<PersonalDocument> updateDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
    required String name,
    String? folderId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'PUT',
      path: '/api/v1/documents/$documentId',
      bearerToken: accessToken,
      body: {'name': name.trim(), 'folder_id': folderId},
    );
    return _parsePersonalDocument(json);
  }

  Future<StorageQuotaInfo> deleteDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'DELETE',
      path: '/api/v1/documents/$documentId',
      bearerToken: accessToken,
    );
    return _parseStorageQuota(json);
  }

  Future<Uint8List> downloadDocument({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'GET',
      path: '/api/v1/documents/$documentId/download',
      bearerToken: accessToken,
    );
    return base64Decode(json['content_base64'] as String? ?? '');
  }

  Future<DocumentToAttachmentResult> documentToAttachment({
    required String baseUrl,
    required String accessToken,
    required String documentId,
  }) async {
    final json = await _callJsonObject(
      baseUrl: baseUrl,
      method: 'POST',
      path: '/api/v1/documents/$documentId/to-attachment',
      bearerToken: accessToken,
    );
    return DocumentToAttachmentResult(
      attachmentId: json['attachment_id'] as String,
      fileName: json['file_name'] as String? ?? '',
      mimeType: json['mime_type'] as String? ?? 'application/octet-stream',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: json['sha256'] as String? ?? '',
      scanStatus: json['scan_status'] as String? ?? 'clean',
    );
  }
}
