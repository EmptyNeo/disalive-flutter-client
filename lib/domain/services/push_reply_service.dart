import 'dart:convert';
import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/push_message_target.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';

class PushReplyService {
  PushReplyService({HttpClientService? httpClient})
    : _httpClient = httpClient ?? _resolveHttpClient();

  final HttpClientService _httpClient;

  static HttpClientService _resolveHttpClient() {
    if (sl.isRegistered<HttpClientService>()) {
      return sl<HttpClientService>();
    }
    return HttpClientService(secureStorage: SecureStorageService());
  }

  static bool isReplyablePayload(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    if (type != 'new_message' &&
        type != 'server_message' &&
        type != 'new_server_message') {
      return false;
    }
    final target = PushMessageTarget.fromData(data);
    return target.chatId != null;
  }

  static int notificationIdForData(Map<String, dynamic> data) {
    final target = PushMessageTarget.fromData(data);
    if (target.chatId != null) {
      return target.chatId! & 0x7FFFFFFF;
    }
    return DateTime.now().millisecondsSinceEpoch.remainder(100000);
  }

  static Map<String, dynamic>? decodePayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<Either<Failure, bool>> sendReply({
    required Map<String, dynamic> payloadData,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return Left(ClientFailure('Пустой текст ответа'));
    }

    final target = PushMessageTarget.fromData(payloadData);
    final chatId = target.chatId;
    if (chatId == null) {
      return Left(ClientFailure('Чат для ответа не найден'));
    }

    final int entityId;
    final EntityType entityType;

    if (target.serverId != null) {
      entityId = target.serverId!;
      entityType = EntityType.server;
    } else if (target.channelId != null) {
      final resolvedServerId = await _resolveServerIdByChannel(
        target.channelId!,
      );
      if (resolvedServerId != null) {
        entityId = resolvedServerId;
        entityType = EntityType.server;
      } else {
        entityId = chatId;
        entityType = EntityType.chat;
      }
    } else {
      entityId = chatId;
      entityType = EntityType.chat;
    }

    final localGeneratedId = _generateLocalId();
    return _httpClient.postMultipart<bool>(
      endpoint: 'messages/create.php',
      data: {
        'chatId': chatId,
        'entityId': entityId,
        'entityType': entityType.value,
        'localGeneratedId': localGeneratedId,
        'text': trimmed,
      },
      files: const {},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) => json is Map<String, dynamic>,
    );
  }

  Future<int?> _resolveServerIdByChannel(int channelId) async {
    final result = await _httpClient.get<int?>(
      endpoint: 'channelsServer/get.php',
      queryParams: {'id': channelId},
      apiType: ApiType.v1,
      requireAuth: true,
      fromJson: (json) {
        if (json is Map) {
          final raw = json['serverId'] ?? json['fkServer'];
          return int.tryParse(raw?.toString() ?? '');
        }
        return null;
      },
    );
    return result.fold((_) => null, (value) => value);
  }

  static String _generateLocalId() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final rand = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'push_reply_${now}_$rand';
  }
}
