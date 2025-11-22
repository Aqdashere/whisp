import 'package:equatable/equatable.dart';

class DiscoveredUser extends Equatable {
  final String userId;
  final String? name;
  final String? tagline;
  final String? hint;
  final int rssi;
  final DateTime timestamp;

  const DiscoveredUser({
    required this.userId,
    this.name,
    this.tagline,
    this.hint,
    required this.rssi,
    required this.timestamp,
  });

  String get displayName {
    // Use actual name if available, otherwise show first 8 characters of userId
    if (name != null && name!.isNotEmpty) {
      return name!;
    }
    return userId.length > 8 ? userId.substring(0, 8) : userId;
  }

  String get displayTagline {
    return tagline?.isNotEmpty == true ? tagline! : '';
  }

  String get displayHint {
    return hint?.isNotEmpty == true ? hint! : 'No hint';
  }

  // Proximity indicator based on RSSI
  // Typical BLE RSSI ranges: -30 to -100 dBm
  String get proximityLevel {
    if (rssi > -50) return 'Very Close';
    if (rssi > -70) return 'Nearby';
    if (rssi > -90) return 'Far';
    return 'Very Far';
  }

  @override
  List<Object?> get props => [userId, name, tagline, hint, rssi, timestamp];

  DiscoveredUser copyWith({
    String? userId,
    String? name,
    String? tagline,
    String? hint,
    int? rssi,
    DateTime? timestamp,
  }) {
    return DiscoveredUser(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      hint: hint ?? this.hint,
      rssi: rssi ?? this.rssi,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}
