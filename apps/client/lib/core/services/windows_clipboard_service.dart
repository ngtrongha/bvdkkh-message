import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ffi/ffi.dart';

/// Result returned when inspecting the Windows clipboard for files or images.
final class ClipboardMediaPayload {
  const ClipboardMediaPayload({
    this.filePaths = const <String>[],
    this.imagePngBytes,
  });

  final List<String> filePaths;
  final Uint8List? imagePngBytes;

  bool get isEmpty => filePaths.isEmpty && imagePngBytes == null;
}

typedef _OpenClipboardNative = Int32 Function(IntPtr hWndNewOwner);
typedef _OpenClipboardDart = int Function(int hWndNewOwner);

typedef _CloseClipboardNative = Int32 Function();
typedef _CloseClipboardDart = int Function();

typedef _IsClipboardFormatAvailableNative = Int32 Function(Uint32 format);
typedef _IsClipboardFormatAvailableDart = int Function(int format);

typedef _GetClipboardDataNative = Pointer<Void> Function(Uint32 uFormat);
typedef _GetClipboardDataDart = Pointer<Void> Function(int uFormat);

typedef _GlobalLockNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _GlobalLockDart = Pointer<Void> Function(Pointer<Void> hMem);

typedef _GlobalUnlockNative = Int32 Function(Pointer<Void> hMem);
typedef _GlobalUnlockDart = int Function(Pointer<Void> hMem);

typedef _GlobalSizeNative = IntPtr Function(Pointer<Void> hMem);
typedef _GlobalSizeDart = int Function(Pointer<Void> hMem);

typedef _DragQueryFileWNative =
    Uint32 Function(
      Pointer<Void> hDrop,
      Uint32 iFile,
      Pointer<Utf16> lpszFile,
      Uint32 cch,
    );
typedef _DragQueryFileWDart =
    int Function(
      Pointer<Void> hDrop,
      int iFile,
      Pointer<Utf16> lpszFile,
      int cch,
    );

/// Reads copied Explorer files (`CF_HDROP`) and screenshots/images (`CF_DIB`)
/// directly from the Windows clipboard via Win32 FFI.
///
/// Safe no-op on non-Windows platforms and during `flutter test`.
abstract final class WindowsClipboardService {
  static const int _cfDib = 8;
  static const int _cfHdrop = 15;
  static const int _maxFilesPerPaste = 10;

