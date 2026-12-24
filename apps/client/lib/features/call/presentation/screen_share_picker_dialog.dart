import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;

import '../../../core/theme/app_theme.dart';

/// Opens a hospital-themed screen/window picker powered by `flutter_webrtc`'s
/// `desktopCapturer`, which also populates the native Windows source list
/// required before `getDisplayMedia` can succeed.
Future<rtc.DesktopCapturerSource?> showScreenSharePickerDialog(
  BuildContext context,
) {
  return showDialog<rtc.DesktopCapturerSource>(
    context: context,
    builder: (_) => const _ScreenSharePickerDialog(),
  );
}

class _ScreenSharePickerDialog extends StatefulWidget {
  const _ScreenSharePickerDialog();

  @override
  State<_ScreenSharePickerDialog> createState() =>
      _ScreenSharePickerDialogState();
}

class _ScreenSharePickerDialogState extends State<_ScreenSharePickerDialog> {
  final Map<String, rtc.DesktopCapturerSource> _screens = {};
  final Map<String, rtc.DesktopCapturerSource> _windows = {};
  final List<StreamSubscription<rtc.DesktopCapturerSource>> _subs = [];
  rtc.DesktopCapturerSource? _selected;
  int _tabIndex = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _subs.add(
      rtc.desktopCapturer.onAdded.stream.listen((src) {
        if (!mounted) return;
        setState(() {
          if (src.type == rtc.SourceType.Screen) {
            _screens[src.id] = src;
          } else {
            _windows[src.id] = src;
          }
        });
      }),
    );
    _subs.add(
      rtc.desktopCapturer.onRemoved.stream.listen((src) {
        if (!mounted) return;
        setState(() {
          _screens.remove(src.id);
          _windows.remove(src.id);
          if (_selected?.id == src.id) {
            _selected = null;
          }
        });
      }),
    );
    _subs.add(
      rtc.desktopCapturer.onThumbnailChanged.stream.listen((src) {
        if (!mounted) return;
        setState(() {
          if (src.type == rtc.SourceType.Screen) {
            _screens[src.id] = src;
          } else {
            _windows[src.id] = src;
          }
        });
      }),
    );
    unawaited(_loadSources());
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    super.dispose();
  }

  Future<void> _loadSources() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await rtc.desktopCapturer.getSources(
        types: const [rtc.SourceType.Screen, rtc.SourceType.Window],
        thumbnailSize: rtc.ThumbnailSize(320, 180),
      );
      if (!mounted) return;
      _screens.clear();
      _windows.clear();
      for (final src in list) {
        if (src.type == rtc.SourceType.Screen) {
          _screens[src.id] = src;
        } else {
          _windows[src.id] = src;
        }
      }
      _selected ??= _screens.values.firstOrNull ?? _windows.values.firstOrNull;
      setState(() => _loading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không thể lấy danh sách màn hình: $err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = (_tabIndex == 0 ? _screens.values : _windows.values).toList();

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.border),
      ),
      child: SizedBox(
        width: 680,
        height: 520,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.screen_share_outlined, size: 20, color: p.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chọn màn hình hoặc cửa sổ cần chia sẻ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.inkPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tải lại danh sách',
                    onPressed: _loadSources,
                    icon: const Icon(Icons.refresh_outlined, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    icon: const Icon(Icons.desktop_windows_outlined, size: 16),
                    label: Text('Toàn màn hình (${_screens.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: const Icon(Icons.web_asset_outlined, size: 16),
                    label: Text('Cửa sổ ứng dụng (${_windows.length})'),
                  ),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (sel) {
                  setState(() => _tabIndex = sel.first);
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? Center(
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.crimsonInk, fontSize: 13),
                        ),
                      )
                    : items.isEmpty
                    ? Center(
                        child: Text(
                          'Không tìm thấy nguồn chia sẻ nào.',
                          style: TextStyle(color: p.inkMuted, fontSize: 13),
                        ),
                      )
                    : GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 1.45,
                            ),
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final src = items[idx];
                          final isSelected = _selected?.id == src.id;
                          final Uint8List? thumb =
                              src.thumbnail != null && src.thumbnail!.isNotEmpty
                              ? src.thumbnail
                              : null;
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _selected = src),
                            onDoubleTap: () => Navigator.of(context).pop(src),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? p.primarySoft
                                    : p.canvas,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected ? p.primary : p.border,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: ColoredBox(
                                        color: const Color(0xFF0A162B),
                                        child: thumb != null
                                            ? Image.memory(
                                                thumb,
                                                fit: BoxFit.contain,
                                                gaplessPlayback: true,
                                              )
                                            : Icon(
                                                src.type ==
                                                        rtc.SourceType.Screen
                                                    ? Icons
                                                          .desktop_windows_outlined
                                                    : Icons.web_asset_outlined,
                                                color: AppTheme.onRailMuted,
                                                size: 32,
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    src.name.isEmpty
                                        ? (src.type == rtc.SourceType.Screen
                                              ? 'Màn hình ${idx + 1}'
                                              : 'Cửa sổ ứng dụng')
                                        : src.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: p.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Hủy'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _selected == null
                        ? null
                        : () => Navigator.of(context).pop(_selected),
                    icon: const Icon(Icons.screen_share_outlined, size: 16),
                    label: const Text('Bắt đầu chia sẻ'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
