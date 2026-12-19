// lib/domain/repositories/chat_server_repository.dart
import 'package:dartz/dartz.dart';
import 'package:disalive/domain/enums/ui/ws_connection_status.dart';
import 'package:disalive/domain/failures/failures.dart';

abstract class ChatServerRepository {
  Future<Either<Failure, void>> connect();

  void disconnect({bool clearCursor = false});

  void send(Map<String, dynamic> data);

  bool get isConnected;

  String? get lastEventId;

  Stream<WsConnectionStatus> get connectionStatusStream;

  Stream<void> get resyncRequiredStream;
}
