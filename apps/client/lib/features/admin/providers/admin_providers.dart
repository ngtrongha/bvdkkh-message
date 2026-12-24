import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/models/admin_models.dart';
import '../../../domain/models/department.dart';
import '../../../domain/models/document_models.dart';
import '../../../domain/models/staff_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../../chat/providers/chat_providers.dart';

const String _posAdminId = '00000000-0000-4000-8000-000000000001';
const String _posBoardId = '00000000-0000-4000-8000-000000000002';
const String _posDeptHeadId = '00000000-0000-4000-8000-000000000003';
const String _posDeputyId = '00000000-0000-4000-8000-000000000004';
const String _posHeadNurseId = '00000000-0000-4000-8000-000000000005';
const String _posDoctorId = '00000000-0000-4000-8000-000000000006';
const String _posNurseId = '00000000-0000-4000-8000-000000000007';
const String _posStaffId = '00000000-0000-4000-8000-000000000008';

class AdminDepartmentsController extends Notifier<List<Department>> {
  @override
  List<Department> build() {
    final isLive = ref.watch(
      authControllerProvider.select((s) => s.isLiveServerMode),
    );
    if (isLive) return const <Department>[];
    return const [
    Department(
      id: 'dept-bgd',
      code: 'BGD',
      name: 'Ban Giám đốc',
      sortOrder: 0,
      unitType: DepartmentUnitType.board,
      description: 'Ban lãnh đạo bệnh viện',
      staffCount: 0,
    ),
    Department(
      id: 'dept-cc',
      parentId: 'dept-bgd',
      code: 'CC',
      name: 'Khoa Cấp cứu',
      sortOrder: 1,
      unitType: DepartmentUnitType.khoa,
      description: 'Tiếp nhận và xử trí cấp cứu 24/7',
      staffCount: 1,
    ),
    Department(
      id: 'dept-noi',
      parentId: 'dept-bgd',
      code: 'NOI',
      name: 'Khoa Nội Tổng hợp',
      sortOrder: 2,
      unitType: DepartmentUnitType.khoa,
      description: 'Điều trị nội khoa tổng hợp',
      staffCount: 1,
    ),
    Department(
      id: 'dept-cntt',
      parentId: 'dept-bgd',
      code: 'CNTT',
      name: 'Phòng Công nghệ Thông tin',
      sortOrder: 3,
      unitType: DepartmentUnitType.phong,
      description: 'Quản trị hạ tầng LAN và bảo mật',
      staffCount: 1,
    ),
    Department(
      id: 'dept-ttxn',
      parentId: 'dept-bgd',
      code: 'TTXN',
      name: 'Trung tâm Xét nghiệm',
      sortOrder: 4,
      unitType: DepartmentUnitType.trungTam,
      description: 'Xét nghiệm huyết học, sinh hóa và vi sinh',
      staffCount: 0,
    ),
  ];
  }

  Future<void> refreshFromServer() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final items = await ref
        .read(hospitalApiClientProvider)
        .adminListDepartments(
          baseUrl: prefs.lanServerUrl,
          accessToken: auth.accessToken!,
        );
    if (!ref.mounted) return;
    state = items;
    await ref.read(chatRepositoryProvider).replaceLocalDepartments(items);
  }

  Future<Department> createDepartment({
    String? parentId,
    required String code,
    required String name,
    required DepartmentUnitType unitType,
    String description = '',
    int sortOrder = 0,
    bool autoCreateRoom = true,
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final created = await ref
          .read(hospitalApiClientProvider)
          .adminCreateDepartment(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            parentId: parentId,
            code: code,
            name: name,
            unitType: unitType,
            description: description,
            sortOrder: sortOrder,
            autoCreateRoom: autoCreateRoom,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return created;
    }

    final dept = Department(
      id: const Uuid().v4(),
      parentId: parentId,
      code: code.trim().toUpperCase(),
      name: name.trim(),
      unitType: unitType,
      description: description.trim(),
      sortOrder: sortOrder,
      isActive: true,
    );
    state = [...state, dept]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await ref.read(chatRepositoryProvider).replaceLocalDepartments(state);
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.create_department',
          targetType: 'department',
          metadata: '{"code":"${dept.code}","unit_type":"${unitType.wireValue}"}',
        );
    return dept;
  }

  Future<Department> updateDepartment({
    required String departmentId,
    String? parentId,
    required String code,
    required String name,
    required DepartmentUnitType unitType,
    String description = '',
    int sortOrder = 0,
    bool isActive = true,
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final updated = await ref
          .read(hospitalApiClientProvider)
          .adminUpdateDepartment(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            departmentId: departmentId,
            parentId: parentId,
            code: code,
            name: name,
            unitType: unitType,
            description: description,
            sortOrder: sortOrder,
            isActive: isActive,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return updated;
    }

    Department? updated;
    state = [
      for (final d in state)
        if (d.id == departmentId)
          updated = d.copyWith(
            parentId: parentId,
            code: code.trim().toUpperCase(),
            name: name.trim(),
            unitType: unitType,
            description: description.trim(),
            sortOrder: sortOrder,
            isActive: isActive,
          )
        else
          d,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    await ref.read(chatRepositoryProvider).replaceLocalDepartments(state);
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.update_department',
          targetType: 'department',
          metadata: '{"code":"${code.trim().toUpperCase()}","is_active":$isActive}',
        );
    return updated!;
  }

  Future<void> deleteDepartment(String departmentId) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      await ref
          .read(hospitalApiClientProvider)
          .adminDeleteDepartment(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            departmentId: departmentId,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return;
    }

    state = state.where((d) => d.id != departmentId).toList();
    await ref.read(chatRepositoryProvider).replaceLocalDepartments(state);
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.delete_department',
          targetType: 'department',
          metadata: '{"department_id":"$departmentId"}',
        );
  }
}

