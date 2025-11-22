import 'package:hive/hive.dart';

part 'profile_model.g.dart';

@HiveType(typeId: 0)
class UserProfile {
  @HiveField(0)
  final String name;

  @HiveField(1)
  final String tagline;

  @HiveField(2)
  final String avatarAsset;

  @HiveField(3)
  final String hint;

  const UserProfile({
    required this.name,
    required this.tagline,
    required this.avatarAsset,
    required this.hint,
  });

  factory UserProfile.empty() {
    return const UserProfile(
      name: 'Anonymous',
      tagline: 'Just passing by...',
      avatarAsset: 'assets/avatars/default.png',
      hint: 'Looking for someone',
    );
  }

  UserProfile copyWith({
    String? name,
    String? tagline,
    String? avatarAsset,
    String? hint,
  }) {
    return UserProfile(
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      avatarAsset: avatarAsset ?? this.avatarAsset,
      hint: hint ?? this.hint,
    );
  }
}
