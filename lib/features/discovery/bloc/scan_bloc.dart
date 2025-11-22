import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:whisp/core/services/ble_service.dart';
import 'package:whisp/features/discovery/models/discovered_user.dart';

// Events
abstract class ScanEvent extends Equatable {
  const ScanEvent();
  @override
  List<Object> get props => [];
}

class StartScan extends ScanEvent {}

class StopScan extends ScanEvent {}

class ScanResultsUpdated extends ScanEvent {
  final List<DiscoveredUser> users;
  const ScanResultsUpdated(this.users);
  @override
  List<Object> get props => [users];
}

// States
abstract class ScanState extends Equatable {
  const ScanState();
  @override
  List<Object> get props => [];
}

class ScanInitial extends ScanState {}

class ScanInProgress extends ScanState {
  final List<DiscoveredUser> users;
  const ScanInProgress(this.users);
  @override
  List<Object> get props => [users];
}

class ScanLoadSuccess extends ScanState {
  final List<DiscoveredUser> users;
  const ScanLoadSuccess(this.users);
  @override
  List<Object> get props => [users];
}

class ScanFailure extends ScanState {
  final String error;
  const ScanFailure(this.error);
  @override
  List<Object> get props => [error];
}

// Bloc
class ScanBloc extends Bloc<ScanEvent, ScanState> {
  final BleService _bleService;
  StreamSubscription? _scanSubscription;

  ScanBloc(this._bleService) : super(ScanInitial()) {
    on<StartScan>(_onStartScan);
    on<StopScan>(_onStopScan);
    on<ScanResultsUpdated>(_onScanResultsUpdated);
  }

  Future<void> _onStartScan(StartScan event, Emitter<ScanState> emit) async {
    emit(const ScanInProgress([]));
    try {
      await _bleService.startScan();
      _scanSubscription?.cancel();
      _scanSubscription = _bleService.scanResults.listen((results) {
        // Parse and deduplicate users
        final Map<String, DiscoveredUser> userMap = {};
        for (final result in results) {
          final user = _bleService.parseAdvertisement(result);
          if (user != null) {
            // Keep the most recent scan with best RSSI
            if (!userMap.containsKey(user.userId) ||
                userMap[user.userId]!.rssi < user.rssi) {
              userMap[user.userId] = user;
            }
          }
        }
        add(ScanResultsUpdated(userMap.values.toList()));
      });
    } catch (e) {
      emit(ScanFailure(e.toString()));
    }
  }

  Future<void> _onStopScan(StopScan event, Emitter<ScanState> emit) async {
    await _bleService.stopScan();
    _scanSubscription?.cancel();
    if (state is ScanInProgress) {
      emit(ScanLoadSuccess((state as ScanInProgress).users));
    }
  }

  void _onScanResultsUpdated(
    ScanResultsUpdated event,
    Emitter<ScanState> emit,
  ) {
    emit(ScanInProgress(event.users));
  }

  @override
  Future<void> close() {
    _scanSubscription?.cancel();
    return super.close();
  }
}
