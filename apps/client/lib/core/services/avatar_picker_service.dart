import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

final class PickedAvatarFile {
  const PickedAvatarFile({required this.filename, required this.bytes});

  final String filename;
  final Uint8List bytes;
}

abstract interface class AvatarPickerService {
  Future<PickedAvatarFile?> pickImage();
}

final class FileSelectorAvatarPickerService implements AvatarPickerService {
  const FileSelectorAvatarPickerService();

  static const XTypeGroup _imageTypeGroup = XTypeGroup(
    label: 'Ảnh đại diện (PNG, JPG, WebP)',
    extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
  );

  @override
  Future<PickedAvatarFile?> pickImage() async {
    final file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[_imageTypeGroup],
      confirmButtonText: 'Chọn ảnh',
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedAvatarFile(filename: file.name, bytes: bytes);
  }
}

final avatarPickerServiceProvider = Provider<AvatarPickerService>((ref) {
  return const FileSelectorAvatarPickerService();
});