final adminDepartmentsProvider =
    NotifierProvider<AdminDepartmentsController, List<Department>>(
      AdminDepartmentsController.new,
    );

class AdminPositionsController extends Notifier<List<HospitalPosition>> {
  @override
  List<HospitalPosition> build() {
    final isLive = ref.watch(
      authControllerProvider.select((s) => s.isLiveServerMode),
    );
    if (isLive) return const <HospitalPosition>[];
    return const [
    HospitalPosition(
      id: _posAdminId,
      code: 'ADMIN_IT',
      name: 'Quản trị viên CNTT',
      description: 'Toàn quyền quản trị hệ thống, tài khoản, đơn vị, chức vụ.',
      level: 1,
      isSystem: true,
      permissions: AppPermission.values,
      defaultVisibilityScope: VisibilityScope.allHospital,
      userCount: 1,
    ),
    HospitalPosition(
      id: _posBoardId,
      code: 'BOARD_DIRECTOR',
      name: 'Ban Giám đốc',
      description: 'Lãnh đạo bệnh viện, xem toàn viện và phát thông báo khẩn.',
      level: 10,
      isSystem: true,
      permissions: [
        AppPermission.viewAuditLogs,
        AppPermission.broadcastAllHospital,
        AppPermission.createDepartmentRoom,
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
        AppPermission.viewAllUsers,
      ],
      defaultVisibilityScope: VisibilityScope.allHospital,
    ),
    HospitalPosition(
      id: _posDeptHeadId,
      code: 'DEPT_HEAD',
      name: 'Trưởng khoa / phòng / trung tâm',
      description: 'Điều phối chuyên môn trong đơn vị và các đơn vị trực thuộc.',
      level: 20,
      isSystem: true,
      permissions: [
        AppPermission.createDepartmentRoom,
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
      ],
      defaultVisibilityScope: VisibilityScope.departmentTree,
    ),
    HospitalPosition(
      id: _posDeputyId,
      code: 'DEPUTY_HEAD',
      name: 'Phó khoa / phòng / trung tâm',
      description: 'Hỗ trợ trưởng đơn vị trong cây đơn vị trực thuộc.',
      level: 30,
      isSystem: true,
      permissions: [
        AppPermission.createDepartmentRoom,
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
      ],
      defaultVisibilityScope: VisibilityScope.departmentTree,
      userCount: 1,
    ),
    HospitalPosition(
      id: _posHeadNurseId,
      code: 'HEAD_NURSE',
      name: 'Điều dưỡng trưởng',
      description: 'Điều phối kíp điều dưỡng trong cùng đơn vị.',
      level: 40,
      isSystem: true,
      permissions: [
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
      ],
      defaultVisibilityScope: VisibilityScope.sameDepartment,
    ),
    HospitalPosition(
      id: _posDoctorId,
      code: 'DOCTOR',
      name: 'Bác sĩ',
      description: 'Bác sĩ điều trị, trao đổi và gửi hội chẩn khẩn.',
      level: 50,
      isSystem: true,
      permissions: [
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
      ],
      defaultVisibilityScope: VisibilityScope.sameDepartment,
    ),
    HospitalPosition(
      id: _posNurseId,
      code: 'NURSE',
      name: 'Điều dưỡng',
      description: 'Điều dưỡng viên trực ca trong đơn vị.',
      level: 60,
      isSystem: true,
      permissions: [
        AppPermission.createGroupChat,
        AppPermission.sendUrgentAlert,
      ],
      defaultVisibilityScope: VisibilityScope.sameDepartment,
      userCount: 1,
    ),
    HospitalPosition(
      id: _posStaffId,
      code: 'STAFF',
      name: 'Nhân viên',
      description: 'Nhân viên hành chính / hỗ trợ nội bộ.',
      level: 70,
      isSystem: true,
      permissions: [AppPermission.createGroupChat],
      defaultVisibilityScope: VisibilityScope.sameDepartment,
    ),
  ];
  }

