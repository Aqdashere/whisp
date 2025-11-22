import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:whisp/features/discovery/bloc/scan_bloc.dart';
import 'package:whisp/features/discovery/bloc/ping_bloc.dart';
import 'package:whisp/features/discovery/models/discovered_user.dart';
import 'package:whisp/features/messages/bloc/conversations_bloc.dart';
import 'package:whisp/shared/widgets/pulse_widget.dart';
import 'package:whisp/shared/widgets/glass_container.dart';

class DiscoveryScreen extends StatelessWidget {
  const DiscoveryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Whisp Discovery'),
        actions: [
          // Messages icon with badge
          BlocBuilder<ConversationsBloc, ConversationsState>(
            builder: (context, state) {
              final unreadCount = state is ConversationsLoaded
                  ? state.totalUnread
                  : 0;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.message),
                    onPressed: () {
                      context.push('/messages');
                    },
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () {
              context.push('/profile');
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<ScanBloc>().add(StartScan());
            },
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A0E21), // Midnight Blue
              Color(0xFF1D1E33), // Dark Blue Grey
            ],
          ),
        ),
        child: BlocListener<PingBloc, PingState>(
          listener: (context, state) {
            if (state is PingSentSuccess) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Ping sent!')));
            } else if (state is PingReceived) {
              // Check if this is an acceptance or a new ping request
              if (state.ping.hint == 'ACCEPTED') {
                // This is an acceptance - add to conversations
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Ping accepted! Check messages to chat.'),
                  ),
                );
                // Update conversations
                context.read<ConversationsBloc>().add(
                  UpdateConversation(
                    peerId: state.ping.senderId,
                    peerName: 'User ${state.ping.senderId}',
                    lastMessage: 'Ping accepted',
                    lastMessageTime: DateTime.now(),
                  ),
                );
              } else {
                // This is a new ping request - show dialog
                _showIncomingPingDialog(context, state.ping);
              }
            }
          },
          child: RefreshIndicator(
            onRefresh: () async {
              context.read<ScanBloc>().add(StartScan());
              // Wait a bit for the scan to start
              await Future.delayed(const Duration(milliseconds: 500));
            },
            child: BlocBuilder<ScanBloc, ScanState>(
              builder: (context, state) {
                if (state is ScanInitial) {
                  return _buildScrollableContent(
                    const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.bluetooth_searching,
                            size: 64,
                            color: Colors.white54,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'Pull down to start scanning',
                            style: TextStyle(color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                  );
                } else if (state is ScanInProgress) {
                  return PulseWidget(
                    isPulsing: true,
                    child: _buildUserList(state.users, true),
                  );
                } else if (state is ScanLoadSuccess) {
                  return _buildUserList(state.users, false);
                } else if (state is ScanFailure) {
                  return _buildScrollableContent(
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 64,
                            color: Colors.redAccent,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Error: ${state.error}',
                            style: const TextStyle(color: Colors.white70),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Pull down to try again',
                            style: TextStyle(color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScrollableContent(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildUserList(List<DiscoveredUser> users, bool isScanning) {
    if (users.isEmpty) {
      return _buildScrollableContent(
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 64,
                color: Colors.white.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 16),
              Text(
                'No whispers nearby...',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isScanning ? 'Still scanning...' : 'Pull down to refresh',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.3),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 100, 16, 16),
      itemCount: users.length,
      itemBuilder: (context, index) {
        final user = users[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: GlassContainer(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Colors.white.withValues(alpha: 0.1),
                child: const Icon(Icons.bluetooth, color: Colors.white),
              ),
              title: Text(
                user.displayName,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (user.displayTagline.isNotEmpty) ...[
                    Text(
                      user.displayTagline,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontStyle: FontStyle.italic,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    'Hint: ${user.displayHint}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.proximityLevel,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () => _showPingDialog(context, user.userId),
            ),
          ),
        );
      },
    );
  }

  void _showPingDialog(BuildContext context, String receiverId) {
    final TextEditingController hintController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Send Ping'),
          content: TextField(
            controller: hintController,
            decoration: const InputDecoration(
              labelText: 'Hint (Optional)',
              hintText: 'e.g., "Red hoodie"',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                context.read<PingBloc>().add(
                  SendPing(receiverId, hintController.text),
                );
                Navigator.pop(context);
              },
              child: const Text('Send'),
            ),
          ],
        );
      },
    );
  }

  void _showIncomingPingDialog(BuildContext context, dynamic ping) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Incoming Ping!'),
          content: Text(
            'Someone nearby wants to chat.\nHint: "${ping.hint ?? "No hint"}"',
          ),
          actions: [
            TextButton(
              onPressed: () {
                context.read<PingBloc>().add(IgnorePing(ping.id));
                Navigator.pop(context);
              },
              child: const Text('Ignore'),
            ),
            TextButton(
              onPressed: () {
                context.read<PingBloc>().add(AcceptPing(ping));
                Navigator.pop(context);
                // Add to conversations
                context.read<ConversationsBloc>().add(
                  UpdateConversation(
                    peerId: ping.senderId,
                    peerName: 'User ${ping.senderId}',
                    lastMessage: 'Ping accepted',
                    lastMessageTime: DateTime.now(),
                  ),
                );
                // Navigate to messages screen
                context.push('/messages');
              },
              child: const Text('Accept'),
            ),
          ],
        );
      },
    );
  }
}
