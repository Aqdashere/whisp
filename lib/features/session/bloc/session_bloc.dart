import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:whisp/core/services/session_service.dart';
import 'package:whisp/core/services/ble_service.dart';
import 'package:whisp/core/services/service_locator.dart';
import 'package:whisp/features/profile/models/profile_model.dart';

// Events
abstract class SessionEvent extends Equatable {
  const SessionEvent();
  @override
  List<Object> get props => [];
}

class SessionStarted extends SessionEvent {}

class SessionReset extends SessionEvent {}

// States
abstract class SessionState extends Equatable {
  const SessionState();
  @override
  List<Object> get props => [];
}

class SessionInitial extends SessionState {}

class SessionLoading extends SessionState {}

class SessionActive extends SessionState {
  final String userId;
  final UserProfile profile;
  final bool isPublic;

  const SessionActive({
    required this.userId,
    required this.profile,
    this.isPublic = false,
  });

  @override
  List<Object> get props => [userId, profile, isPublic];

  SessionActive copyWith({
    String? userId,
    UserProfile? profile,
    bool? isPublic,
  }) {
    return SessionActive(
      userId: userId ?? this.userId,
      profile: profile ?? this.profile,
      isPublic: isPublic ?? this.isPublic,
    );
  }
}

class UpdateProfile extends SessionEvent {
  final UserProfile profile;
  const UpdateProfile(this.profile);
  @override
  List<Object> get props => [profile];
}

class TogglePublicMode extends SessionEvent {
  final bool isPublic;
  const TogglePublicMode(this.isPublic);
  @override
  List<Object> get props => [isPublic];
}

class SessionError extends SessionState {
  final String message;
  const SessionError(this.message);
  @override
  List<Object> get props => [message];
}

// Bloc
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  final SessionService _sessionService;
  final BleService _bleService = getIt<BleService>();

  SessionBloc(this._sessionService) : super(SessionInitial()) {
    on<SessionStarted>(_onSessionStarted);
    on<SessionReset>(_onSessionReset);
    on<UpdateProfile>(_onUpdateProfile);
    on<TogglePublicMode>(_onTogglePublicMode);
  }

  Future<void> _onSessionStarted(
    SessionStarted event,
    Emitter<SessionState> emit,
  ) async {
    emit(SessionLoading());
    try {
      await _sessionService.init();
      final userId = _sessionService.userId;
      final profile = _sessionService.profile;

      emit(SessionActive(userId: userId, profile: profile));
    } catch (e) {
      emit(SessionError(e.toString()));
    }
  }

  Future<void> _onSessionReset(
    SessionReset event,
    Emitter<SessionState> emit,
  ) async {
    emit(SessionLoading());
    try {
      await _bleService.stopAdvertising();

      await _sessionService.resetSession();
      final userId = _sessionService.userId;
      final profile = _sessionService.profile;

      emit(SessionActive(userId: userId, profile: profile));
    } catch (e) {
      emit(SessionError(e.toString()));
    }
  }

  Future<void> _onUpdateProfile(
    UpdateProfile event,
    Emitter<SessionState> emit,
  ) async {
    if (state is SessionActive) {
      final currentState = state as SessionActive;
      await _sessionService.saveProfile(event.profile);
      emit(currentState.copyWith(profile: event.profile));

      // If public mode is on, restart advertising with updated profile
      if (currentState.isPublic) {
        final payload =
            "${currentState.userId}|${event.profile.name}|${event.profile.tagline}|${event.profile.hint}";
        await _bleService.stopAdvertising();
        await _bleService.startAdvertising(payload);
      }
    }
  }

  Future<void> _onTogglePublicMode(
    TogglePublicMode event,
    Emitter<SessionState> emit,
  ) async {
    if (state is SessionActive) {
      final currentState = state as SessionActive;

      if (event.isPublic) {
        // Start advertising with full profile data
        // Format: userId|name|tagline|hint
        final payload =
            "${currentState.userId}|${currentState.profile.name}|${currentState.profile.tagline}|${currentState.profile.hint}";
        await _bleService.startAdvertising(payload);
      } else {
        await _bleService.stopAdvertising();
      }

      emit(currentState.copyWith(isPublic: event.isPublic));
    }
  }

  @override
  Future<void> close() {
    _bleService.stopAdvertising();
    return super.close();
  }
}