  Future<void> refreshFromServer() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final items = await ref
        .read(hospitalApiClientProvider)
        .adminListPositions(
          baseUrl: prefs.lanServerUrl,
          accessToken: auth.accessToken!,
        );
    if (ref.mounted) {
      state = items;
    }
  }

  Future<HospitalPosition> createPosition({
    required String code,
    required String name,
    String description = '',
    int level = 100,
    required List<AppPermission> permissions,
    required VisibilityScope defaultVisibilityScope,
    List<String> defaultVisibleDepartmentIds = const <String>[],
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final created = await ref
          .read(hospitalApiClientProvider)
          .adminCreatePosition(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            code: code,
            name: name,
            description: description,
            level: level,
            permissions: permissions,
            defaultVisibilityScope: defaultVisibilityScope,
            defaultVisibleDepartmentIds: defaultVisibleDepartmentIds,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return created;
    }

    final pos = HospitalPosition(
      id: const Uuid().v4(),
      code: code.trim().toUpperCase(),
      name: name.trim(),
      description: description.trim(),
      level: level,
      isSystem: false,
      permissions: permissions,
      defaultVisibilityScope: defaultVisibilityScope,
      defaultVisibleDepartmentIds: defaultVisibleDepartmentIds,
    );
    state = [...state, pos]..sort((a, b) => a.level.compareTo(b.level));
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.create_position',
          targetType: 'position',
          metadata: '{"code":"${pos.code}"}',
        );
    return pos;
  }

  Future<HospitalPosition> updatePosition({
    required String positionId,
    required String code,
    required String name,
    String description = '',
    int level = 100,
    required List<AppPermission> permissions,
    required VisibilityScope defaultVisibilityScope,
    List<String> defaultVisibleDepartmentIds = const <String>[],
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final updated = await ref
          .read(hospitalApiClientProvider)
          .adminUpdatePosition(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            positionId: positionId,
            code: code,
            name: name,
            description: description,
            level: level,
            permissions: permissions,
            defaultVisibilityScope: defaultVisibilityScope,
            defaultVisibleDepartmentIds: defaultVisibleDepartmentIds,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return updated;
    }

    HospitalPosition? updated;
    state = [
      for (final p in state)
        if (p.id == positionId)
          updated = p.copyWith(
            code: p.isSystem ? p.code : code.trim().toUpperCase(),
            name: name.trim(),
            description: description.trim(),
            level: level,
            permissions: permissions,
            defaultVisibilityScope: defaultVisibilityScope,
            defaultVisibleDepartmentIds: defaultVisibleDepartmentIds,
          )
        else
          p,
    ]..sort((a, b) => a.level.compareTo(b.level));
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.update_position',
          targetType: 'position',
          metadata: '{"code":"${code.trim().toUpperCase()}"}',
        );
    return updated!;
  }

  Future<void> deletePosition(String positionId) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      await ref
          .read(hospitalApiClientProvider)
          .adminDeletePosition(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            positionId: positionId,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return;
    }

    state = state.where((p) => p.id != positionId).toList();
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.delete_position',
          targetType: 'position',
          metadata: '{"position_id":"$positionId"}',
        );
  }
}

final adminPositionsProvider =
    NotifierProvider<AdminPositionsController, List<HospitalPosition>>(
      AdminPositionsController.new,
    );

class AdminUsersController extends Notifier<List<AdminStaffEntry>> {
  @override
  List<AdminStaffEntry> build() {
    final isLive = ref.watch(
      authControllerProvider.select((s) => s.isLiveServerMode),
    );
    if (isLive) return const <AdminStaffEntry>[];
    final now = DateTime.now();
    return [
      AdminStaffEntry(
        id: 'u-it-1',
        employeeCode: 'ADMIN001',
        fullName: 'Quản trị viên CNTT',
        title: 'Trưởng phòng CNTT',
        departmentId: 'dept-cntt',
        departmentName: 'Phòng Công nghệ Thông tin',
        role: UserRole.admin,
        status: AccountStatus.active,
        activeDevices: 1,
        updatedAt: now,
        positionId: _posAdminId,
        positionName: 'Quản trị viên CNTT',
        effectiveVisibilityScope: VisibilityScope.allHospital,
        presence: PresenceStatus.online,
      ),
      AdminStaffEntry(
        id: 'u-bs-1',
        employeeCode: 'BS0012',
        fullName: 'BS. Nguyễn Lan Anh',
        title: 'Phó trưởng khoa Cấp cứu',
        departmentId: 'dept-cc',
        departmentName: 'Khoa Cấp cứu',
        role: UserRole.departmentHead,
        status: AccountStatus.active,
        activeDevices: 2,
        updatedAt: now.subtract(const Duration(hours: 1)),
        positionId: _posDeputyId,
        positionName: 'Phó khoa / phòng / trung tâm',
        effectiveVisibilityScope: VisibilityScope.departmentTree,
        presence: PresenceStatus.onDuty,
      ),
      AdminStaffEntry(
        id: 'u-dd-1',
        employeeCode: 'DD0108',
        fullName: 'ĐD. Lê Hoàng Nam',
        title: 'Điều dưỡng trưởng',
        departmentId: 'dept-noi',
        departmentName: 'Khoa Nội Tổng hợp',
        role: UserRole.nurse,
        status: AccountStatus.pendingActivation,
        activeDevices: 0,
        updatedAt: now.subtract(const Duration(hours: 4)),
        positionId: _posNurseId,
        positionName: 'Điều dưỡng',
        effectiveVisibilityScope: VisibilityScope.sameDepartment,
        presence: PresenceStatus.offline,
      ),
    ];
  }

