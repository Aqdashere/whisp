import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:whisp/features/profile/models/profile_model.dart';

class SessionService {
  static const String _boxName = 'sessionBox';
  static const String _keyUserId = 'userId';
  static const String _keyProfile = 'profile';

  Future<void> init() async {
    await Hive.initFlutter();
    Hive.registerAdapter(UserProfileAdapter());
    await Hive.openBox(_boxName);
  }

  String get userId {
    final box = Hive.box(_boxName);
    String? id = box.get(_keyUserId);
    if (id == null) {
      id = const Uuid().v4();
      box.put(_keyUserId, id);
    }
    return id;
  }

  UserProfile get profile {
    final box = Hive.box(_boxName);
    return box.get(_keyProfile) ?? UserProfile.empty();
  }

  Future<void> saveProfile(UserProfile profile) async {
    final box = Hive.box(_boxName);
    await box.put(_keyProfile, profile);
  }

  Future<void> resetSession() async {
    final box = Hive.box(_boxName);
    final newId = const Uuid().v4();
    await box.put(_keyUserId, newId);
    // We might want to keep the profile across sessions, or reset it.
    // For now, let's keep the profile.
  }
}
