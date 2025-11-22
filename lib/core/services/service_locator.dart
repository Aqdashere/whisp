import 'package:get_it/get_it.dart';
import 'package:whisp/core/services/session_service.dart';
import 'package:whisp/core/services/chat_storage_service.dart';
import 'package:whisp/core/services/message_queue_service.dart';
import 'package:whisp/core/services/ble_service.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/core/services/ble_transport_service.dart';
import 'package:whisp/features/session/bloc/session_bloc.dart';
import 'package:whisp/features/discovery/bloc/scan_bloc.dart';
import 'package:whisp/features/discovery/bloc/ping_bloc.dart';
import 'package:whisp/features/messages/bloc/conversations_bloc.dart';

final getIt = GetIt.instance;

void setupLocator() {
  // Core Services
  getIt.registerLazySingleton<SessionService>(() => SessionService());
  getIt.registerLazySingleton<ChatStorageService>(() => ChatStorageService());
  getIt.registerLazySingleton<MessageQueueService>(() => MessageQueueService());
  getIt.registerLazySingleton<BleService>(() => BleService());
  getIt.registerLazySingleton<TransportService>(
    () => BleTransportService(getIt<BleService>(), getIt<SessionService>()),
  );

  // Blocs
  getIt.registerFactory<SessionBloc>(
    () => SessionBloc(getIt<SessionService>()),
  );
  getIt.registerFactory<ScanBloc>(() => ScanBloc(getIt<BleService>()));
  getIt.registerFactory<PingBloc>(() => PingBloc(getIt<TransportService>()));
  getIt.registerFactory<ConversationsBloc>(
    () => ConversationsBloc(
      getIt<ChatStorageService>(),
      getIt<MessageQueueService>(),
    ),
  );
}