  String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  Future<ProvisionResult> provisionUser({
    required String employeeCode,
    required String fullName,
    required String title,
    required String departmentId,
    required String departmentName,
    required UserRole role,
    String? positionId,
    String positionName = '',
    VisibilityScope? visibilityScopeOverride,
    List<String>? visibleDepartmentIdsOverride,
    int? storageQuotaBytes,
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final res = await ref
          .read(hospitalApiClientProvider)
          .adminProvisionUser(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            employeeCode: employeeCode,
            fullName: fullName,
            title: title,
            departmentId: departmentId,
            role: role,
            positionId: positionId,
            visibilityScopeOverride: visibilityScopeOverride,
            visibleDepartmentIdsOverride: visibleDepartmentIdsOverride,
            storageQuotaBytes: storageQuotaBytes,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return res;
    }

    final id = const Uuid().v4();
    final normalizedCode = employeeCode.trim().toUpperCase();
    final activationCode = _generateCode();
    final entry = AdminStaffEntry(
      id: id,
      employeeCode: normalizedCode,
      fullName: fullName.trim(),
      title: title.trim(),
      departmentId: departmentId,
      departmentName: departmentName,
      role: role,
      status: AccountStatus.pendingActivation,
      activeDevices: 0,
      updatedAt: DateTime.now(),
      positionId: positionId,
      positionName: positionName,
      visibilityScopeOverride: visibilityScopeOverride,
      visibleDepartmentIdsOverride: visibleDepartmentIdsOverride,
      effectiveVisibilityScope:
          visibilityScopeOverride ?? VisibilityScope.sameDepartment,
      storageQuotaBytes: storageQuotaBytes ?? kDefaultStorageQuotaBytes,
      storageUsedBytes: 0,
    );
    state = [entry, ...state];
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.provision_user',
          targetType: 'user',
          metadata: '{"employee_code":"$normalizedCode","role":"${role.name}"}',
        );
    return ProvisionResult(
      userId: id,
      employeeCode: normalizedCode,
      activationCode: activationCode,
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  Future<void> updateUserStorageQuota({
    required String userId,
    required int storageQuotaBytes,
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final res = await ref
          .read(hospitalApiClientProvider)
          .adminUpdateUserStorageQuota(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
            storageQuotaBytes: storageQuotaBytes,
          );
      if (!ref.mounted) return;
      state = [
        for (final u in state)
          if (u.id == userId)
            u.copyWith(
              storageQuotaBytes: res.storageQuotaBytes,
              storageUsedBytes: res.storageUsedBytes,
            )
          else
            u,
      ];
      return;
    }

    state = [
      for (final u in state)
        if (u.id == userId)
          u.copyWith(storageQuotaBytes: storageQuotaBytes)
        else
          u,
    ];
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.update_storage_quota',
          targetType: 'user',
          metadata:
              '{"user_id":"$userId","new_quota_bytes":$storageQuotaBytes}',
        );
  }

  Future<void> updateUser({
    required String userId,
    required String fullName,
    required String title,
    required String departmentId,
    required String departmentName,
    required UserRole role,
    String? positionId,
    String positionName = '',
    VisibilityScope? visibilityScopeOverride,
    List<String>? visibleDepartmentIdsOverride,
    VisibilityScope effectiveScope = VisibilityScope.sameDepartment,
  }) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final updated = await ref
          .read(hospitalApiClientProvider)
          .adminUpdateUser(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
            fullName: fullName,
            title: title,
            departmentId: departmentId,
            role: role,
            positionId: positionId,
            visibilityScopeOverride: visibilityScopeOverride,
            visibleDepartmentIdsOverride: visibleDepartmentIdsOverride,
          );
      if (!ref.mounted) return;
      state = [
        for (final u in state)
          if (u.id == userId) updated else u,
      ];
      return;
    }

