import '../core/constants/app_constants.dart';

enum ChatRole { user, assistant }

class ChatMessage {
  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'role': role.name,
    'text': text,
    'created_at': createdAt.toIso8601String(),
  };

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: (map['id'] ?? '') as String,
      role: ChatRole.values.firstWhere(
        (r) => r.name == map['role'],
        orElse: () => ChatRole.user,
      ),
      text: (map['text'] ?? '') as String,
      createdAt: DateTime.tryParse('${map['created_at']}') ?? DateTime.now(),
    );
  }
}

class ChatSession {
  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? drinkContextName;
  final List<ChatMessage> messages;

  const ChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.drinkContextName,
    this.messages = const [],
  });

  /// Sesi disimpan maksimal 30 hari sesuai aturan retensi aplikasi.
  bool get isExpired =>
      DateTime.now().difference(updatedAt) >
      const Duration(days: AppConstants.chatRetentionDays);

  ChatSession copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? drinkContextName,
    List<ChatMessage>? messages,
  }) {
    return ChatSession(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      drinkContextName: drinkContextName ?? this.drinkContextName,
      messages: messages ?? this.messages,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'created_at': createdAt.toIso8601String(),
    'updated_at': updatedAt.toIso8601String(),
    'drink_context_name': drinkContextName,
    'messages': messages.map((m) => m.toMap()).toList(),
  };

  factory ChatSession.fromMap(Map<String, dynamic> map) {
    final rawMessages = map['messages'] as List<dynamic>? ?? [];
    final parsedMessages = <ChatMessage>[
      for (final item in rawMessages)
        if (item is Map<String, dynamic>) ChatMessage.fromMap(item),
    ];

    return ChatSession(
      id: (map['id'] ?? '') as String,
      title: (map['title'] ?? 'Chat') as String,
      createdAt: DateTime.tryParse('${map['created_at']}') ?? DateTime.now(),
      updatedAt: DateTime.tryParse('${map['updated_at']}') ?? DateTime.now(),
      drinkContextName: map['drink_context_name'] as String?,
      messages: parsedMessages,
    );
  }
}
