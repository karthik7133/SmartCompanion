import 'dart:developer';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../core/constants/api_endpoints.dart';

class SocketService {
  IO.Socket? socket;

  void connect(String userId, Function(dynamic) onMessageReceived, {Function(dynamic)? onDeviceActionTriggered}) {
    if (socket != null && socket!.connected) return;

    // Phase 1: Connection using userId query param
    socket = IO.io(ApiEndpoints.socketUrl, 
      IO.OptionBuilder()
        .setTransports(['websocket']) // Use WebSocket transport
        .setQuery({'userId': userId}) // Send userId in query
        .enableAutoConnect()
        .build()
    );

    socket!.onConnect((_) {
      log('Socket connection established: ${socket!.id}');
    });

    socket!.onDisconnect((_) {
      log('Socket disconnected');
    });

    socket!.onConnectError((err) => log('Socket connect error: $err'));
    
    // Custom events
    socket!.on('receive_message', (data) {
      log('Message received via socket: $data');
      onMessageReceived(data);
    });
    
    socket!.on('pong', (data) => log('Server pong: $data'));

    if (onDeviceActionTriggered != null) {
      socket!.on('trigger_device_action', (data) {
        log('Device action triggered via socket: $data');
        onDeviceActionTriggered(data);
      });
    }

    socket!.connect();
  }

  void disconnect() {
    socket?.disconnect();
    socket = null;
  }

  void sendMessage(String event, dynamic data) {
    if (socket != null && socket!.connected) {
      socket!.emit(event, data);
    } else {
      log('Cannot send message: Socket not connected');
    }
  }
}
