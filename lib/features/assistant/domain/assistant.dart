enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
    this.isError = false,
  });

  final String id;
  final ChatRole role;
  final String content;
  final DateTime createdAt;
  final bool isError;
}

class AssistantFailure implements Exception {
  const AssistantFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AssistantRepository {
  Stream<List<ChatMessage>> watchMessages();

  /// Stores the user message, calls the backend with recent history and the
  /// user's day snapshot, and stores the reply (or an error message).
  Future<void> send(String text, Map<String, Object?> context);

  Future<void> clear();
}
