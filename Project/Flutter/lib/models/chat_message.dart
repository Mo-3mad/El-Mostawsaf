/// Chat message model for AI Health Assistant
class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final String? imageUrl;
  final DateTime timestamp;
  final bool isError;
  final String? aiReasoning; // XAI: AI reasoning/explanation for the response

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    this.imageUrl,
    required this.timestamp,
    this.isError = false,
    this.aiReasoning,
  });

  /// Create ChatMessage from map
  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      id: map['id'] as String,
      text: map['text'] as String,
      isUser: map['isUser'] as bool,
      imageUrl: map['imageUrl'] as String?,
      timestamp: DateTime.parse(map['timestamp'] as String),
      isError: map['isError'] as bool? ?? false,
      aiReasoning: map['aiReasoning'] as String?,
    );
  }

  /// Convert ChatMessage to map for storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'isUser': isUser,
      'imageUrl': imageUrl,
      'timestamp': timestamp.toIso8601String(),
      'isError': isError,
      'aiReasoning': aiReasoning,
    };
  }

  /// Create a copy with updated fields
  ChatMessage copyWith({
    String? id,
    String? text,
    bool? isUser,
    String? imageUrl,
    DateTime? timestamp,
    bool? isError,
    String? aiReasoning,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      isUser: isUser ?? this.isUser,
      imageUrl: imageUrl ?? this.imageUrl,
      timestamp: timestamp ?? this.timestamp,
      isError: isError ?? this.isError,
      aiReasoning: aiReasoning ?? this.aiReasoning,
    );
  }

  @override
  String toString() {
    return 'ChatMessage(id: $id, text: $text, isUser: $isUser, timestamp: $timestamp)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChatMessage &&
        other.id == id &&
        other.text == text &&
        other.isUser == isUser &&
        other.imageUrl == imageUrl &&
        other.timestamp == timestamp &&
        other.aiReasoning == aiReasoning;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        text.hashCode ^
        isUser.hashCode ^
        imageUrl.hashCode ^
        timestamp.hashCode ^
        aiReasoning.hashCode;
  }
}
