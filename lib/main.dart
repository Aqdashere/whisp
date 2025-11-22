import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:whisp/core/services/service_locator.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/core/services/chat_storage_service.dart';
import 'package:whisp/core/services/message_queue_service.dart';
import 'package:whisp/features/discovery/discovery_screen.dart';
import 'package:whisp/features/chat/chat_screen.dart';
import 'package:whisp/features/chat/bloc/chat_bloc.dart';
import 'package:whisp/features/profile/profile_screen.dart';
import 'package:whisp/features/messages/messages_screen.dart';
import 'package:whisp/features/discovery/bloc/scan_bloc.dart';
import 'package:whisp/features/discovery/bloc/ping_bloc.dart';
import 'package:whisp/features/session/bloc/session_bloc.dart';
import 'package:whisp/features/messages/bloc/conversations_bloc.dart';
import 'package:whisp/core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupLocator();

  // Initialize Hive and services
  await Hive.initFlutter();
  await getIt<ChatStorageService>().init();
  await getIt<MessageQueueService>().init();

  runApp(const WhispApp());
}

class WhispApp extends StatelessWidget {
  const WhispApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => getIt<SessionBloc>()..add(SessionStarted()),
        ),
        BlocProvider(create: (_) => getIt<ScanBloc>()),
        BlocProvider(create: (_) => getIt<PingBloc>()),
        BlocProvider(
          create: (_) => getIt<ConversationsBloc>()..add(LoadConversations()),
        ),
      ],
      child: MaterialApp.router(
        title: 'Whisp',
        theme: AppTheme.darkTheme,
        routerConfig: _router,
      ),
    );
  }
}

final _router = GoRouter(
  routes: [
    GoRoute(path: '/', builder: (context, state) => const DiscoveryScreen()),
    GoRoute(
      path: '/chat/:peerId',
      builder: (context, state) {
        final peerId = state.pathParameters['peerId']!;
        return BlocProvider(
          create: (_) => ChatBloc(
            getIt<TransportService>(),
            getIt<ChatStorageService>(),
            peerId,
          ),
          child: ChatScreen(peerId: peerId),
        );
      },
    ),
    GoRoute(
      path: '/profile',
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: '/messages',
      builder: (context, state) => const MessagesScreen(),
    ),
  ],
);
