import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:uuid/uuid.dart';
import 'package:whisp/core/services/transport_service.dart';
import 'package:whisp/core/services/chat_storage_service.dart';

// Models
class ChatMessage {
  final String id;
  final String senderId;
  final String text;
  final DateTime timestamp;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.timestamp,
  });
}

// Events
abstract class ChatEvent extends Equatable {
  const ChatEvent();
  @override
  List<Object> get props => [];
}

class SendMessage extends ChatEvent {
  final String text;
  const SendMessage(this.text);
  @override
  List<Object> get props => [text];
}

class LoadChatHistory extends ChatEvent {}

class IncomingMessageReceived extends ChatEvent {
  final ChatMessage message;
  const IncomingMessageReceived(this.message);
  @override
  List<Object> get props => [message];
}

// States
abstract class ChatState extends Equatable {
  const ChatState();
  @override
  List<Object> get props => [];
}

class ChatInitial extends ChatState {}

class ChatLoadSuccess extends ChatState {
  final List<ChatMessage> messages;
  const ChatLoadSuccess(this.messages);
  @override
  List<Object> get props => [messages];
}

// Bloc
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  final TransportService _transportService;
  final ChatStorageService _storageService;
  final String _peerId;
  final _uuid = const Uuid();
  StreamSubscription? _messageSubscription;

  ChatBloc(this._transportService, this._storageService, this._peerId)
    : super(ChatInitial()) {
    on<LoadChatHistory>(_onLoadChatHistory);
    on<SendMessage>(_onSendMessage);
    on<IncomingMessageReceived>(_onIncomingMessageReceived);

    // Load chat history
    add(LoadChatHistory());

    // Listen for incoming messages
    _messageSubscription = _transportService.incomingMessages.listen((message) {
      if (message.senderId == _peerId) {
        add(IncomingMessageReceived(message));
      }
    });
  }

  Future<void> _onLoadChatHistory(
    LoadChatHistory event,
    Emitter<ChatState> emit,
  ) async {
    final messages = await _storageService.loadMessages(_peerId);
    emit(ChatLoadSuccess(messages));
  }

  Future<void> _onSendMessage(
    SendMessage event,
    Emitter<ChatState> emit,
  ) async {
    final message = ChatMessage(
      id: _uuid.v4(),
      senderId: 'me',
      text: event.text,
      timestamp: DateTime.now(),
    );

    // Optimistic update
    final currentMessages = state is ChatLoadSuccess
        ? (state as ChatLoadSuccess).messages
        : <ChatMessage>[];
    emit(ChatLoadSuccess([...currentMessages, message]));

    // Persist message
    await _storageService.saveMessage(_peerId, message);

    // Send via transport
    await _transportService.sendMessage(_peerId, event.text);
  }

  void _onIncomingMessageReceived(
    IncomingMessageReceived event,
    Emitter<ChatState> emit,
  ) async {
    final currentMessages = state is ChatLoadSuccess
        ? (state as ChatLoadSuccess).messages
        : <ChatMessage>[];
    emit(ChatLoadSuccess([...currentMessages, event.message]));

    // Persist incoming message
    await _storageService.saveMessage(_peerId, event.message);
  }

  @override
  Future<void> close() {
    _messageSubscription?.cancel();
    return super.close();
  }
}
