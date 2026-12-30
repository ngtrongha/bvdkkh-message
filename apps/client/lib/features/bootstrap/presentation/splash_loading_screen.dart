import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../core/config/app_build_info.dart';
import '../../../core/services/app_storage_paths.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hospital_brand_widgets.dart';
import '../../../data/local/db/app_database.dart';
import '../../../data/local/preferences/app_preferences.dart';
import '../../../data/remote/frb_rust_core_service.dart';
import '../../../data/remote/hospital_api_client.dart';
import '../../../data/remote/rust_core_service.dart';
import '../../../data/repositories/chat_repository.dart';
import '../../../domain/models/staff_user.dart';
import '../../../main.dart';
import '../../auth/providers/auth_providers.dart';
import '../../chat/providers/chat_providers.dart';

enum BootstrapStepState { pending, running, done, warning, failed }

final class BootstrapStep {
  const BootstrapStep({
    required this.title,
    this.detail = '',
    this.state = BootstrapStepState.pending,
  });

  final String title;
  final String detail;
  final BootstrapStepState state;

  BootstrapStep copyWith({
    String? title,
    String? detail,
    BootstrapStepState? state,
  }) {
    return BootstrapStep(
      title: title ?? this.title,
      detail: detail ?? this.detail,
      state: state ?? this.state,
    );
  }
}

final class BootstrapBundle {
  const BootstrapBundle({
    required this.preferences,
    required this.rustCore,
    required this.database,
    required this.serverReachable,
    this.initialAuthSession,
    this.warningNote,
  });

  final AppPreferences preferences;
  final RustCoreService rustCore;
  final AppDatabase database;
  final bool serverReachable;
  final AuthSession? initialAuthSession;
  final String? warningNote;
}

typedef BootstrapProgressCallback =
    void Function(
      double progress,
      List<BootstrapStep> steps,
      String activeLabel,
    );

typedef BootstrapRunner =
    Future<BootstrapBundle> Function(BootstrapProgressCallback onProgress);

/// Immediate frame-1 root shell that displays a crisp white, animated
/// BVDKKH-Message splash screen with live startup progress before handing off
/// cleanly to `HospitalChatApp`.
class HospitalBootstrapApp extends StatefulWidget {
  const HospitalBootstrapApp({
    super.key,
    this.bootstrapRunner,
    this.openPreferences,
    this.initRustCore,
    this.openDatabase,
    this.checkServerHealth,
    this.stepDelay = const Duration(milliseconds: 140),
    this.completionDelay = const Duration(milliseconds: 320),
  });

  final BootstrapRunner? bootstrapRunner;
  final Future<AppPreferences> Function()? openPreferences;
  final Future<RustCoreService> Function()? initRustCore;
  final AppDatabase Function()? openDatabase;
  final Future<bool> Function(String baseUrl, RustCoreService rustCore)?
  checkServerHealth;
  final Duration stepDelay;
  final Duration completionDelay;

  @override
  State<HospitalBootstrapApp> createState() => _HospitalBootstrapAppState();
}

class _HospitalBootstrapAppState extends State<HospitalBootstrapApp> {
  static List<BootstrapStep> _initialSteps() => <BootstrapStep>[
    const BootstrapStep(title: 'Khởi tạo giao diện và cấu hình hệ thống'),
    const BootstrapStep(title: 'Mở kho cấu hình mã hóa cục bộ (Hive AES-256)'),
    const BootstrapStep(
      title: 'Nạp lõi mật mã & truyền tải Rust (client_core.dll)',
    ),
    const BootstrapStep(
      title: 'Khởi tạo cơ sở dữ liệu SQLite & chỉ mục FTS5',
    ),
    const BootstrapStep(title: 'Kiểm tra kết nối máy chủ nội bộ LAN'),
  ];

