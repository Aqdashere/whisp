import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:whisp/core/constants.dart';
import 'package:whisp/features/discovery/models/discovered_user.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart'
    as ble_peripheral;

class BleService {
  // Singleton pattern
  static final BleService _instance = BleService._internal();
  factory BleService() => _instance;
  BleService._internal();

  final ble_peripheral.FlutterBlePeripheral _blePeripheral =
      ble_peripheral.FlutterBlePeripheral();

  final _dataController = StreamController<List<int>>.broadcast();
  Stream<List<int>> get dataReceived => _dataController.stream;

  // Ping state management
  String?
  _currentPingState; // Format: "PING:targetUserId" or "ACCEPT:targetUserId"

  // Stream for ping state changes detected in advertising
  final _pingStateController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get pingStateChanges =>
      _pingStateController.stream;

  // Stream for message notifications (HAS_MSG signal)
  final _messageNotificationController = StreamController<String>.broadcast();
  Stream<String> get messageNotifications =>
      _messageNotificationController.stream;

  // Stream of scan results
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  // Stream of adapter state
  Stream<BluetoothAdapterState> get adapterState =>
      FlutterBluePlus.adapterState;

  Future<bool> requestPermissions() async {
    final permissions = [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.location,
    ];

    Map<Permission, PermissionStatus> statuses = await permissions.request();

    bool allGranted = true;
    StringBuffer debugInfo = StringBuffer();

    statuses.forEach((permission, status) {
      debugInfo.writeln('$permission: $status');
      if (!status.isGranted) {
        allGranted = false;
      }
    });

    // Simple print for debug (visible in `flutter run` console)
    debugPrint('Permission Debug:\n$debugInfo');

    return allGranted;
  }

  Future<void> startScan() async {
    await requestPermissions();

    // Check if Bluetooth is on
    if (FlutterBluePlus.adapterStateNow != BluetoothAdapterState.on) {
      try {
        await FlutterBluePlus.adapterState
            .where((s) => s == BluetoothAdapterState.on)
            .first
            .timeout(const Duration(seconds: 5));
      } catch (e) {
        throw Exception(
          'Bluetooth not on. State: ${FlutterBluePlus.adapterStateNow}',
        );
      }
    }

    // Start scanning with longer duration for better ping delivery
    await FlutterBluePlus.startScan(
      withServices: [Guid(WhispConstants.serviceUuid)],
      timeout: const Duration(
        seconds: 60,
      ), // Longer scan for better ping detection
      androidUsesFineLocation: true,
    );
  }

  Future<void> stopScan() async {
    await FlutterBluePlus.stopScan();
  }

  Future<void> startAdvertising(String payload) async {
    if (!await _blePeripheral.isSupported) {
      debugPrint("BLE Peripheral not supported");
      return;
    }

    debugPrint("Starting BLE advertising with payload: $payload");

    // Create payload bytes
    List<int> bytes = payload.codeUnits;

    final advertiseData = ble_peripheral.AdvertiseData(
      serviceUuid: WhispConstants.serviceUuid,
      includeDeviceName: false,
      manufacturerId: 0xFFFF,
      manufacturerData: Uint8List.fromList(bytes),
    );

    await _blePeripheral.start(advertiseData: advertiseData);
  }

  Future<void> stopAdvertising() async {
    await _blePeripheral.stop();
  }

  // Set ping state (will be included in next advertising update)
  void setPingState(String? state) {
    _currentPingState = state;
    debugPrint('Ping state updated: $_currentPingState');
  }

  // Get current ping state
  String? get currentPingState => _currentPingState;

  // Clear ping state
  void clearPingState() {
    _currentPingState = null;
    debugPrint('Ping state cleared');
  }

  // Helper to parse ScanResult into DiscoveredUser
  DiscoveredUser? parseAdvertisement(ScanResult result) {
    final data = result.advertisementData;
    if (data.manufacturerData.containsKey(0xFFFF)) {
      final bytes = data.manufacturerData[0xFFFF];
      if (bytes != null) {
        try {
          final payload = String.fromCharCodes(bytes);
          debugPrint("Parsed BLE payload: $payload");

          // Expected format: "userId|name|tagline|hint" or "userId|name|tagline|hint|SIGNAL"
          final parts = payload.split('|');
          if (parts.isNotEmpty) {
            final userId = parts[0];
            final name = parts.length > 1 && parts[1].isNotEmpty
                ? parts[1]
                : null;
            final tagline = parts.length > 2 && parts[2].isNotEmpty
                ? parts[2]
                : null;
            final hint = parts.length > 3 && parts[3].isNotEmpty
                ? parts[3]
                : null;

            // Check for ping state or message (5th part)
            if (parts.length > 4 && parts[4].isNotEmpty) {
              final signal = parts[4];
              debugPrint('Detected signal from $userId: $signal');

              if (signal.startsWith('MSG:')) {
                // This is a message - treat it as a ping state so it gets processed
                _pingStateController.add({
                  'userId': userId,
                  'state': signal, // Will be "MSG:message_text"
                  'name': name,
                  'hint': hint,
                  'timestamp': DateTime.now().millisecondsSinceEpoch,
                });
              } else if (signal == 'HAS_MSG') {
                // User has pending messages for me (legacy - not used in new approach)
                _messageNotificationController.add(userId);
              } else {
                // Ping state (PING:targetId or ACCEPT:targetId)
                _pingStateController.add({
                  'userId': userId,
                  'state': signal,
                  'name': name,
                  'hint': hint,
                  'timestamp': DateTime.now().millisecondsSinceEpoch,
                });
              }
            }

            return DiscoveredUser(
              userId: userId,
              name: name,
              tagline: tagline,
              hint: hint,
              rssi: result.rssi,
              timestamp: DateTime.now(),
            );
          }
        } catch (e) {
          debugPrint('Error parsing advertisement: $e');
        }
      }
    }
    return null;
  }
}
