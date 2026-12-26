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

part 'hospital_api_auth.dart';
part 'hospital_api_media.dart';
part 'hospital_api_admin.dart';
part 'hospital_api_chat.dart';
part 'hospital_api_documents.dart';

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
class HospitalApiClient extends _HospitalApiClientBase
    with
        _HospitalApiAuthMixin,
        _HospitalApiMediaMixin,
        _HospitalApiAdminMixin,
        _HospitalApiChatMixin,
        _HospitalApiDocumentsMixin {
  HospitalApiClient({required super.rustCore});
}

abstract class _HospitalApiClientBase {
  _HospitalApiClientBase({required RustCoreService rustCore})
      : _rustCore = rustCore;

  final RustCoreService _rustCore;
  Uint8List? pinnedCaPem;

  /// Optional single-flight callback invoked when an authenticated request
  /// receives HTTP 401 so the client can silently refresh its access token
  /// and retry once.
  Future<String?> Function()? onTokenExpiredRefresh;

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
    bool isRetry = false,
  }) async {
    final safePath = _safeLogPath(path);
    final LanHttpResult res;
    try {
      res = await _rustCore.lanHttpRequest(
        method: method,
        url: '${_normalizeBaseUrl(baseUrl)}$path',
        bearerToken: bearerToken,
        bodyJson: body == null ? null : jsonEncode(body),
        pinnedCaPem: pinnedCaPem,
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
    if (res.statusCode == 401 &&
        !isRetry &&
        bearerToken != null &&
        bearerToken.isNotEmpty &&
        onTokenExpiredRefresh != null &&
        !safePath.startsWith('/api/v1/auth/')) {
      final refreshed = await onTokenExpiredRefresh!();
      if (refreshed != null && refreshed.isNotEmpty) {
        return _callJsonObject(
          baseUrl: baseUrl,
          method: method,
          path: path,
          bearerToken: refreshed,
          body: body,
          isRetry: true,
        );
      }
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
    bool isRetry = false,
  }) async {
    final safePath = _safeLogPath(path);
    final LanHttpResult res;
    try {
      res = await _rustCore.lanHttpRequest(
        method: method,
        url: '${_normalizeBaseUrl(baseUrl)}$path',
        bearerToken: bearerToken,
        bodyJson: body == null ? null : jsonEncode(body),
        pinnedCaPem: pinnedCaPem,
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
    if (res.statusCode == 401 && !isRetry && onTokenExpiredRefresh != null) {
      final refreshed = await onTokenExpiredRefresh!();
      if (refreshed != null && refreshed.isNotEmpty) {
        return _callJsonList(
          baseUrl: baseUrl,
          method: method,
          path: path,
          bearerToken: refreshed,
          body: body,
          isRetry: true,
        );
      }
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

}
