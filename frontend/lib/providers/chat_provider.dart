import 'dart:developer';
import 'package:flutter/material.dart';
import '../models/message_model.dart';
import '../services/socket_service.dart';
import '../services/api_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatProvider extends ChangeNotifier {
  final List<MessageModel> _messages = [];
  final SocketService _socketService = SocketService();
  final ApiService _apiService = ApiService();

  bool _isTyping = false;
  bool _isLoadingHistory = false;
  bool _initialized = false;   // ← guard: prevent double-init
  String? _currentUserId;

  List<MessageModel> get messages => List.unmodifiable(_messages);
  bool get isTyping => _isTyping;
  bool get isLoadingHistory => _isLoadingHistory;

  // ─── Public API ────────────────────────────────────────────────────────────

  /// Call once when the elder logs in / home screen mounts.
  /// Safe to call again — will only re-init if userId changed.
  void initSocket(String userId) {
    if (_initialized && _currentUserId == userId) {
      log('ChatProvider: already initialized for $userId — skipping.');
      return;
    }

    // Tear down any previous session cleanly
    _reset();

    _currentUserId = userId;
    _initialized = true;

    log('ChatProvider: Initializing socket for userId=$userId');
    _loadHistory(userId);

    _socketService.connect(userId, (data) {
      log('ChatProvider: receive_message event: $data');
      _isTyping = false;

      final incoming = MessageModel.fromJson(data);

      // The backend echoes the elder's own message back AND sends the AI reply.
      // We only want the AI reply here because we already added the elder's
      // message optimistically in sendChatMessage().
      if (incoming.senderId == userId) {
        log('ChatProvider: ignoring echo of own message (already added optimistically)');
        return;
      }

      _addMessage(incoming);
    }, onDeviceActionTriggered: (data) async {
      _isTyping = false;
      final action = data['action'];
      final actionData = data['data'];

      if (action == 'make_phone_call') {
        final phoneNumber = actionData['phoneNumber'];
        final Uri callUri = Uri.parse('tel:$phoneNumber');
        
        _addMessage(MessageModel(
          senderId: 'AI',
          text: 'Calling $phoneNumber now...',
          timestamp: DateTime.now(),
        ));
        
        if (await canLaunchUrl(callUri)) {
          await launchUrl(callUri);
        } else {
          _addMessage(MessageModel(
            senderId: 'AI',
            text: 'I tried to open the phone dialer, but it seems this device doesn\'t support it.',
            timestamp: DateTime.now(),
          ));
        }
      } else if (action == 'play_spotify_song') {
        final songQuery = actionData['searchQuery'];
        final Uri spotifyUri = Uri.parse('spotify:search:$songQuery');
        
        _addMessage(MessageModel(
          senderId: 'AI',
          text: 'Opening Spotify for $songQuery...',
          timestamp: DateTime.now(),
        ));
        
        if (await canLaunchUrl(spotifyUri)) {
          await launchUrl(spotifyUri);
        } else {
          _addMessage(MessageModel(
            senderId: 'AI',
            text: 'I tried to open Spotify, but it seems this device doesn\'t support it.',
            timestamp: DateTime.now(),
          ));
        }
      }
    });
  }

  /// Fully resets the companion-chat state (called on logout or userId change).
  void _reset() {
    _messages.clear();
    _isTyping = false;
    _isLoadingHistory = false;
    _initialized = false;
    _currentUserId = null;
    _socketService.disconnect();
    log('ChatProvider: session reset');
  }

  /// Public reset — call on logout.
  void resetSession() => _reset();

  // ─── Sending ────────────────────────────────────────────────────────────────

  Future<void> sendChatMessage(String text) async {
    if (text.trim().isEmpty) return;

    log('ChatProvider: Sending message: "$text"');

    // 1. Optimistic add — show elder's message immediately.
    final optimistic = MessageModel(
      senderId: _currentUserId ?? 'elder',
      text: text,
      timestamp: DateTime.now(),
    );
    _addMessage(optimistic);

    // 2. Show typing indicator & emit to backend.
    _isTyping = true;
    notifyListeners();

    _socketService.sendMessage('send_message', {
      'text': text,
      'timestamp': DateTime.now().toIso8601String(),
    });

    // Fallback: clear typing indicator after 30 s in case AI never replies.
    Future.delayed(const Duration(seconds: 30), () {
      if (_isTyping) {
        _isTyping = false;
        notifyListeners();
      }
    });
  }

  void callForHelp() {
    log('ChatProvider: Emitting call_for_help');
    _socketService.sendMessage('call_for_help', {
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  // ─── History loading ────────────────────────────────────────────────────────

  Future<void> _loadHistory(String userId) async {
    _isLoadingHistory = true;
    notifyListeners();
    try {
      log('ChatProvider: Loading history for userId=$userId');
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken()
          ?? 'DEV_BYPASS_$userId';
      final history = await _apiService.getChatHistory(userId, idToken);
      log('ChatProvider: Got ${history.length} history messages');

      // history is already oldest-first (ApiService reverses it)
      for (final m in history) {
        _messages.add(MessageModel.fromJson(m));
      }
      log('ChatProvider: Loaded ${_messages.length} messages');
    } catch (e) {
      log('ChatProvider: Failed to load history: $e');
    }
    _isLoadingHistory = false;
    notifyListeners();
  }

  // ─── Internal helpers ───────────────────────────────────────────────────────

  void _addMessage(MessageModel message) {
    _messages.add(message);
    log('ChatProvider: +msg senderId=${message.senderId} total=${_messages.length}');
    notifyListeners();
  }

  @override
  void dispose() {
    _socketService.disconnect();
    super.dispose();
  }
}
