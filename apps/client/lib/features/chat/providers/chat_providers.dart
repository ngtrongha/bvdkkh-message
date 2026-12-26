import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../../data/local/db/app_database.dart';
import '../../../data/local/preferences/app_preferences.dart';
import '../../../data/remote/rust_core_service.dart';
import '../../../data/repositories/chat_repository.dart';
import '../../../domain/models/conversation.dart';
import '../../../domain/models/message.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = openHospitalDatabase();
  ref.onDispose(db.close);
  return db;
});

final appPreferencesProvider = Provider<AppPreferences>((ref) {
  throw UnimplementedError(
    'appPreferencesProvider must be overridden in ProviderScope.',
  );
});

final rustCoreServiceProvider = Provider<RustCoreService>((ref) {
  return const DartFallbackRustCoreService();
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    database: ref.watch(appDatabaseProvider),
    preferences: ref.watch(appPreferencesProvider),
    rustCore: ref.watch(rustCoreServiceProvider),
  );
});

final conversationsProvider = StreamProvider<List<Conversation>>((ref) {
  return ref.watch(chatRepositoryProvider).watchConversations();
});

class SelectedConversationId extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? conversationId) {
    state = conversationId;
  }
}

final selectedConversationIdProvider =
    NotifierProvider<SelectedConversationId, String?>(
      SelectedConversationId.new,
    );

final messagesProvider = StreamProvider.family<List<ChatMessage>, String>((
  ref,
  conversationId,
) {
  return ref.watch(chatRepositoryProvider).watchMessages(conversationId);
});

class SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) {
    state = query;
  }
}

final searchQueryProvider = NotifierProvider<SearchQueryNotifier, String>(
  SearchQueryNotifier.new,
);

final searchResultsProvider = FutureProvider<List<ChatMessage>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  if (query.trim().isEmpty) return const [];
  return ref.watch(chatRepositoryProvider).searchMessages(query);
});

class MutedConversationsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => ref.watch(appPreferencesProvider).mutedConversationIds;

  Future<bool> toggle(String conversationId) async {
    final prefs = ref.read(appPreferencesProvider);
    final nextMuted = !state.contains(conversationId);
    await prefs.setConversationMuted(conversationId, nextMuted);
    if (!ref.mounted) return nextMuted;
    state = nextMuted
        ? {...state, conversationId}
        : state.where((id) => id != conversationId).toSet();
    return nextMuted;
  }
}

final mutedConversationsProvider =
    NotifierProvider<MutedConversationsNotifier, Set<String>>(
      MutedConversationsNotifier.new,
    );

class UrgentMessageAcksNotifier extends Notifier<Map<String, Set<String>>> {
  @override
  Map<String, Set<String>> build() => const <String, Set<String>>{};

  void recordAck(String messageId, String userId) {
    final existing = state[messageId] ?? const <String>{};
    if (existing.contains(userId)) return;
    state = {...state, messageId: {...existing, userId}};
  }
}

final urgentMessageAcksProvider =
    NotifierProvider<UrgentMessageAcksNotifier, Map<String, Set<String>>>(
      UrgentMessageAcksNotifier.new,
    );