    state = [
      for (final u in state)
        if (u.id == userId)
          u.copyWith(
            fullName: fullName.trim(),
            title: title.trim(),
            departmentId: departmentId,
            departmentName: departmentName,
            role: role,
            positionId: positionId,
            positionName: positionName,
            visibilityScopeOverride: visibilityScopeOverride,
            visibleDepartmentIdsOverride: visibleDepartmentIdsOverride,
            effectiveVisibilityScope: visibilityScopeOverride ?? effectiveScope,
            updatedAt: DateTime.now(),
          )
        else
          u,
    ];
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.update_user',
          targetType: 'user',
          metadata: '{"user_id":"$userId"}',
        );
  }

  Future<ProvisionResult> resetActivationCode(String userId) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      final res = await ref
          .read(hospitalApiClientProvider)
          .adminResetActivation(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
          );
      if (ref.mounted) {
        await refreshFromServer();
      }
      return res;
    }
    final user = state.firstWhere((u) => u.id == userId);
    final code = _generateCode();
    state = [
      for (final u in state)
        if (u.id == userId)
          u.copyWith(
            status: AccountStatus.pendingActivation,
            activeDevices: 0,
            updatedAt: DateTime.now(),
          )
        else
          u,
    ];
    return ProvisionResult(
      userId: userId,
      employeeCode: user.employeeCode,
      activationCode: code,
      expiresAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  Future<void> revokeSessions(String userId) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      await ref
          .read(hospitalApiClientProvider)
          .adminRevokeSessions(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
          );
    }
    if (!ref.mounted) return;
    state = [
      for (final u in state)
        if (u.id == userId)
          u.copyWith(activeDevices: 0, updatedAt: DateTime.now())
        else
          u,
    ];
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.revoke_sessions',
          targetType: 'user',
          metadata: '{"user_id":"$userId"}',
        );
  }

  Future<void> toggleSuspend(String userId) async {
    final target = state.where((u) => u.id == userId).firstOrNull;
    if (target == null) return;
    final nextStatus = target.status == AccountStatus.suspended
        ? AccountStatus.active
        : AccountStatus.suspended;

    final auth = ref.read(authControllerProvider);
    if (auth.isLiveServerMode && auth.accessToken != null) {
      final prefs = ref.read(appPreferencesProvider);
      await ref
          .read(hospitalApiClientProvider)
          .adminUpdateUserStatus(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            userId: userId,
            status: nextStatus,
          );
    }
    if (!ref.mounted) return;
    state = [
      for (final u in state)
        if (u.id == userId)
          u.copyWith(
            status: nextStatus,
            activeDevices: nextStatus == AccountStatus.suspended
                ? 0
                : u.activeDevices,
            updatedAt: DateTime.now(),
          )
        else
          u,
    ];
    ref
        .read(auditLogsProvider.notifier)
        .append(
          action: 'admin.update_user_status',
          targetType: 'user',
          metadata: '{"user_id":"$userId","status":"${nextStatus.name}"}',
        );
  }

  Future<void> refreshFromServer() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final users = await ref
        .read(hospitalApiClientProvider)
        .adminListUsers(
          baseUrl: prefs.lanServerUrl,
          accessToken: auth.accessToken!,
        );
    if (ref.mounted) {
      state = users;
    }
  }
}

final adminUsersProvider =
    NotifierProvider<AdminUsersController, List<AdminStaffEntry>>(
      AdminUsersController.new,
    );

final class AuditLogsState {
  const AuditLogsState({
    this.entries = const <AuditLogEntry>[],
    this.total = 0,
    this.hasMore = false,
    this.isLoading = false,
    this.isVerifying = false,
    this.isExporting = false,
    this.errorMessage,
    this.filter = const AuditLogFilter(),
    this.summary = const AuditLogSummary(),
    this.verifyResult,
  });

  final List<AuditLogEntry> entries;
  final int total;
  final bool hasMore;
  final bool isLoading;
  final bool isVerifying;
  final bool isExporting;
  final String? errorMessage;
  final AuditLogFilter filter;
  final AuditLogSummary summary;
  final AuditChainVerifyResult? verifyResult;

  AuditLogsState copyWith({
    List<AuditLogEntry>? entries,
    int? total,
    bool? hasMore,
    bool? isLoading,
    bool? isVerifying,
    bool? isExporting,
    String? errorMessage,
    bool clearError = false,
    AuditLogFilter? filter,
    AuditLogSummary? summary,
    AuditChainVerifyResult? verifyResult,
    bool clearVerify = false,
  }) {
    return AuditLogsState(
      entries: entries ?? this.entries,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isVerifying: isVerifying ?? this.isVerifying,
      isExporting: isExporting ?? this.isExporting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      filter: filter ?? this.filter,
      summary: summary ?? this.summary,
      verifyResult: clearVerify ? null : (verifyResult ?? this.verifyResult),
    );
  }
}

const String _auditGenesisHash =
    '0000000000000000000000000000000000000000000000000000000000000000';

