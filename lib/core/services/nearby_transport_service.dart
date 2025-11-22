import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:whisp/core/services/nearby_connections_service.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';
import 'package:whisp/features/profile/models/profile_model.dart';
import 'package:whisp/core/services/session_service.dart';

/// Transport service implementation using Google Nearby Connections API
class NearbyTransportService implements TransportService {
  final NearbyConnectionsService _nearby;
  final SessionService _sessionService;

  final _pingController = StreamController<Ping>.broadcast();
  final _messageController = StreamController<ChatMessage>.broadcast();

  // Map endpoint IDs to user IDs for message routing
  final Map<String, String> _endpointToUserId = {};
  final Map<String, String> _userIdToEndpoint = {};

  // Track processed pings/messages to prevent duplicates
  final Set<String> _processedPingIds = {};
  final Set<String> _processedMessageIds = {};

  StreamSubscription? _payloadSubscription;
  StreamSubscription? _connectionSubscription;
  StreamSubscription? _discoverySubscription;

  NearbyTransportService(this._nearby, this._sessionService) {
    _initialize();
  }

  void _initialize() {
    _payloadSubscription = _nearby.incomingPayloads.listen(_handlePayload);
    _connectionSubscription = _nearby.connectionEvents.listen(
      _handleConnection,
    );
    _discoverySubscription = _nearby.discoveredEndpoints.listen(
      _handleDiscovery,
    );
  }

  @override
  Stream<Ping> get incomingPings => _pingController.stream;

  @override
  Stream<ChatMessage> get incomingMessages => _messageController.stream;

  Future<void> startProximityMode() async {
    final profile = _sessionService.profile;
    final userId = _sessionService.userId;

    await _nearby.startAdvertising(
      userName: profile.name,
      userInfo: {
        'userId': userId,
        'name': profile.name,
        'tagline': profile.tagline,
        'hint': profile.hint,
      },
    );

    await _nearby.startDiscovery();
  }

  Future<void> stopProximityMode() async {
    await _nearby.stopAll();
  }

