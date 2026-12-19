import 'package:disalive/domain/enums/action_type.dart';

class WsEvent {
  final String table;
  final ActionType action;
  final Map<String, dynamic> data;
  final bool isSelf;
  final bool isReplayed;
  final String? wsEventId;

  WsEvent({
    required this.table,
    required this.action,
    required this.data,
    required this.isSelf,
    this.isReplayed = false,
    this.wsEventId,
  });
}
