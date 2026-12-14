import 'package:dio/dio.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/ids.dart';
import '../domain/assistant.dart';

/// Talks to the LifeOS assistant backend (see `functions/src/index.ts`).
/// The OpenAI key lives only on the server; the app authenticates with a
/// Firebase ID token.
class AssistantRepositoryImpl implements AssistantRepository {
  AssistantRepositoryImpl({
    required AppDatabase db,
    required Dio dio,
    required String endpoint,
    required Future<String?> Function() idToken,
  })  : _db = db,
        _dio = dio,
        _endpoint = endpoint,
        _idToken = idToken;

  final AppDatabase _db;
  final Dio _dio;
  final String _endpoint;
  final Future<String?> Function() _idToken;

  static const _historyLimit = 12;

  @override
  Stream<List<ChatMessage>> watchMessages() {
    return (_db.select(_db.chatMessages)..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
        .watch()
        .map((rows) => [
              for (final r in rows)
                ChatMessage(
                  id: r.id,
                  role: r.role == 'user' ? ChatRole.user : ChatRole.assistant,
                  content: r.content,
                  createdAt: r.createdAt,
                  isError: r.isError,
                ),
            ]);
  }

  Future<void> _insert(ChatRole role, String content, {bool isError = false}) {
    return _db.into(_db.chatMessages).insert(
          ChatMessagesCompanion(
            id: Value(Ids.newId()),
            role: Value(role.name),
            content: Value(content),
            createdAt: Value(DateTime.now()),
            isError: Value(isError),
          ),
        );
  }

  @override
  Future<void> send(String text, Map<String, Object?> context) async {
    await _insert(ChatRole.user, text);

    try {
      if (_endpoint.isEmpty) {
        throw const AssistantFailure(
          'The assistant backend is not configured. Add its URL in Profile → AI assistant.',
        );
      }
      final token = await _idToken();
      if (token == null) {
        throw const AssistantFailure('Sign in to use the AI assistant.');
      }

      final history = await (_db.select(_db.chatMessages)
            ..where((m) => m.isError.equals(false))
            ..orderBy([(m) => OrderingTerm.desc(m.createdAt)])
            ..limit(_historyLimit))
          .get();

      final response = await _dio.post<Map<String, dynamic>>(
        _endpoint,
        data: {
          'messages': [
            for (final m in history.reversed) {'role': m.role, 'content': m.content},
          ],
          'context': context,
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
      final reply = response.data?['reply'];
      if (reply is! String || reply.trim().isEmpty) {
        throw const AssistantFailure('The assistant returned an empty reply.');
      }
      await _insert(ChatRole.assistant, reply.trim());
    } on AssistantFailure catch (e) {
      await _insert(ChatRole.assistant, e.message, isError: true);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final serverMessage = e.response?.data is Map ? (e.response!.data as Map)['error'] : null;
      final message = switch (status) {
        401 || 403 => 'Your session expired. Sign in again to use the assistant.',
        429 => 'Daily assistant limit reached. Try again tomorrow.',
        _ when e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout =>
          'Could not reach the assistant. Check your connection.',
        _ => serverMessage is String ? serverMessage : 'The assistant is unavailable right now.',
      };
      await _insert(ChatRole.assistant, message, isError: true);
    }
  }

  @override
  Future<void> clear() => _db.delete(_db.chatMessages).go();
}
