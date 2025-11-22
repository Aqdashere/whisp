import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:whisp/features/messages/models/conversation.dart';
import 'package:whisp/core/services/chat_storage_service.dart';
import 'package:whisp/core/services/message_queue_service.dart';

// Events
abstract class ConversationsEvent extends Equatable {
  const ConversationsEvent();
  @override
  List<Object> get props => [];
}

class LoadConversations extends ConversationsEvent {}

class UpdateConversation extends ConversationsEvent {
  final String peerId;
  final String peerName;
  final String? lastMessage;
  final DateTime? lastMessageTime;

  const UpdateConversation({
    required this.peerId,
    required this.peerName,
    this.lastMessage,
    this.lastMessageTime,
  });

  @override
  List<Object> get props => [
    peerId,
    peerName,
    lastMessage ?? '',
    lastMessageTime ?? DateTime.now(),
  ];
}

class MarkConversationRead extends ConversationsEvent {
  final String peerId;
  const MarkConversationRead(this.peerId);
  @override
  List<Object> get props => [peerId];
}

// States
abstract class ConversationsState extends Equatable {
  const ConversationsState();
  @override
  List<Object> get props => [];
}

class ConversationsInitial extends ConversationsState {}

class ConversationsLoading extends ConversationsState {}

class ConversationsLoaded extends ConversationsState {
  final List<Conversation> conversations;
  final int totalUnread;

  const ConversationsLoaded({
    required this.conversations,
    required this.totalUnread,
  });

  @override
  List<Object> get props => [conversations, totalUnread];
}

class ConversationsError extends ConversationsState {
  final String message;
  const ConversationsError(this.message);
  @override
  List<Object> get props => [message];
}

// Bloc
class ConversationsBloc extends Bloc<ConversationsEvent, ConversationsState> {
  final ChatStorageService _chatStorage;
  final MessageQueueService _messageQueue;
  StreamSubscription? _messageQueueSubscription;

  ConversationsBloc(this._chatStorage, this._messageQueue)
    : super(ConversationsInitial()) {
    on<LoadConversations>(_onLoadConversations);
    on<UpdateConversation>(_onUpdateConversation);
    on<MarkConversationRead>(_onMarkConversationRead);

    // Listen to message queue changes
    _messageQueueSubscription = _messageQueue.pendingMessagesStream.listen((
      pendingCounts,
    ) {
      add(LoadConversations());
    });
  }

  Future<void> _onLoadConversations(
    LoadConversations event,
    Emitter<ConversationsState> emit,
  ) async {
    emit(ConversationsLoading());
    try {
      final conversations = await _loadAllConversations();
      final totalUnread = conversations.fold<int>(
        0,
        (sum, conv) => sum + conv.unreadCount,
      );
      emit(
        ConversationsLoaded(
          conversations: conversations,
          totalUnread: totalUnread,
        ),
      );
    } catch (e) {
      emit(ConversationsError(e.toString()));
    }
  }

  Future<void> _onUpdateConversation(
    UpdateConversation event,
    Emitter<ConversationsState> emit,
  ) async {
    if (state is ConversationsLoaded) {
      final currentState = state as ConversationsLoaded;
      final conversations = List<Conversation>.from(currentState.conversations);

      // Find existing conversation or create new one
      final existingIndex = conversations.indexWhere(
        (c) => c.peerId == event.peerId,
      );

      if (existingIndex >= 0) {
        conversations[existingIndex] = conversations[existingIndex].copyWith(
          peerName: event.peerName,
          lastMessage: event.lastMessage,
          lastMessageTime: event.lastMessageTime,
        );
      } else {
        conversations.add(
          Conversation(
            peerId: event.peerId,
            peerName: event.peerName,
            lastMessage: event.lastMessage,
            lastMessageTime: event.lastMessageTime,
            unreadCount: 0,
          ),
        );
      }

      // Sort by last message time
      conversations.sort((a, b) {
        if (a.lastMessageTime == null) return 1;
        if (b.lastMessageTime == null) return -1;
        return b.lastMessageTime!.compareTo(a.lastMessageTime!);
      });

      final totalUnread = conversations.fold<int>(
        0,
        (sum, conv) => sum + conv.unreadCount,
      );
      emit(
        ConversationsLoaded(
          conversations: conversations,
          totalUnread: totalUnread,
        ),
      );
    }
  }

  Future<void> _onMarkConversationRead(
    MarkConversationRead event,
    Emitter<ConversationsState> emit,
  ) async {
    if (state is ConversationsLoaded) {
      final currentState = state as ConversationsLoaded;
      final conversations = currentState.conversations.map((c) {
        if (c.peerId == event.peerId) {
          return c.copyWith(unreadCount: 0);
        }
        return c;
      }).toList();

      final totalUnread = conversations.fold<int>(
        0,
        (sum, conv) => sum + conv.unreadCount,
      );
      emit(
        ConversationsLoaded(
          conversations: conversations,
          totalUnread: totalUnread,
        ),
      );
    }
  }

  Future<List<Conversation>> _loadAllConversations() async {
    final conversations = <Conversation>[];
    final pendingCounts = _messageQueue.getPendingMessageCounts();

    // Get all chat histories
    final allChats = await _chatStorage.getAllChats();

    for (var peerId in allChats.keys) {
      final messages = allChats[peerId] ?? [];
      final lastMessage = messages.isNotEmpty ? messages.last.text : null;
      final lastMessageTime = messages.isNotEmpty
          ? messages.last.timestamp
          : null;
      final unreadCount = pendingCounts[peerId] ?? 0;

      conversations.add(
        Conversation(
          peerId: peerId,
          peerName:
              'User $peerId', // TODO: Get actual name from discovered users
          lastMessage: lastMessage,
          lastMessageTime: lastMessageTime,
          unreadCount: unreadCount,
        ),
      );
    }

    // Add conversations with pending messages but no chat history
    for (var peerId in pendingCounts.keys) {
      if (!allChats.containsKey(peerId)) {
        conversations.add(
          Conversation(
            peerId: peerId,
            peerName: 'User $peerId',
            lastMessage: null,
            lastMessageTime: null,
            unreadCount: pendingCounts[peerId]!,
          ),
        );
      }
    }

    // Sort by last message time
    conversations.sort((a, b) {
      if (a.lastMessageTime == null) return 1;
      if (b.lastMessageTime == null) return -1;
      return b.lastMessageTime!.compareTo(a.lastMessageTime!);
    });

    return conversations;
  }

  @override
  Future<void> close() {
    _messageQueueSubscription?.cancel();
    return super.close();
  }
}
