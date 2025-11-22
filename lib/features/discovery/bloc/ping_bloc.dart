import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/core/services/ble_service.dart';
import 'package:whisp/core/services/session_service.dart';

// Events
abstract class PingEvent extends Equatable {
  const PingEvent();
  @override
  List<Object> get props => [];
}

class SendPing extends PingEvent {
  final String receiverId;
  final String? hint;
  const SendPing(this.receiverId, this.hint);
  @override
  List<Object> get props => [receiverId, hint ?? ''];
}

class IncomingPingReceived extends PingEvent {
  final Ping ping;
  const IncomingPingReceived(this.ping);
  @override
  List<Object> get props => [ping];
}

class AcceptPing extends PingEvent {
  final Ping ping; // Changed from pingId to full ping object
  const AcceptPing(this.ping);
  @override
  List<Object> get props => [ping];
}

class IgnorePing extends PingEvent {
  final String pingId;
  const IgnorePing(this.pingId);
  @override
  List<Object> get props => [pingId];
}

// States
abstract class PingState extends Equatable {
  const PingState();
  @override
  List<Object> get props => [];
}

class PingInitial extends PingState {}

class PingSending extends PingState {}

class PingSentSuccess extends PingState {}

class PingSentFailure extends PingState {
  final String error;
  const PingSentFailure(this.error);
  @override
  List<Object> get props => [error];
}

class PingReceived extends PingState {
  final Ping ping;
  const PingReceived(this.ping);
  @override
  List<Object> get props => [ping];
}

// Bloc
class PingBloc extends Bloc<PingEvent, PingState> {
  final TransportService _transportService;
  StreamSubscription? _pingSubscription;

  PingBloc(this._transportService) : super(PingInitial()) {
    on<SendPing>(_onSendPing);
    on<IncomingPingReceived>(_onIncomingPingReceived);
    on<AcceptPing>(_onAcceptPing);
    on<IgnorePing>(_onIgnorePing);

    _pingSubscription = _transportService.incomingPings.listen((ping) {
      add(IncomingPingReceived(ping));
    });
  }

  Future<void> _onSendPing(SendPing event, Emitter<PingState> emit) async {
    emit(PingSending());
    try {
      await _transportService.sendPing(event.receiverId, event.hint);
      emit(PingSentSuccess());
      // Reset to initial after a delay or handled by UI
      await Future.delayed(const Duration(seconds: 2));
      emit(PingInitial());
    } catch (e) {
      emit(PingSentFailure(e.toString()));
    }
  }

  void _onIncomingPingReceived(
    IncomingPingReceived event,
    Emitter<PingState> emit,
  ) {
    emit(PingReceived(event.ping));
  }

  Future<void> _onAcceptPing(AcceptPing event, Emitter<PingState> emit) async {
    try {
      // Send ping acceptance via advertising
      final bleService = BleService();
      final sessionService = SessionService();

      // Set acceptance state
      bleService.setPingState('ACCEPT:${event.ping.senderId}');

      // Re-advertise with acceptance state
      final profile = sessionService.profile;
      final myId = sessionService.userId;
      final payload =
          "$myId|${profile.name}|${profile.tagline}|${profile.hint}|ACCEPT:${event.ping.senderId}";

      await bleService.stopAdvertising();
      await bleService.startAdvertising(payload);

      await _transportService.acceptPing(event.ping.id);
      emit(PingInitial()); // Or navigate to Chat
    } catch (e) {
      emit(PingSentFailure(e.toString()));
    }
  }

  Future<void> _onIgnorePing(IgnorePing event, Emitter<PingState> emit) async {
    await _transportService.ignorePing(event.pingId);
    emit(PingInitial());
  }

  @override
  Future<void> close() {
    _pingSubscription?.cancel();
    return super.close();
  }
}
