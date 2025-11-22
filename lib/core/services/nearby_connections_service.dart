import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';

/// Service for managing Google Nearby Connections API
/// Handles discovery, advertising, connections, and message transfer
class NearbyConnectionsService {
  static const String _serviceId = 'com.whisp.app';
  static const Strategy _strategy = Strategy.P2P_CLUSTER;

  // Connection state
  final Set<String> _connectedEndpoints = {};
  final Map<String, Map<String, dynamic>> _discoveredEndpoints = {};

  // Streams for events
  final _discoveryController = StreamController<DiscoveredEndpoint>.broadcast();
  final _connectionController = StreamController<ConnectionEvent>.broadcast();
  final _payloadController = StreamController<PayloadData>.broadcast();

  Stream<DiscoveredEndpoint> get discoveredEndpoints =>
      _discoveryController.stream;
  Stream<ConnectionEvent> get connectionEvents => _connectionController.stream;
  Stream<PayloadData> get incomingPayloads => _payloadController.stream;

  /// Start advertising this device for discovery
  Future<bool> startAdvertising({
    required String userName,
    required Map<String, dynamic> userInfo,
  }) async {
    try {
      debugPrint('Starting Nearby advertising as: $userName');

      final success = await Nearby().startAdvertising(
        userName,
        _strategy,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
        serviceId: _serviceId,
      );

      if (success) {
        debugPrint('Advertising started successfully');
      } else {
        debugPrint('Failed to start advertising');
      }

      return success;
    } catch (e) {
      debugPrint('Error starting advertising: $e');
      return false;
    }
  }

  /// Start discovering nearby devices
  Future<bool> startDiscovery() async {
    try {
      debugPrint('Starting Nearby discovery');

      final success = await Nearby().startDiscovery(
        _serviceId,
        _strategy,
        onEndpointFound: _onEndpointFound,
        onEndpointLost: _onEndpointLost,
        serviceId: _serviceId,
      );

      if (success) {
        debugPrint('Discovery started successfully');
      } else {
        debugPrint('Failed to start discovery');
      }

      return success;
    } catch (e) {
      debugPrint('Error starting discovery: $e');
      return false;
    }
  }

  /// Request connection to a discovered endpoint
  Future<bool> requestConnection({
    required String endpointId,
    required String userName,
  }) async {
    try {
      debugPrint('Requesting connection to: $endpointId');

      final success = await Nearby().requestConnection(
        userName,
        endpointId,
        onConnectionInitiated: _onConnectionInitiated,
        onConnectionResult: _onConnectionResult,
        onDisconnected: _onDisconnected,
      );

      return success;
    } catch (e) {
      debugPrint('Error requesting connection: $e');
      return false;
    }
  }

  /// Accept an incoming connection
  Future<bool> acceptConnection(String endpointId) async {
    try {
      debugPrint('Accepting connection from: $endpointId');

      final success = await Nearby().acceptConnection(
        endpointId,
        onPayLoadRecieved: _onPayloadReceived,
        onPayloadTransferUpdate: _onPayloadTransferUpdate,
      );

      return success;
    } catch (e) {
      debugPrint('Error accepting connection: $e');
      return false;
    }
  }

  /// Reject an incoming connection
  Future<bool> rejectConnection(String endpointId) async {
    try {
      debugPrint('Rejecting connection from: $endpointId');
      return await Nearby().rejectConnection(endpointId);
    } catch (e) {
      debugPrint('Error rejecting connection: $e');
      return false;
    }
  }

  /// Send a message to a connected endpoint
  Future<bool> sendMessage({
    required String endpointId,
    required Map<String, dynamic> message,
  }) async {
    try {
      if (!_connectedEndpoints.contains(endpointId)) {
        debugPrint('Cannot send message: not connected to $endpointId');
        return false;
      }

      final jsonString = jsonEncode(message);
      final bytes = utf8.encode(jsonString);

      debugPrint('Sending message to $endpointId: ${message['type']}');

      await Nearby().sendBytesPayload(endpointId, bytes);
      return true;
    } catch (e) {
      debugPrint('Error sending message: $e');
      return false;
    }
  }

  /// Disconnect from an endpoint
  Future<void> disconnect(String endpointId) async {
    try {
      debugPrint('Disconnecting from: $endpointId');
      await Nearby().disconnectFromEndpoint(endpointId);
      _connectedEndpoints.remove(endpointId);
    } catch (e) {
      debugPrint('Error disconnecting: $e');
    }
  }

  /// Stop advertising
  Future<void> stopAdvertising() async {
    try {
      debugPrint('Stopping advertising');
      await Nearby().stopAdvertising();
    } catch (e) {
      debugPrint('Error stopping advertising: $e');
    }
  }