String _computeLocalAuditHash({
  required int seqNo,
  required String prevHash,
  required String id,
  required DateTime createdAt,
  String? actorUserId,
  String? actorDeviceId,
  String? actorIp,
  required String action,
  required AuditCategory category,
  required AuditSeverity severity,
  required AuditOutcome outcome,
  required String targetType,
  String? targetId,
  String? requestId,
  required String metadataJson,
}) {
  final payload = [
    'v1',
    '$seqNo',
    prevHash,
    id,
    '${createdAt.millisecondsSinceEpoch}',
    actorUserId ?? '',
    actorDeviceId ?? '',
    actorIp ?? '',
    action,
    category.wireValue,
    severity.wireValue,
    outcome.wireValue,
    targetType,
    targetId ?? '',
    requestId ?? '',
    metadataJson,
  ].join('|');
  return sha256.convert(utf8.encode(payload)).toString();
}

String _escapeLocalCsvCell(String raw) {
  final neutralized = RegExp(r'^[=+\-@\t\r]').hasMatch(raw) ? "'$raw" : raw;
  return '"${neutralized.replaceAll('"', '""')}"';
}

class AuditLogsController extends Notifier<AuditLogsState> {
  static const int _pageSize = 50;

  final List<AuditLogEntry> _previewStore = <AuditLogEntry>[];

  AuditLogEntry _makeChainedPreviewEntry({
    required int seqNo,
    required String prevHash,
    required String id,
    String? actorEmployeeCode,
    String? actorFullName,
    String? actorIp,
    String? userAgent,
    String? requestId,
    required AuditCategory category,
    required AuditSeverity severity,
    required AuditOutcome outcome,
    required String action,
    required String targetType,
    String? targetId,
    required String metadataJson,
    required DateTime createdAt,
  }) {
    final truncated = DateTime.fromMillisecondsSinceEpoch(
      createdAt.millisecondsSinceEpoch,
      isUtc: true,
    );
    final hash = _computeLocalAuditHash(
      seqNo: seqNo,
      prevHash: prevHash,
      id: id,
      createdAt: truncated,
      actorIp: actorIp,
      action: action,
      category: category,
      severity: severity,
      outcome: outcome,
      targetType: targetType,
      targetId: targetId,
      requestId: requestId,
      metadataJson: metadataJson,
    );
    return AuditLogEntry(
      id: id,
      seqNo: seqNo,
      actorEmployeeCode: actorEmployeeCode,
      actorFullName: actorFullName,
      actorIp: actorIp,
      userAgent: userAgent,
      requestId: requestId,
      category: category,
      severity: severity,
      outcome: outcome,
      action: action,
      targetType: targetType,
      targetId: targetId,
      metadataJson: metadataJson,
      prevHash: prevHash,
      entryHash: hash,
      createdAt: truncated,
    );
  }

  void _seedPreviewIfEmpty() {
    if (_previewStore.isNotEmpty) return;
    final now = DateTime.now().toUtc();
    final e1 = _makeChainedPreviewEntry(
      seqNo: 1,
      prevHash: _auditGenesisHash,
      id: 'audit-seed-1',
      actorEmployeeCode: 'ADMIN001',
      actorFullName: 'Quản trị viên CNTT',
      actorIp: '10.0.2.15',
      userAgent: 'BVDKKH-Message/0.1.0 (Windows)',
      requestId: 'req-seed-0001',
      category: AuditCategory.admin,
      severity: AuditSeverity.info,
      outcome: AuditOutcome.success,
      action: 'admin.provision_user',
      targetType: 'user',
      metadataJson: '{"employee_code":"DD0108","role":"nurse"}',
      createdAt: now.subtract(const Duration(hours: 4)),
    );
    final e2 = _makeChainedPreviewEntry(
      seqNo: 2,
      prevHash: e1.entryHash,
      id: 'audit-seed-2',
      actorEmployeeCode: 'BS0012',
      actorFullName: 'BS. Nguyễn Lan Anh',
      actorIp: '10.0.2.42',
      userAgent: 'BVDKKH-Message/0.1.0 (Windows)',
      requestId: 'req-seed-0002',
      category: AuditCategory.auth,
      severity: AuditSeverity.warning,
      outcome: AuditOutcome.failure,
      action: 'auth.login_failed',
      targetType: 'user',
      metadataJson: '{"employee_code":"BS0012","reason":"invalid_password"}',
      createdAt: now.subtract(const Duration(hours: 1)),
    );
    final e3 = _makeChainedPreviewEntry(
      seqNo: 3,
      prevHash: e2.entryHash,
      id: 'audit-seed-3',
      actorEmployeeCode: 'ADMIN001',
      actorFullName: 'Quản trị viên CNTT',
      actorIp: '10.0.2.15',
      userAgent: 'BVDKKH-Message/0.1.0 (Windows)',
      requestId: 'req-seed-0003',
      category: AuditCategory.auth,
      severity: AuditSeverity.info,
      outcome: AuditOutcome.success,
      action: 'auth.login',
      targetType: 'user',
      metadataJson: '{"employee_code":"ADMIN001","platform":"windows"}',
      createdAt: now.subtract(const Duration(minutes: 15)),
    );
    _previewStore.addAll([e1, e2, e3]);
  }

