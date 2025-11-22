import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';
import 'package:whisp/features/profile/models/profile_model.dart';

class Ping {
  final String id;
  final String senderId;
  final String receiverId;
  final String? hint;
  final DateTime timestamp;

  Ping({
    required this.id,
    required this.senderId,
    required this.receiverId,
    this.hint,
    required this.timestamp,
  });
}

abstract class TransportService {
  Stream<Ping> get incomingPings;
  Stream<ChatMessage> get incomingMessages;
  Future<void> sendPing(String receiverId, String? hint);
  Future<void> acceptPing(String pingId);
  Future<void> ignorePing(String pingId);
  Future<void> sendMessage(String receiverId, String text);
  Future<UserProfile> getPeerProfile(String peerId);
}

class MockTransportService implements TransportService {
  final _pingController = StreamController<Ping>.broadcast();
  final _messageController = StreamController<ChatMessage>.broadcast();

  @override
  Stream<Ping> get incomingPings => _pingController.stream;

  @override
  Stream<ChatMessage> get incomingMessages => _messageController.stream;

  @override
  Future<void> sendPing(String receiverId, String? hint) async {
    // Simulate network delay
    await Future.delayed(const Duration(seconds: 1));
    debugPrint('Ping sent to $receiverId with hint: $hint');
  }

  @override
  Future<void> acceptPing(String pingId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    debugPrint('Ping $pingId accepted');
  }

  @override
  Future<void> ignorePing(String pingId) async {
    await Future.delayed(const Duration(milliseconds: 500));
    debugPrint('Ping $pingId ignored');
  }

  @override
  Future<void> sendMessage(String receiverId, String text) async {
    await Future.delayed(const Duration(milliseconds: 200));
    debugPrint('Message sent to $receiverId: $text');

    // Echo back for testing (simulate reply)
    if (receiverId != 'me') {
      Future.delayed(const Duration(seconds: 2), () {
        _messageController.add(
          ChatMessage(
            id: DateTime.now().toString(),
            senderId: receiverId,
            text: 'Echo: $text',
            timestamp: DateTime.now(),
          ),
        );
      });
    }
  }

  @override
  Future<UserProfile> getPeerProfile(String peerId) async {
    await Future.delayed(const Duration(seconds: 1));
    return const UserProfile(
      name: 'Mystery User',
      tagline: 'I was the one in the red hoodie!',
      avatarAsset: 'assets/avatars/default.png',
      hint: 'Looking around',
    );
  }

  // Simulation method to trigger an incoming ping
  void simulateIncomingPing(String senderId, String hint) {
    final ping = Ping(
      id: const Uuid().v4(),
      senderId: senderId,
      receiverId: 'me',
      hint: hint,
      timestamp: DateTime.now(),
    );
    _pingController.add(ping);
  }
}