  @override
  Future<void> sendPing(String receiverId, String? hint) async {
    debugPrint('Sending ping to $receiverId');

    final endpointId = _userIdToEndpoint[receiverId];
    if (endpointId == null) {
      debugPrint('Cannot send ping: user $receiverId not connected');
      return;
    }

    final payload = {
      'type': 'ping',
      'senderId': _sessionService.userId,
      'receiverId': receiverId,
      'hint': hint ?? 'Someone nearby',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    await _nearby.sendMessage(endpointId: endpointId, message: payload);
  }

  @override
  Future<void> sendMessage(String receiverId, String message) async {
    debugPrint('Sending message to $receiverId: $message');

    final endpointId = _userIdToEndpoint[receiverId];
    if (endpointId == null) {
      debugPrint('Cannot send message: user $receiverId not connected');
      return;
    }

    final payload = {
      'type': 'message',
      'senderId': _sessionService.userId,
      'receiverId': receiverId,
      'text': message,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    await _nearby.sendMessage(endpointId: endpointId, message: payload);
  }

  @override
  Future<void> acceptPing(String pingId) async {
    debugPrint('Accepting ping: $pingId');
  }

  @override
  Future<void> ignorePing(String pingId) async {
    debugPrint('Ignoring ping: $pingId');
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

  void _handleDiscovery(DiscoveredEndpoint endpoint) {
    debugPrint(
      'Discovered endpoint: ${endpoint.endpointName} (${endpoint.endpointId})',
    );

    _nearby.requestConnection(
      endpointId: endpoint.endpointId,
      userName: _sessionService.profile.name,
    );
  }

  void _handleConnection(ConnectionEvent event) {
    debugPrint('Connection event: ${event.status} for ${event.endpointName}');

    if (event.status == ConnectionStatus.connected) {
      _exchangeUserInfo(event.endpointId);
    } else if (event.status == ConnectionStatus.disconnected) {
      final userId = _endpointToUserId[event.endpointId];
      if (userId != null) {
        _userIdToEndpoint.remove(userId);
        _endpointToUserId.remove(event.endpointId);
      }
    }
  }

  void _handlePayload(PayloadData payload) {
    final data = payload.data;
    final type = data['type'] as String?;

    if (type == null) {
      debugPrint('Received payload without type');
      return;
    }

    switch (type) {
      case 'user_info':
        _handleUserInfo(payload.endpointId, data);
        break;
      case 'ping':
        _handlePing(data);
        break;
      case 'message':
        _handleMessage(data);
        break;
      case 'ping_accept':
        _handlePingAcceptance(data);
        break;
      default:
        debugPrint('Unknown payload type: $type');
    }
  }

  void _exchangeUserInfo(String endpointId) async {
    final userInfo = {
      'type': 'user_info',
      'userId': _sessionService.userId,
      'name': _sessionService.profile.name,
      'tagline': _sessionService.profile.tagline,
      'hint': _sessionService.profile.hint,
    };

    await _nearby.sendMessage(endpointId: endpointId, message: userInfo);
  }

  void _handleUserInfo(String endpointId, Map<String, dynamic> data) {
    final userId = data['userId'] as String?;
    if (userId != null) {
      _endpointToUserId[endpointId] = userId;
      _userIdToEndpoint[userId] = endpointId;
      debugPrint('Mapped endpoint $endpointId to user $userId');
    }
  }

  void _handlePing(Map<String, dynamic> data) {
    final senderId = data['senderId'] as String?;
    final receiverId = data['receiverId'] as String?;
    final hint = data['hint'] as String?;
    final timestamp = data['timestamp'] as int?;

    if (senderId == null ||
        receiverId != _sessionService.userId ||
        timestamp == null) {
      return;
    }

    final pingId = '$senderId:${timestamp ~/ 10000}';
    if (_processedPingIds.contains(pingId)) {
      debugPrint('Duplicate ping detected, skipping');
      return;
    }
    _processedPingIds.add(pingId);

    if (_processedPingIds.length > 50) {
      final toRemove = _processedPingIds.length - 50;
      _processedPingIds.removeAll(_processedPingIds.take(toRemove));
    }

    debugPrint('Received ping from $senderId');

    _pingController.add(
      Ping(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: senderId,
        receiverId: receiverId!,
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
        hint: hint ?? 'Someone nearby',
      ),
    );
  }

  void _handleMessage(Map<String, dynamic> data) {
    final senderId = data['senderId'] as String?;
    final receiverId = data['receiverId'] as String?;
    final text = data['text'] as String?;
    final timestamp = data['timestamp'] as int?;

    if (senderId == null ||
        receiverId != _sessionService.userId ||
        text == null ||
        timestamp == null) {
      return;
    }

    final messageId = '$senderId:${text.hashCode}:${timestamp ~/ 5000}';
    if (_processedMessageIds.contains(messageId)) {
      debugPrint('Duplicate message detected, skipping');
      return;
    }
    _processedMessageIds.add(messageId);

    if (_processedMessageIds.length > 100) {
      final toRemove = _processedMessageIds.length - 100;
      _processedMessageIds.removeAll(_processedMessageIds.take(toRemove));
    }

    debugPrint('Received message from $senderId: $text');

    _messageController.add(
      ChatMessage(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        senderId: senderId,
        text: text,
        timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
      ),
    );
  }

  void _handlePingAcceptance(Map<String, dynamic> data) {
    final senderId = data['senderId'] as String?;
    if (senderId == null) return;

    debugPrint('Ping accepted by $senderId');

    _pingController.add(
      Ping(
        id: 'accept_${DateTime.now().millisecondsSinceEpoch}',
        senderId: senderId,
        receiverId: _sessionService.userId,
        timestamp: DateTime.now(),
        hint: 'ACCEPTED',
      ),
    );
  }

  void dispose() {
    _payloadSubscription?.cancel();
    _connectionSubscription?.cancel();
    _discoverySubscription?.cancel();
    _pingController.close();
    _messageController.close();
    _nearby.dispose();
  }
}
