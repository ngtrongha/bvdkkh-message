import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../domain/models/department.dart';
import '../../../domain/models/staff_user.dart';
import '../../chat/providers/chat_providers.dart';

final departmentsProvider = StreamProvider<List<Department>>((ref) {
  return ref.watch(chatRepositoryProvider).watchDepartments();
});

final staffDirectoryProvider = StreamProvider<List<StaffUser>>((ref) {
  return ref.watch(chatRepositoryProvider).watchUsers();
});

class SelectedDepartmentFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? departmentId) => state = departmentId;
}

final selectedDepartmentFilterProvider =
    NotifierProvider<SelectedDepartmentFilter, String?>(
      SelectedDepartmentFilter.new,
    );
