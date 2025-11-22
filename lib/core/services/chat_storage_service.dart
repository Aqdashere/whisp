import 'package:hive_flutter/hive_flutter.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';

class ChatStorageService {
  static const String _boxName = 'chat_messages';
  Box<Map>? _box;

  Future<void> init() async {
    _box = await Hive.openBox<Map>(_boxName);
  }

  // Save a message for a specific peer
  Future<void> saveMessage(String peerId, ChatMessage message) async {
    final key = _getChatKey(peerId);
    final messages = await loadMessages(peerId);
    messages.add(message);

    await _box?.put(key, {
      'messages': messages.map((m) => _messageToMap(m)).toList(),
    });
  }

  // Load all messages for a specific peer
  Future<List<ChatMessage>> loadMessages(String peerId) async {
    final key = _getChatKey(peerId);
    final data = _box?.get(key);

    if (data == null || data['messages'] == null) {
      return [];
    }

    final messagesList = data['messages'] as List;
    return messagesList.map((m) => _mapToMessage(m as Map)).toList();
  }

  // Delete all messages for a specific peer
  Future<void> deleteChat(String peerId) async {
    final key = _getChatKey(peerId);
    await _box?.delete(key);
  }

  // Get all chats with their messages
  Future<Map<String, List<ChatMessage>>> getAllChats() async {
    final allChats = <String, List<ChatMessage>>{};

    if (_box == null) return allChats;

    for (var key in _box!.keys) {
      if (key.toString().startsWith('chat_')) {
        final peerId = key.toString().substring(5); // Remove 'chat_' prefix
        final messages = await loadMessages(peerId);
        if (messages.isNotEmpty) {
          allChats[peerId] = messages;
        }
      }
    }

    return allChats;
  }

  // Clear all chats
  Future<void> clearAll() async {
    await _box?.clear();
  }

  String _getChatKey(String peerId) => 'chat_$peerId';

  Map<String, dynamic> _messageToMap(ChatMessage message) {
    return {
      'id': message.id,
      'senderId': message.senderId,
      'text': message.text,
      'timestamp': message.timestamp.toIso8601String(),
    };
  }

  ChatMessage _mapToMessage(Map data) {
    return ChatMessage(
      id: data['id'] as String,
      senderId: data['senderId'] as String,
      text: data['text'] as String,
      timestamp: DateTime.parse(data['timestamp'] as String),
    );
  }

  Future<void> dispose() async {
    await _box?.close();
  }
}
