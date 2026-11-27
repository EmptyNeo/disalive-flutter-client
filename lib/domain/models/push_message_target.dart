class PushMessageTarget {
  const PushMessageTarget({this.chatId, this.serverId, this.channelId});

  final int? chatId;
  final int? serverId;
  final int? channelId;

  bool get isServerMessage => serverId != null || channelId != null;

  static PushMessageTarget fromData(Map<String, dynamic> data) {
    int? positive(Object? value) {
      final parsed = int.tryParse(value?.toString() ?? '');
      return parsed != null && parsed > 0 ? parsed : null;
    }

    final entityType = data['entityType']?.toString().toLowerCase();
    return PushMessageTarget(
      chatId: positive(data['chatId']),
      serverId:
          positive(data['serverId']) ??
          (entityType == 'server' ? positive(data['entityId']) : null),
      channelId: positive(data['channelId']),
    );
  }
}