  AuditLogsState _buildPreviewState(AuditLogFilter filter) {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 24));
    var total24h = 0;
    var critical24h = 0;
    var warning24h = 0;
    var failure24h = 0;
    for (final e in _previewStore) {
      if (!e.createdAt.isBefore(cutoff)) {
        total24h++;
        if (e.severity == AuditSeverity.critical) critical24h++;
        if (e.severity == AuditSeverity.warning) warning24h++;
        if (e.outcome != AuditOutcome.success) failure24h++;
      }
    }

    final q = filter.query.trim().toLowerCase();
    final filtered = _previewStore.reversed.where((e) {
      if (filter.category != null && e.category != filter.category) return false;
      if (filter.severity != null && e.severity != filter.severity) return false;
      if (filter.outcome != null && e.outcome != filter.outcome) return false;
      if (filter.from != null && e.createdAt.isBefore(filter.from!)) {
        return false;
      }
      if (filter.to != null && e.createdAt.isAfter(filter.to!)) return false;
      if (q.isNotEmpty) {
        final hay = [
          e.action,
          e.targetType,
          e.metadataJson,
          e.requestId ?? '',
          e.actorIp ?? '',
          e.actorEmployeeCode ?? '',
          e.actorFullName ?? '',
        ].join(' ').toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return state.copyWith(
      entries: filtered,
      total: filtered.length,
      hasMore: false,
      isLoading: false,
      clearError: true,
      filter: filter,
      summary: AuditLogSummary(
        total24h: total24h,
        critical24h: critical24h,
        warning24h: warning24h,
        failure24h: failure24h,
      ),
    );
  }

  @override
  AuditLogsState build() {
    final isLive = ref.watch(
      authControllerProvider.select((s) => s.isLiveServerMode),
    );
    if (isLive) {
      return const AuditLogsState();
    }
    _seedPreviewIfEmpty();
    final cutoff = DateTime.now().toUtc().subtract(const Duration(hours: 24));
    final items = _previewStore.reversed.toList();
    return AuditLogsState(
      entries: items,
      total: items.length,
      hasMore: false,
      summary: AuditLogSummary(
        total24h: items.where((e) => !e.createdAt.isBefore(cutoff)).length,
        critical24h: items
            .where((e) => e.severity == AuditSeverity.critical)
            .length,
        warning24h: items
            .where((e) => e.severity == AuditSeverity.warning)
            .length,
        failure24h: items.where((e) => e.outcome != AuditOutcome.success).length,
      ),
    );
  }

  void append({
    required String action,
    required String targetType,
    required String metadata,
    AuditSeverity severity = AuditSeverity.info,
    AuditOutcome outcome = AuditOutcome.success,
  }) {
    final last = _previewStore.isEmpty ? null : _previewStore.last;
    final entry = _makeChainedPreviewEntry(
      seqNo: (last?.seqNo ?? 0) + 1,
      prevHash: last?.entryHash ?? _auditGenesisHash,
      id: const Uuid().v4(),
      actorEmployeeCode: 'ADMIN001',
      actorFullName: 'Quản trị viên CNTT',
      actorIp: '127.0.0.1',
      userAgent: 'BVDKKH-Message (Preview)',
      requestId: 'req-${const Uuid().v4().substring(0, 8)}',
      category: AuditCategory.inferFromAction(action),
      severity: severity,
      outcome: outcome,
      action: action,
      targetType: targetType,
      metadataJson: metadata,
      createdAt: DateTime.now().toUtc(),
    );
    _previewStore.add(entry);
    state = _buildPreviewState(state.filter);
  }

  Future<void> applyFilter(AuditLogFilter filter) async {
    state = state.copyWith(filter: filter);
    await refreshFromServer(filterOverride: filter);
  }

  Future<void> resetFilters() async {
    const empty = AuditLogFilter();
    state = state.copyWith(filter: empty);
    await refreshFromServer(filterOverride: empty);
  }

  Future<void> refreshFromServer({AuditLogFilter? filterOverride}) async {
    final activeFilter = filterOverride ?? state.filter;
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) {
      state = _buildPreviewState(activeFilter);
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      filter: activeFilter,
    );
    try {
      final prefs = ref.read(appPreferencesProvider);
      final page = await ref
          .read(hospitalApiClientProvider)
          .adminSearchAuditLogs(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            filter: activeFilter,
            limit: _pageSize,
            offset: 0,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        entries: page.items,
        total: page.total,
        hasMore: page.hasMore,
        summary: page.summary,
        isLoading: false,
        clearError: true,
      );
    } catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải nhật ký kiểm toán: $err',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore) return;
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final page = await ref
          .read(hospitalApiClientProvider)
          .adminSearchAuditLogs(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            filter: state.filter,
            limit: _pageSize,
            offset: state.entries.length,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        entries: [...state.entries, ...page.items],
        total: page.total,
        hasMore: page.hasMore,
        summary: page.summary,
        isLoading: false,
      );
    } catch (err) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Không thể tải thêm nhật ký: $err',
      );
    }
  }

  Future<AuditChainVerifyResult> verifyIntegrity() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) {
      var expectedPrev = _auditGenesisHash;
      var expectedSeq = 1;
      for (final e in _previewStore) {
        final computed = _computeLocalAuditHash(
          seqNo: e.seqNo,
          prevHash: e.prevHash,
          id: e.id,
          createdAt: e.createdAt,
          actorUserId: e.actorUserId,
          actorDeviceId: e.actorDeviceId,
          actorIp: e.actorIp,
          action: e.action,
          category: e.category,
          severity: e.severity,
          outcome: e.outcome,
          targetType: e.targetType,
          targetId: e.targetId,
          requestId: e.requestId,
          metadataJson: e.metadataJson,
        );
        if (e.seqNo != expectedSeq ||
            e.prevHash != expectedPrev ||
            e.entryHash != computed) {
          final broken = AuditChainVerifyResult(
            valid: false,
            checkedCount: expectedSeq - 1,
            firstBrokenSeq: e.seqNo,
            firstBrokenId: e.id,
            latestSeq: expectedSeq - 1,
            latestHash: expectedPrev,
            message: 'Phát hiện dữ liệu không toàn vẹn tại seq #${e.seqNo}',
          );
          state = state.copyWith(verifyResult: broken);
          return broken;
        }
        expectedPrev = e.entryHash;
        expectedSeq++;
      }
      final ok = AuditChainVerifyResult(
        valid: true,
        checkedCount: _previewStore.length,
        latestSeq: _previewStore.isEmpty ? 0 : _previewStore.last.seqNo,
        latestHash: _previewStore.isEmpty ? null : _previewStore.last.entryHash,
        message:
            'Chuỗi băm SHA-256 toàn vẹn (${_previewStore.length} bản ghi xem trước).',
      );
      state = state.copyWith(verifyResult: ok);
      return ok;
    }

    state = state.copyWith(isVerifying: true, clearError: true);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final res = await ref
          .read(hospitalApiClientProvider)
          .adminVerifyAuditChain(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
          );
      if (!ref.mounted) return res;
      state = state.copyWith(isVerifying: false, verifyResult: res);
      await refreshFromServer();
      return res;
    } catch (err) {
      if (!ref.mounted) rethrow;
      state = state.copyWith(
        isVerifying: false,
        errorMessage: 'Không thể kiểm tra toàn vẹn: $err',
      );
      rethrow;
    }
  }

  Future<String> exportLogs({required String format}) async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) {
      if (format == 'json') {
        return const JsonEncoder.withIndent('  ').convert(
          state.entries.map((e) => e.toJson()).toList(),
        );
      }
      final buf = StringBuffer('\uFEFF')
        ..write(
          'seq_no,created_at,severity,outcome,category,action,actor_employee_code,actor_full_name,actor_ip,request_id,target_type,metadata_json,prev_hash,entry_hash\r\n',
        );
      for (final e in state.entries) {
        buf
          ..write(
            [
              '${e.seqNo}',
              e.createdAt.toUtc().toIso8601String(),
              e.severity.wireValue,
              e.outcome.wireValue,
              e.category.wireValue,
              e.action,
              e.actorEmployeeCode ?? '',
              e.actorFullName ?? '',
              e.actorIp ?? '',
              e.requestId ?? '',
              e.targetType,
              e.metadataJson,
              e.prevHash,
              e.entryHash,
            ].map(_escapeLocalCsvCell).join(','),
          )
          ..write('\r\n');
      }
      return buf.toString();
    }

    state = state.copyWith(isExporting: true, clearError: true);
    try {
      final prefs = ref.read(appPreferencesProvider);
      final data = await ref
          .read(hospitalApiClientProvider)
          .adminExportAuditLogs(
            baseUrl: prefs.lanServerUrl,
            accessToken: auth.accessToken!,
            filter: state.filter,
            format: format,
          );
      if (ref.mounted) {
        state = state.copyWith(isExporting: false);
        await refreshFromServer();
      }
      return data;
    } catch (err) {
      if (ref.mounted) {
        state = state.copyWith(
          isExporting: false,
          errorMessage: 'Không thể xuất nhật ký kiểm toán: $err',
        );
      }
      rethrow;
    }
  }
}

final auditLogsProvider =
    NotifierProvider<AuditLogsController, AuditLogsState>(
      AuditLogsController.new,
    );