  double _progress = 0.08;
  String _activeLabel = 'Đang khởi động hệ thống...';
  List<BootstrapStep> _steps = _initialSteps();
  BootstrapBundle? _bundle;
  String? _errorMessage;
  Timer? _transitionTimer;
  int _runGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startBootstrap();
      }
    });
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    super.dispose();
  }

  void _updateProgress(
    int generation,
    double progress,
    List<BootstrapStep> steps,
    String activeLabel,
  ) {
    if (!mounted || generation != _runGeneration) return;
    setState(() {
      _progress = progress.clamp(0.0, 1.0);
      _steps = List<BootstrapStep>.from(steps);
      _activeLabel = activeLabel;
    });
  }

  Future<void> _pauseStep() async {
    if (widget.stepDelay > Duration.zero) {
      await Future<void>.delayed(widget.stepDelay);
    }
  }

  Future<void> _startBootstrap() async {
    _transitionTimer?.cancel();
    final gen = ++_runGeneration;
    setState(() {
      _bundle = null;
      _errorMessage = null;
      _progress = 0.08;
      _steps = _initialSteps();
      _activeLabel = 'Đang khởi động hệ thống...';
    });

    try {
      final runner = widget.bootstrapRunner ?? _defaultBootstrapRunner;
      final bundle = await runner(
        (progress, steps, activeLabel) =>
            _updateProgress(gen, progress, steps, activeLabel),
      );
      if (!mounted || gen != _runGeneration) return;

      setState(() {
        _progress = 1.0;
        _activeLabel = bundle.serverReachable
            ? 'Sẵn sàng — Đã kết nối máy chủ LAN'
            : 'Sẵn sàng — Chế độ ngoại tuyến cục bộ';
      });

      if (widget.completionDelay == Duration.zero) {
        setState(() => _bundle = bundle);
      } else {
        _transitionTimer = Timer(widget.completionDelay, () {
          if (mounted && gen == _runGeneration) {
            setState(() => _bundle = bundle);
          }
        });
      }
    } catch (err) {
      if (!mounted || gen != _runGeneration) return;
      setState(() {
        _errorMessage = err.toString();
        _activeLabel = 'Khởi động gặp sự cố';
      });
    }
  }

  Future<BootstrapBundle> _defaultBootstrapRunner(
    BootstrapProgressCallback onProgress,
  ) async {
    // Must be a fresh mutable list so stage statuses can update safely.
    final steps = _initialSteps();

    // Stage 1: UI & system ready
    steps[0] = steps[0].copyWith(
      state: BootstrapStepState.done,
      detail: 'Windows Desktop • Segoe UI nội bộ',
    );
    onProgress(0.18, steps, 'Đang mở kho cấu hình mã hóa cục bộ...');
    await _pauseStep();

    // Stage 2: Encrypted Hive preferences (with auto-recovery)
    steps[1] = steps[1].copyWith(state: BootstrapStepState.running);
    onProgress(0.28, steps, 'Đang mở kho cấu hình mã hóa cục bộ...');
    final prefsLoader = widget.openPreferences ?? () => AppPreferences.open();
    final prefs = await prefsLoader().timeout(
      const Duration(seconds: 5),
      onTimeout: () => MemoryAppPreferences(),
    );
    final isInMemoryPrefs = prefs is MemoryAppPreferences;
    steps[1] = steps[1].copyWith(
      state: isInMemoryPrefs
          ? BootstrapStepState.warning
          : BootstrapStepState.done,
      detail: isInMemoryPrefs
          ? 'Đang dùng bộ nhớ tạm cục bộ'
          : 'Đã nạp cấu hình an toàn',
    );
    onProgress(0.42, steps, 'Đang nạp lõi mật mã & truyền tải Rust...');
    await _pauseStep();

    // Stage 3: Rust native FFI core
    steps[2] = steps[2].copyWith(state: BootstrapStepState.running);
    onProgress(0.50, steps, 'Đang nạp lõi mật mã & truyền tải Rust...');
    final rustLoader =
        widget.initRustCore ?? () => FrbRustCoreService.initializeOrFallback();
    final rustCore = await rustLoader().timeout(
      const Duration(seconds: 4),
      onTimeout: () => const DartFallbackRustCoreService(),
    );
    steps[2] = steps[2].copyWith(
      state: BootstrapStepState.done,
      detail: rustCore.ping(),
    );
    onProgress(0.64, steps, 'Đang khởi tạo cơ sở dữ liệu SQLite & FTS5...');
    await _pauseStep();

    // Stage 4: Local Drift SQLite + FTS5 warm-up
    steps[3] = steps[3].copyWith(state: BootstrapStepState.running);
    onProgress(0.72, steps, 'Đang khởi tạo cơ sở dữ liệu SQLite & FTS5...');
    final dbKey = widget.openDatabase == null && !isInMemoryPrefs
        ? await AppPreferences.loadOrCreateDatabaseKey()
        : null;
    final database = widget.openDatabase != null
        ? widget.openDatabase!()
        : openHospitalDatabase(encryptionKey: dbKey);
    try {
      final cachedCount =
          (await database.select(database.localConversations).get()).length;
      final dbDetail = cachedCount > 0
          ? 'Đã nạp $cachedCount cuộc trò chuyện lưu cục bộ'
          : 'Cơ sở dữ liệu trống — Sẵn sàng đồng bộ';
      steps[3] = steps[3].copyWith(
        state: BootstrapStepState.done,
        detail: dbDetail,
      );
    } catch (_) {
      steps[3] = steps[3].copyWith(
        state: BootstrapStepState.warning,
        detail: 'Khởi tạo ở chế độ dự phòng',
      );
    }
    onProgress(0.84, steps, 'Đang kiểm tra kết nối máy chủ nội bộ LAN...');
    unawaited(AppStoragePaths.pruneOldCacheFiles());
    await _pauseStep();

    // Stage 5: Internal LAN health check
    steps[4] = steps[4].copyWith(state: BootstrapStepState.running);
    onProgress(0.90, steps, 'Đang kiểm tra kết nối ${prefs.lanServerUrl}...');
    final api = HospitalApiClient(rustCore: rustCore)
      ..pinnedCaPem = prefs.cachedPinnedCaPem;
    final healthCheck =
        widget.checkServerHealth ??
        (String url, RustCoreService core) =>
            (HospitalApiClient(rustCore: core)
                  ..pinnedCaPem = prefs.cachedPinnedCaPem)
                .checkHealth(url);
    final serverHealthy = await healthCheck(
      prefs.lanServerUrl,
      rustCore,
    ).timeout(const Duration(seconds: 2), onTimeout: () => false);

    AuthSession? restoredSession;
    if (prefs.keepSignedIn && prefs.hasSavedSession) {
      onProgress(0.95, steps, 'Đang khôi phục phiên đăng nhập...');
      if (prefs.savedSessionIsLive &&
          serverHealthy &&
          prefs.savedRefreshToken.isNotEmpty) {
        try {
          final tokens = await api
              .refreshToken(
                baseUrl: prefs.lanServerUrl,
                deviceId: prefs.getOrCreateDeviceId(),
                refreshToken: prefs.savedRefreshToken,
              )
              .timeout(const Duration(seconds: 4));
          final user = _staffFromTokenPayload(tokens);
          await prefs.saveAuthSession(
            user: user,
            isLiveServerMode: true,
            accessToken: tokens.accessToken,
            refreshToken: tokens.refreshToken,
          );
          restoredSession = AuthSession(
            user: user,
            accessToken: tokens.accessToken,
            isLiveServerMode: true,
            isLocked: false,
          );
        } on HospitalApiException catch (err) {
          if (err.statusCode == 401 || err.statusCode == 403) {
            await prefs.clearSavedSession();
          } else {
            restoredSession = await _fallbackRestoreSession(
              api: api,
              prefs: prefs,
              database: database,
              rustCore: rustCore,
              serverHealthy: serverHealthy,
            );
          }
        } catch (_) {
          restoredSession = await _fallbackRestoreSession(
            api: api,
            prefs: prefs,
            database: database,
            rustCore: rustCore,
            serverHealthy: serverHealthy,
          );
        }
      } else {
        final cachedUser = prefs.loadSavedSessionUser();
        if (cachedUser != null) {
          restoredSession = AuthSession(
            user: cachedUser,
            isLiveServerMode: false,
            isLocked: false,
          );
          if (!prefs.savedSessionIsLive) {
            await ChatRepository(
              database: database,
              preferences: prefs,
              rustCore: rustCore,
            ).seedDemoHospitalDataIfEmpty();
          }
        }
      }
    }

    final restoredName = restoredSession?.user?.fullName;
    steps[4] = steps[4].copyWith(
      state: serverHealthy
          ? BootstrapStepState.done
          : BootstrapStepState.warning,
      detail: restoredName != null
          ? 'Đã khôi phục phiên • $restoredName'
          : (serverHealthy
                ? 'Đã kết nối ${prefs.lanServerUrl}'
                : 'Chưa kết nối LAN — Sẵn sàng chế độ ngoại tuyến'),
    );
    onProgress(
      1.0,
      steps,
      restoredName != null
          ? 'Sẵn sàng — Khôi phục phiên $restoredName'
          : (serverHealthy
                ? 'Sẵn sàng — Đã kết nối máy chủ LAN'
                : 'Sẵn sàng — Chế độ ngoại tuyến cục bộ'),
    );

    return BootstrapBundle(
      preferences: prefs,
      rustCore: rustCore,
      database: database,
      serverReachable: serverHealthy,
      initialAuthSession: restoredSession,
    );
  }

  StaffUser _staffFromTokenPayload(AuthTokenPayload tokens) => StaffUser(
    id: tokens.userId,
    employeeCode: tokens.employeeCode,
    fullName: tokens.fullName,
    title: tokens.title.isNotEmpty
        ? tokens.title
        : (tokens.role == UserRole.admin
              ? 'Quản trị viên CNTT'
              : 'Nhân viên bệnh viện'),
    departmentId: tokens.departmentId,
    role: tokens.role,
    presence: tokens.presence,
    positionId: tokens.positionId,
    positionName: tokens.positionName,
    avatarVersion: tokens.avatarVersion,
    permissions: tokens.permissions,
    effectiveVisibilityScope: tokens.effectiveVisibilityScope,
    visibleDepartmentIds: tokens.visibleDepartmentIds,
  );

  Future<AuthSession?> _fallbackRestoreSession({
    required HospitalApiClient api,
    required AppPreferences prefs,
    required AppDatabase database,
    required RustCoreService rustCore,
    required bool serverHealthy,
  }) async {
    if (serverHealthy && prefs.savedAccessToken.isNotEmpty) {
      try {
        final me = await api
            .fetchMe(
              baseUrl: prefs.lanServerUrl,
              accessToken: prefs.savedAccessToken,
            )
            .timeout(const Duration(seconds: 3));
        return AuthSession(
          user: me,
          accessToken: prefs.savedAccessToken,
          isLiveServerMode: true,
          isLocked: false,
        );
      } catch (_) {}
    }
    final cachedUser = prefs.loadSavedSessionUser();
    if (cachedUser == null) return null;
    if (!prefs.savedSessionIsLive) {
      await ChatRepository(
        database: database,
        preferences: prefs,
        rustCore: rustCore,
      ).seedDemoHospitalDataIfEmpty();
    }
    return AuthSession(
      user: cachedUser,
      isLiveServerMode: false,
      isLocked: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bundle = _bundle;
    final Widget child = bundle != null
        ? KeyedSubtree(
            key: const ValueKey('hospital_chat_app'),
            child: ProviderScope(
              overrides: [
                appPreferencesProvider.overrideWithValue(bundle.preferences),
                rustCoreServiceProvider.overrideWithValue(bundle.rustCore),
                appDatabaseProvider.overrideWithValue(bundle.database),
                initialAuthSessionProvider.overrideWithValue(
                  bundle.initialAuthSession,
                ),
              ],
              child: const HospitalChatApp(),
            ),
          )
        : KeyedSubtree(
            key: const ValueKey('splash_loading_app'),
            child: MaterialApp(
              title: 'BVDKKH-Message',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: ThemeMode.light,
              home: SplashLoadingScreen(
                progress: _progress,
                activeLabel: _activeLabel,
                steps: _steps,
                errorMessage: _errorMessage,
                onRetry: _startBootstrap,
              ),
            ),
          );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: child,
      ),
    );
  }
}

