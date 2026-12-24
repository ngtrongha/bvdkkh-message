import 'dart:math';

import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../domain/models/admin_models.dart';
import '../../../domain/models/department.dart';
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

class AuditLogsController extends Notifier<List<AuditLogEntry>> {
  @override
  List<AuditLogEntry> build() {
    final isLive = ref.watch(
      authControllerProvider.select((s) => s.isLiveServerMode),
    );
    if (isLive) return const <AuditLogEntry>[];
    return [
      AuditLogEntry(
        id: 'audit-seed-1',
        action: 'auth.login',
        targetType: 'user',
        metadataJson: '{"employee_code":"ADMIN001","platform":"windows"}',
        createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
      ),
      AuditLogEntry(
        id: 'audit-seed-2',
        action: 'admin.provision_user',
        targetType: 'user',
        metadataJson: '{"employee_code":"DD0108","role":"nurse"}',
        createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      ),
    ];
  }

  void append({
    required String action,
    required String targetType,
    required String metadata,
  }) {
    state = [
      AuditLogEntry(
        id: const Uuid().v4(),
        action: action,
        targetType: targetType,
        metadataJson: metadata,
        createdAt: DateTime.now(),
      ),
      ...state,
    ];
  }

  Future<void> refreshFromServer() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isLiveServerMode || auth.accessToken == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final logs = await ref
        .read(hospitalApiClientProvider)
        .adminListAuditLogs(
          baseUrl: prefs.lanServerUrl,
          accessToken: auth.accessToken!,
        );
    if (ref.mounted) {
      state = logs;
    }
  }
}

final auditLogsProvider =
    NotifierProvider<AuditLogsController, List<AuditLogEntry>>(
      AuditLogsController.new,
    );
