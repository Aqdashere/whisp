import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';

/// Service to manage message queue for BLE delivery
/// Messages are queued locally and synced when both users are in chat
class MessageQueueService {
  static final MessageQueueService _instance = MessageQueueService._internal();
  factory MessageQueueService() => _instance;
  MessageQueueService._internal();

  static const String _queueBoxName = 'message_queue';
  Box<String>? _queueBox;

  // Stream controller for pending message notifications
  final _pendingMessagesController =
      StreamController<Map<String, int>>.broadcast();
  Stream<Map<String, int>> get pendingMessagesStream =>
      _pendingMessagesController.stream;

  Future<void> init() async {
    _queueBox = await Hive.openBox<String>(_queueBoxName);
    debugPrint('MessageQueueService initialized');
  }

  /// Add message to queue for a specific peer
  Future<void> queueMessage(ChatMessage message, String peerId) async {
    if (_queueBox == null) await init();

    final key = 'pending_$peerId';
    final existing = _queueBox!.get(key, defaultValue: '[]');
    final List<dynamic> messages = jsonDecode(existing!);

    messages.add({
      'id': message.id,
      'text': message.text,
      'senderId': message.senderId,
      'timestamp': message.timestamp.toIso8601String(),
    });

    await _queueBox!.put(key, jsonEncode(messages));
    debugPrint('Queued message for $peerId. Total pending: ${messages.length}');

    _notifyPendingMessages();
  }

  /// Get all pending messages for a peer
  List<ChatMessage> getPendingMessages(String peerId) {
    if (_queueBox == null) return [];

    final key = 'pending_$peerId';
    final existing = _queueBox!.get(key, defaultValue: '[]');
    final List<dynamic> messages = jsonDecode(existing!);

    return messages
        .map(
          (m) => ChatMessage(
            id: m['id'],
            text: m['text'],
            senderId: m['senderId'],
            timestamp: DateTime.parse(m['timestamp']),
          ),
        )
        .toList();
  }

  /// Clear pending messages for a peer (after successful sync)
  Future<void> clearPendingMessages(String peerId) async {
    if (_queueBox == null) return;

    final key = 'pending_$peerId';
    await _queueBox!.put(key, '[]');
    debugPrint('Cleared pending messages for $peerId');

    _notifyPendingMessages();
  }

  /// Get count of pending messages per peer
  Map<String, int> getPendingMessageCounts() {
    if (_queueBox == null) return {};

    final counts = <String, int>{};
    for (var key in _queueBox!.keys) {
      if (key.toString().startsWith('pending_')) {
        final peerId = key.toString().substring(8); // Remove 'pending_' prefix
        final messages = getPendingMessages(peerId);
        if (messages.isNotEmpty) {
          counts[peerId] = messages.length;
        }
      }
    }
    return counts;
  }

  /// Check if there are pending messages for a peer
  bool hasPendingMessages(String peerId) {
    return getPendingMessages(peerId).isNotEmpty;
  }

  /// Get total pending message count across all peers
  int getTotalPendingCount() {
    return getPendingMessageCounts().values.fold(
      0,
      (sum, count) => sum + count,
    );
  }

  /// Notify listeners about pending message changes
  void _notifyPendingMessages() {
    _pendingMessagesController.add(getPendingMessageCounts());
  }

  void dispose() {
    _pendingMessagesController.close();
  }
}