  /// Stop discovery
  Future<void> stopDiscovery() async {
    try {
      debugPrint('Stopping discovery');
      await Nearby().stopDiscovery();
    } catch (e) {
      debugPrint('Error stopping discovery: $e');
    }
  }

  /// Stop all Nearby operations
  Future<void> stopAll() async {
    await stopAdvertising();
    await stopDiscovery();
    _connectedEndpoints.clear();
    _discoveredEndpoints.clear();
  }

  // Callback handlers

  void _onEndpointFound(
    String endpointId,
    String endpointName,
    String serviceId,
  ) {
    debugPrint('Endpoint found: $endpointName ($endpointId)');

    _discoveredEndpoints[endpointId] = {
      'name': endpointName,
      'id': endpointId,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    _discoveryController.add(
      DiscoveredEndpoint(
        endpointId: endpointId,
        endpointName: endpointName,
        serviceId: serviceId,
      ),
    );
  }

  void _onEndpointLost(String? endpointId) {
    if (endpointId != null) {
      debugPrint('Endpoint lost: $endpointId');
      _discoveredEndpoints.remove(endpointId);
    }
  }

  void _onConnectionInitiated(String endpointId, ConnectionInfo info) {
    debugPrint('Connection initiated with: ${info.endpointName} ($endpointId)');

    _connectionController.add(
      ConnectionEvent(
        endpointId: endpointId,
        endpointName: info.endpointName,
        status: ConnectionStatus.initiated,
        isIncomingConnection: info.isIncomingConnection,
      ),
    );

    // Auto-accept connections for proximity chat
    acceptConnection(endpointId);
  }

  void _onConnectionResult(String endpointId, Status status) {
    debugPrint('Connection result for $endpointId: ${status.name}');

    if (status == Status.CONNECTED) {
      _connectedEndpoints.add(endpointId);
      _connectionController.add(
        ConnectionEvent(
          endpointId: endpointId,
          endpointName: _discoveredEndpoints[endpointId]?['name'] ?? 'Unknown',
          status: ConnectionStatus.connected,
        ),
      );
    } else {
      _connectionController.add(
        ConnectionEvent(
          endpointId: endpointId,
          endpointName: _discoveredEndpoints[endpointId]?['name'] ?? 'Unknown',
          status: ConnectionStatus.failed,
        ),
      );
    }
  }

  void _onDisconnected(String endpointId) {
    debugPrint('Disconnected from: $endpointId');
    _connectedEndpoints.remove(endpointId);

    _connectionController.add(
      ConnectionEvent(
        endpointId: endpointId,
        endpointName: _discoveredEndpoints[endpointId]?['name'] ?? 'Unknown',
        status: ConnectionStatus.disconnected,
      ),
    );
  }

  void _onPayloadReceived(String endpointId, Payload payload) {
    try {
      if (payload.type == PayloadType.BYTES && payload.bytes != null) {
        final jsonString = utf8.decode(payload.bytes!);
        final data = jsonDecode(jsonString) as Map<String, dynamic>;

        debugPrint('Payload received from $endpointId: ${data['type']}');

        _payloadController.add(PayloadData(endpointId: endpointId, data: data));
      }
    } catch (e) {
      debugPrint('Error processing payload: $e');
    }
  }

  void _onPayloadTransferUpdate(
    String endpointId,
    PayloadTransferUpdate update,
  ) {
    // Handle payload transfer progress if needed
    if (update.status == PayloadStatus.SUCCESS) {
      debugPrint('Payload transfer successful to $endpointId');
    } else if (update.status == PayloadStatus.FAILURE) {
      debugPrint('Payload transfer failed to $endpointId');
    }
  }

  void dispose() {
    stopAll();
    _discoveryController.close();
    _connectionController.close();
    _payloadController.close();
  }
}

// Data models

class DiscoveredEndpoint {
  final String endpointId;
  final String endpointName;
  final String serviceId;

  DiscoveredEndpoint({
    required this.endpointId,
    required this.endpointName,
    required this.serviceId,
  });
}

class ConnectionEvent {
  final String endpointId;
  final String endpointName;
  final ConnectionStatus status;
  final bool isIncomingConnection;

  ConnectionEvent({
    required this.endpointId,
    required this.endpointName,
    required this.status,
    this.isIncomingConnection = false,
  });
}

enum ConnectionStatus { initiated, connected, disconnected, failed }

class PayloadData {
  final String endpointId;
  final Map<String, dynamic> data;

  PayloadData({required this.endpointId, required this.data});
}