class SplashLoadingScreen extends StatefulWidget {
  const SplashLoadingScreen({
    super.key,
    required this.progress,
    required this.activeLabel,
    required this.steps,
    this.errorMessage,
    this.onRetry,
  });

  final double progress;
  final String activeLabel;
  final List<BootstrapStep> steps;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  State<SplashLoadingScreen> createState() => _SplashLoadingScreenState();
}

class _SplashLoadingScreenState extends State<SplashLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: AppTheme.motionEntrance,
    );
    _fade = CurvedAnimation(
      parent: _entranceController,
      curve: AppTheme.motionCurve,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: AppTheme.motionCurve,
      ),
    );
    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetProgress = widget.progress.clamp(0.0, 1.0);
    final isComplete = targetProgress >= 1.0 && widget.errorMessage == null;
    final hasError = widget.errorMessage != null;
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.canvas,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Crisp hospital emblem container (nested radius: 16 - 4 = 12)
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: p.border),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0D0F172A),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const HospitalAppLogo(size: 80, radius: 12),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Title & hospital identity
                    Text(
                      'BVDKKH-Message',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.inkPrimary,
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bệnh viện Đa khoa Khánh Hòa',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Center(
                      child: HospitalTricolorBar(width: 96, height: 3),
                    ),
                    const SizedBox(height: 24),

                    // Calm surface progress card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: p.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0A0F172A),
                            blurRadius: 16,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: targetProgress),
                            duration: AppTheme.motionNormal,
                            curve: AppTheme.motionCurve,
                            builder: (_, animatedProgress, _) {
                              final pct =
                                  (animatedProgress.clamp(0.0, 1.0) * 100)
                                      .round();
                              final barColor = hasError
                                  ? p.crimsonDot
                                  : (isComplete ? p.leafGreenDot : p.primary);
                              final pctColor = hasError
                                  ? p.crimsonInk
                                  : (isComplete ? p.leafGreenInk : p.primary);
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: AnimatedSwitcher(
                                          duration: AppTheme.motionFast,
                                          layoutBuilder:
                                              (currentChild, previousChildren) =>
                                                  Stack(
                                                    alignment:
                                                        Alignment.centerLeft,
                                                    children: [
                                                      ...previousChildren,
                                                      ?currentChild,
                                                    ],
                                                  ),
                                          child: Text(
                                            widget.activeLabel,
                                            key: ValueKey(widget.activeLabel),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: hasError
                                                  ? p.crimsonInk
                                                  : p.inkPrimary,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        '$pct%',
                                        style: AppTheme.tabular(
                                          TextStyle(
                                            color: pctColor,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: p.surfaceSubtle,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    alignment: Alignment.centerLeft,
                                    child: FractionallySizedBox(
                                      widthFactor:
                                          animatedProgress.clamp(0.0, 1.0),
                                      child: ColoredBox(
                                        color: barColor,
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          const Divider(),
                          const SizedBox(height: 12),
                          for (var i = 0; i < widget.steps.length; i++) ...[
                            _BootstrapStepRow(step: widget.steps[i]),
                            if (i < widget.steps.length - 1)
                              const SizedBox(height: 4),
                          ],
                        ],
                      ),
                    ),

                    if (hasError) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: p.crimsonSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.crimsonBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 18,
                                  color: p.crimsonInk,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.errorMessage!,
                                    style: TextStyle(
                                      color: p.crimsonInk,
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: widget.onRetry,
                              icon: const Icon(Icons.refresh_outlined, size: 16),
                              label: const Text('Thử khởi động lại'),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),
                    Text(
                      'Bảo mật Mức 1 • Mạng cách ly 100% LAN • ${AppBuildInfo.displayVersion}',
                      textAlign: TextAlign.center,
                      style: AppTheme.tabular(
                        TextStyle(
                          color: p.inkMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BootstrapStepRow extends StatelessWidget {
  const _BootstrapStepRow({required this.step});

  final BootstrapStep step;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isRunning = step.state == BootstrapStepState.running;

    final Widget leading = switch (step.state) {
      BootstrapStepState.done => Icon(
        Icons.check_circle_outline,
        key: const ValueKey('done'),
        size: 18,
        color: p.leafGreenDot,
      ),
      BootstrapStepState.warning => Icon(
        Icons.info_outline,
        key: const ValueKey('warning'),
        size: 18,
        color: p.amberDot,
      ),
      BootstrapStepState.failed => Icon(
        Icons.error_outline,
        key: const ValueKey('failed'),
        size: 18,
        color: p.crimsonDot,
      ),
      BootstrapStepState.running => SizedBox(
        key: const ValueKey('running'),
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(p.primary),
        ),
      ),
      BootstrapStepState.pending => Container(
        key: const ValueKey('pending'),
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: p.border,
          shape: BoxShape.circle,
        ),
      ),
    };

    final titleColor = switch (step.state) {
      BootstrapStepState.pending => p.inkMuted,
      BootstrapStepState.failed => p.crimsonInk,
      _ => p.inkPrimary,
    };

    return AnimatedContainer(
      duration: AppTheme.motionNormal,
      curve: AppTheme.motionCurve,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isRunning ? p.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isRunning ? p.border : Colors.transparent,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Center(
              child: AnimatedSwitcher(
                duration: AppTheme.motionFast,
                child: leading,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 13,
                    fontWeight: isRunning ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                if (step.detail.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    step.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.inkSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
