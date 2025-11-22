import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:whisp/core/services/ble_service.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';
import 'package:whisp/features/profile/models/profile_model.dart';
import 'package:whisp/core/services/session_service.dart';

class BleTransportService implements TransportService {
  final BleService _bleService;
  final SessionService _sessionService;

  final _pingController = StreamController<Ping>.broadcast();
  final _messageController = StreamController<ChatMessage>.broadcast();

  // Track processed pings to prevent duplicates
  final Set<String> _processedPingIds = {};
  Timer? _cleanupTimer;

  BleTransportService(this._bleService, this._sessionService) {
    // Listen for ping state changes from advertising
    _bleService.pingStateChanges.listen((pingStateData) {
      _handlePingStateChange(pingStateData);
    });

    // Cleanup old ping IDs every 30 seconds to prevent memory leak
    _cleanupTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _cleanupOldIds();
    });
  }

  void _cleanupOldIds() {
    // Keep only last 50 ping IDs
    if (_processedPingIds.length > 50) {
      final toRemove = _processedPingIds.length - 50;
      _processedPingIds.removeAll(_processedPingIds.take(toRemove));
    }
  }

  @override
  Stream<Ping> get incomingPings => _pingController.stream;

  @override
  Stream<ChatMessage> get incomingMessages => _messageController.stream;

  void _handlePingStateChange(Map<String, dynamic> pingStateData) {
    try {
      final userId = pingStateData['userId'] as String?;
      final state = pingStateData['state'] as String?;
      final hint = pingStateData['hint'] as String?;
      final timestamp = pingStateData['timestamp'] as int?;

      if (userId == null || state == null || timestamp == null) return;

      // Parse ping state: "PING:targetUserId" or "ACCEPT:targetUserId"
      final stateParts = state.split(':');
      if (stateParts.length < 2) return;

      final action = stateParts[0]; // "PING" or "ACCEPT"
      final targetUserId = stateParts[1];

      // Check if this ping is for me
      if (targetUserId == _sessionService.userId) {
        // Create unique ID for ping deduplication
        final pingId =
            '$userId:$action:$targetUserId:${timestamp ~/ 10000}'; // 10 second window

        if (_processedPingIds.contains(pingId)) {
          debugPrint('Duplicate ping detected, skipping: $pingId');
          return;
        }

        _processedPingIds.add(pingId);

        if (action == 'PING') {
          // Incoming ping request
          debugPrint('Received ping from $userId');
          _pingController.add(
            Ping(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              senderId: userId,
              receiverId: _sessionService.userId,
              timestamp: DateTime.now(),
              hint: hint,
            ),
          );
        } else if (action == 'ACCEPT') {
          // Ping acceptance - emit as incoming ping for navigation
          debugPrint('Ping accepted by $userId');

          // Emit a special "acceptance" ping so PingBloc can handle navigation
          _pingController.add(
            Ping(
              id: 'accept_${DateTime.now().millisecondsSinceEpoch}',
              senderId: userId,
              receiverId: _sessionService.userId,
              timestamp: DateTime.now(),
              hint: 'ACCEPTED', // Special marker for acceptance
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error handling ping state change: $e');
    }
  }

  @override
  Future<void> sendPing(String receiverId, String? hint) async {
    debugPrint('BleTransportService: Sending ping to $receiverId');

    final myId = _sessionService.userId;
    final myHint = hint ?? 'Someone nearby';

    try {
      // Set ping state in BLE service
      _bleService.setPingState('PING:$receiverId');

      // Re-advertise with ping state
      final profile = _sessionService.profile;
      final payload =
          "$myId|${profile.name}|${profile.tagline}|$myHint|PING:$receiverId";
      await _bleService.stopAdvertising();
      await _bleService.startAdvertising(payload);

      // Wait for ping to be detected, then restart profile advertising
      await Future.delayed(const Duration(seconds: 3));
      await _restartProfileAdvertising();

      debugPrint(
        'BleTransportService: Ping sent to $receiverId via advertising',
      );
    } catch (e) {
      debugPrint('BleTransportService: Error sending ping: $e');
      rethrow;
    }
  }

  @override
  Future<void> sendMessage(String receiverId, String message) async {
    debugPrint(
      'BleTransportService: Message queued locally (no BLE transmission)',
    );

    // Messages are handled entirely locally
    // They will sync when the receiver opens the chat
    // This avoids BLE advertising conflicts and enables bi-directional messaging
  }

  /// Restart profile advertising (without any signal)
  Future<void> _restartProfileAdvertising() async {
    final profile = _sessionService.profile;
    final myId = _sessionService.userId;

    final payload = "$myId|${profile.name}|${profile.tagline}|${profile.hint}";

    await _bleService.stopAdvertising();
    await _bleService.startAdvertising(payload);

    debugPrint('Profile advertising restarted');
  }

  @override
  Future<void> acceptPing(String pingId) async {
    debugPrint('BleTransportService: Accepting ping $pingId');
    // Acceptance is handled in PingBloc via advertising
  }

  @override
  Future<void> ignorePing(String pingId) async {
    debugPrint('BleTransportService: Ignoring ping $pingId');
  }

  @override
  Future<UserProfile> getPeerProfile(String peerId) async {
    return const UserProfile(
      name: 'Whisp User',
      tagline: 'Nearby',
      avatarAsset: 'assets/avatars/default.png',
      hint: 'Around here',
    );
  }

  void dispose() {
    _cleanupTimer?.cancel();
    _pingController.close();
    _messageController.close();
  }
}
