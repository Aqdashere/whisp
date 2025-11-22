import 'package:get_it/get_it.dart';
import 'package:whisp/core/services/session_service.dart';
import 'package:whisp/core/services/chat_storage_service.dart';
import 'package:whisp/core/services/nearby_connections_service.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/core/services/nearby_transport_service.dart';
import 'package:whisp/features/session/bloc/session_bloc.dart';
import 'package:whisp/features/discovery/bloc/ping_bloc.dart';
import 'package:whisp/features/messages/bloc/conversations_bloc.dart';

final getIt = GetIt.instance;

void setupLocator() {
  // Core Services
  getIt.registerLazySingleton<SessionService>(() => SessionService());
  getIt.registerLazySingleton<ChatStorageService>(() => ChatStorageService());

  // Nearby Connections Services (replacing BLE)
  getIt.registerLazySingleton<NearbyConnectionsService>(
    () => NearbyConnectionsService(),
  );
  getIt.registerLazySingleton<TransportService>(
    () => NearbyTransportService(
      getIt<NearbyConnectionsService>(),
      getIt<SessionService>(),
    ),
  );

  // Blocs
  getIt.registerFactory<SessionBloc>(
    () => SessionBloc(getIt<SessionService>()),
  );
  getIt.registerFactory<PingBloc>(() => PingBloc(getIt<TransportService>()));
  getIt.registerFactory<ConversationsBloc>(
    () => ConversationsBloc(
      getIt<ChatStorageService>(),
      getIt<ChatStorageService>(), // Using ChatStorage instead of MessageQueue
    ),
  );
}