  static Future<ClipboardMediaPayload> readPayload() async {
    if (!Platform.isWindows || Platform.environment.containsKey('FLUTTER_TEST')) {
      return const ClipboardMediaPayload();
    }

    try {
      final user32 = DynamicLibrary.open('user32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final shell32 = DynamicLibrary.open('shell32.dll');

      final openClipboard = user32
          .lookupFunction<_OpenClipboardNative, _OpenClipboardDart>(
            'OpenClipboard',
          );
      final closeClipboard = user32
          .lookupFunction<_CloseClipboardNative, _CloseClipboardDart>(
            'CloseClipboard',
          );
      final isFormatAvailable = user32
          .lookupFunction<
            _IsClipboardFormatAvailableNative,
            _IsClipboardFormatAvailableDart
          >('IsClipboardFormatAvailable');
      final getClipboardData = user32
          .lookupFunction<_GetClipboardDataNative, _GetClipboardDataDart>(
            'GetClipboardData',
          );
      final globalLock = kernel32
          .lookupFunction<_GlobalLockNative, _GlobalLockDart>('GlobalLock');
      final globalUnlock = kernel32
          .lookupFunction<_GlobalUnlockNative, _GlobalUnlockDart>(
            'GlobalUnlock',
          );
      final globalSize = kernel32
          .lookupFunction<_GlobalSizeNative, _GlobalSizeDart>('GlobalSize');
      final dragQueryFileW = shell32
          .lookupFunction<_DragQueryFileWNative, _DragQueryFileWDart>(
            'DragQueryFileW',
          );

      final hasDrop = isFormatAvailable(_cfHdrop) != 0;
      final hasDib = isFormatAvailable(_cfDib) != 0;
      if (!hasDrop && !hasDib) {
        return const ClipboardMediaPayload();
      }

      if (openClipboard(0) == 0) {
        return const ClipboardMediaPayload();
      }

      Uint8List? dibCopy;
      final filePaths = <String>[];

      try {
        if (hasDrop) {
          final handle = getClipboardData(_cfHdrop);
          if (handle != nullptr) {
            final count = dragQueryFileW(handle, 0xFFFFFFFF, nullptr, 0);
            final limit = count > _maxFilesPerPaste ? _maxFilesPerPaste : count;
            for (var i = 0; i < limit; i++) {
              final len = dragQueryFileW(handle, i, nullptr, 0);
              if (len <= 0) continue;
              final buf = calloc<Uint16>(len + 1);
              try {
                dragQueryFileW(handle, i, buf.cast<Utf16>(), len + 1);
                final path = buf.cast<Utf16>().toDartString();
                if (path.isNotEmpty && FileSystemEntity.isFileSync(path)) {
                  filePaths.add(path);
                }
              } finally {
                calloc.free(buf);
              }
            }
          }
        } else if (hasDib) {
          final handle = getClipboardData(_cfDib);
          if (handle != nullptr) {
            final size = globalSize(handle);
            final ptr = globalLock(handle);
            if (ptr != nullptr && size > 0 && size <= 64 * 1024 * 1024) {
              try {
                dibCopy = Uint8List.fromList(ptr.cast<Uint8>().asTypedList(size));
              } finally {
                globalUnlock(handle);
              }
            }
          }
        }
      } finally {
        closeClipboard();
      }

      if (filePaths.isNotEmpty) {
        return ClipboardMediaPayload(filePaths: filePaths);
      }
      if (dibCopy != null) {
        final bmpBytes = buildBmpFromDib(dibCopy);
        if (bmpBytes != null) {
          final pngBytes = await _encodeBmpToPng(bmpBytes);
          if (pngBytes != null) {
            return ClipboardMediaPayload(imagePngBytes: pngBytes);
          }
        }
      }
    } catch (_) {
      // Fall back to regular text paste if Win32 clipboard access fails.
    }
    return const ClipboardMediaPayload();
  }

  /// Prepends a 14-byte `BITMAPFILEHEADER` to a raw Windows `CF_DIB` buffer so
  /// standard image decoders can parse it as a BMP file.
  static Uint8List? buildBmpFromDib(Uint8List dibBytes) {
    if (dibBytes.length < 40) return null;
    final view = ByteData.sublistView(dibBytes);
    final headerSize = view.getUint32(0, Endian.little);
    if (headerSize < 40 || dibBytes.length < headerSize) return null;

    final bitCount = view.getUint16(14, Endian.little);
    final compression = view.getUint32(16, Endian.little);
    final colorsUsed = view.getUint32(32, Endian.little);

    int colorTableBytes;
    if (colorsUsed > 0) {
      colorTableBytes = colorsUsed * 4;
    } else if (bitCount <= 8 && bitCount > 0) {
      colorTableBytes = (1 << bitCount) * 4;
    } else if (compression == 3 && headerSize == 40) {
      // BI_BITFIELDS appends 3 DWORD channel masks after BITMAPINFOHEADER.
      colorTableBytes = 12;
    } else {
      colorTableBytes = 0;
    }

    final fileHeaderSize = 14;
    final pixelOffset = fileHeaderSize + headerSize + colorTableBytes;
    final totalSize = fileHeaderSize + dibBytes.length;

    final out = Uint8List(totalSize);
    final outView = ByteData.sublistView(out);
    out[0] = 0x42; // 'B'
    out[1] = 0x4D; // 'M'
    outView.setUint32(2, totalSize, Endian.little);
    outView.setUint32(6, 0, Endian.little);
    outView.setUint32(10, pixelOffset, Endian.little);
    out.setRange(fileHeaderSize, totalSize, dibBytes);
    return out;
  }

  static Future<Uint8List?> _encodeBmpToPng(Uint8List bmpBytes) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(bmpBytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}
