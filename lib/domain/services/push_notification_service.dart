import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/push_message_target.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:disalive/data/network/cert_http_overrides.dart';
import 'package:disalive/domain/services/crop_to_circle.dart';
import 'package:disalive/domain/services/push_reply_service.dart';
import 'package:disalive/presentation/features/chat/chat_screen.dart';
import 'package:disalive/presentation/features/calls/call_screen.dart';
import 'package:disalive/presentation/features/home/home_screen.dart';
import 'package:disalive/presentation/features/requests/requests_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    hide Message;

// Message из плагина уведомлений — отдельно, с префиксом, чтобы не конфликтовал
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    as fln
    show Message;

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  debugPrint("🔔 Firebase поймал пуш в фоне: ${message.messageId}");

  // Для data-only пушей показываем локальное уведомление с кнопкой «Ответить»
  if (message.notification == null &&
      (message.data['title'] != null || message.data['body'] != null)) {
    await PushNotificationService().showFromBackground(message);
  }
}

@pragma('vm:entry-point')
Future<void> notificationTapBackground(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await CertHttpOverrides.init();
  await PushNotificationService.handleReplyAction(response);
}

class PushNotificationService {
  static const String replyActionId = 'reply_message';
  static const String messageCategoryId = 'disalive_message_category';

  static final PushNotificationService _instance =
      PushNotificationService._internal();

  factory PushNotificationService() => _instance;

  PushNotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  RemoteMessage? _pendingNotification;
  bool _openingPending = false;

  void openPendingNotification() {
    if (_openingPending || _pendingNotification == null) return;
    final homeContext = HomeScreen.scopeContext;
    if (homeContext == null || !homeContext.mounted) return;
    final message = _pendingNotification!;
    _pendingNotification = null;
    _openingPending = true;
    _onNotificationTap(message).whenComplete(() {
      _openingPending = false;
      openPendingNotification();
    });
  }

  Future<void> init() async {
    if (_isInitialized) return;

    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'disalive_channel',
      'Disalive',
      description: 'Уведомления Disalive',
      importance: Importance.max,
      playSound: true,
    );

    const androidSettings = AndroidInitializationSettings('ic_notification');
    final iosSettings = DarwinInitializationSettings(
      notificationCategories: [
        DarwinNotificationCategory(
          messageCategoryId,
          actions: [
            DarwinNotificationAction.text(
              replyActionId,
              'Ответить',
              buttonTitle: 'Отправить',
              placeholder: 'Сообщение...',
            ),
          ],
        ),
      ],
    );
    final settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.actionId == replyActionId) {
          handleReplyAction(response);
          return;
        }
        debugPrint(
          '➡️ Клик по уведомлению (Foreground). Payload: ${response.payload}',
        );
        if (response.payload != null) {
          try {
            final Map<String, dynamic> data = jsonDecode(response.payload!);
            _onNotificationTap(RemoteMessage(data: data));
          } catch (e) {
            debugPrint('Ошибка обработки payload: $e');
          }
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(channel);
    }

    _setupHandlers();
    await checkInitialMessage();

    _isInitialized = true;
  }

  static Future<String?> getToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        return await messaging.getToken();
      }
      return null;
    } catch (e) {
      debugPrint('FCM Token retrieval error: $e');
      return null;
    }
  }

  void _setupHandlers() {
    FirebaseMessaging.onMessage.listen((message) {
      debugPrint('➡️ Получен пуш в Foreground: ${message.messageId}');
      _showNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('➡️ Клик по системному уведомлению (Background)');
      _onNotificationTap(message);
    });
  }

  Future<void> checkInitialMessage() async {
    debugPrint('🔍 Проверка InitialMessage (Холодный старт)...');

    // 1. Запуск из системного FCM-уведомления
    final message = await FirebaseMessaging.instance.getInitialMessage();
    if (message != null) {
      debugPrint('➡️ Найдено сообщение холодного старта: ${message.messageId}');
      _pendingNotification = message;
      return;
    }

    // 2. Запуск из локального уведомления
    final launchDetails = await _localNotifications
        .getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp ?? false) {
      final payload = launchDetails!.notificationResponse?.payload;
      if (payload != null) {
        try {
          final data = jsonDecode(payload) as Map<String, dynamic>;
          _pendingNotification = RemoteMessage(data: data);
        } catch (e) {
          debugPrint('Ошибка payload при холодном старте: $e');
        }
      }
    }
  }

  /// Скачивает аватар в память. Возвращает null при любой ошибке.
  Future<Uint8List?> _downloadAvatar(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client
          .getUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 5));
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      if (response.statusCode != 200) return null;

      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 5))) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } catch (e) {
      debugPrint('Не удалось скачать аватар: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<BuildContext?> _waitForHomeContext() async {
    for (var i = 0; i < 60; i++) {
      final ctx = HomeScreen.scopeContext;
      if (ctx != null && ctx.mounted) return ctx;
      await Future.delayed(const Duration(milliseconds: 250));
    }
    return null;
  }

  Future<void> _openServerMessage(
    BuildContext context,
    PushMessageTarget target,
  ) async {
    final serverRepository = sl<ServerRepository>();
    final channelRepository = sl<ChannelServerRepository>();
    var serverId = target.serverId;
    if (serverId == null && target.channelId != null) {
      final channelResult = await channelRepository.getById(target.channelId!);
      channelResult.fold(
        (failure) =>
            debugPrint('Канал из уведомления не найден: ${failure.message}'),
        (channel) => serverId = channel.serverId,
      );
    }
    if (serverId == null && target.chatId != null) {
      for (final server in serverRepository.getCached()) {
        if (server.id == null) continue;
        if (server.channelChatIds?.contains(target.chatId) == true ||
            channelRepository
                .getCached(server.id!)
                .any((channel) => channel.chatId == target.chatId)) {
          serverId = server.id;
          break;
        }
      }
    }
    if (serverId == null) {
      final result = await serverRepository.get();
      final servers = result.getOrElse(() => const []);
      for (final server in servers) {
        if (server.id == null) continue;
        if (server.channelChatIds?.contains(target.chatId) == true ||
            channelRepository
                .getCached(server.id!)
                .any((channel) => channel.chatId == target.chatId)) {
          serverId = server.id;
          break;
        }
      }
      if (serverId == null && target.chatId != null) {
        for (final server in servers) {
          if (server.id == null) continue;
          final channelsResult = await channelRepository.get(server.id!);
          final channels = channelsResult.getOrElse(() => const []);
          if (channels.any((channel) => channel.chatId == target.chatId)) {
            serverId = server.id;
            break;
          }
        }
      }
    }
    if (serverId == null || !context.mounted) {
      debugPrint('Сервер из уведомления не найден');
      return;
    }
    if (serverRepository.getByIdCached(serverId!) == null) {
      await serverRepository.get();
    }
    if (!context.mounted || serverRepository.getByIdCached(serverId!) == null) {
      debugPrint('Нет доступа к серверу $serverId из уведомления');
      return;
    }
    context.read<ServersBloc>().add(SelectServer(serverId));
    if (target.chatId == null && target.channelId == null) return;

    var channels = channelRepository.getCached(serverId!);
    if (!channels.any(
      (channel) =>
          channel.chatId == target.chatId ||
          channel.id == target.channelId ||
          channel.chatId == target.channelId,
    )) {
      final result = await channelRepository.get(serverId!);
      channels = result.getOrElse(() => const []);
    }
    if (!context.mounted) return;
    final channel = channels
        .where(
          (channel) =>
              channel.chatId == target.chatId ||
              channel.id == target.channelId ||
              channel.chatId == target.channelId,
        )
        .firstOrNull;
    if (channel == null) {
      debugPrint('Канал из уведомления не найден на сервере $serverId');
      return;
    }
    final resolvedChannel = channel.serverId == null
        ? ChannelServer.fromMap({...channel.toMap(), 'serverId': serverId})
        : channel;
    await ChatScreen.openServerChannel(context, resolvedChannel, false);
  }

  Future<void> showFromBackground(RemoteMessage message) async {
    const androidSettings = AndroidInitializationSettings('ic_notification');
    final iosSettings = DarwinInitializationSettings(
      notificationCategories: [
        DarwinNotificationCategory(
          messageCategoryId,
          actions: [
            DarwinNotificationAction.text(
              replyActionId,
              'Ответить',
              buttonTitle: 'Отправить',
              placeholder: 'Сообщение...',
            ),
          ],
        ),
      ],
    );
    await _localNotifications.initialize(
      InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );
    await _showNotification(message);
  }

  static Future<void> handleReplyAction(NotificationResponse response) async {
    if (response.actionId != replyActionId) return;
    final replyText = response.input?.trim();
    if (replyText == null || replyText.isEmpty) return;

    final payloadData = PushReplyService.decodePayload(response.payload);
    if (payloadData == null) return;

    final notificationId =
        response.id ?? PushReplyService.notificationIdForData(payloadData);
    final plugin = FlutterLocalNotificationsPlugin();
    final service = PushReplyService();
    final result = await service.sendReply(
      payloadData: payloadData,
      text: replyText,
    );

    await result.fold(
      (failure) async {
        debugPrint('❌ Не удалось отправить ответ из уведомления: ${failure.message}');
        await plugin.show(
          notificationId,
          'Не удалось отправить ответ',
          failure.message,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'disalive_channel',
              'Disalive',
              icon: 'ic_notification',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              silent: true,
            ),
            iOS: DarwinNotificationDetails(presentAlert: true),
          ),
          payload: response.payload,
        );
      },
      (_) async {
        await plugin.cancel(notificationId);
      },
    );
  }

  Future<void> _showNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if (title == null && body == null) return;

    final String payloadData = jsonEncode(message.data);
    final String? avatarUrl = message.data['avatarUrl']?.toString();
    final bool isReplyable = PushReplyService.isReplyablePayload(message.data);
    final int notificationId = PushReplyService.notificationIdForData(
      message.data,
    );

    Uint8List? avatarBytes;
    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      avatarBytes = await _downloadAvatar(avatarUrl);
      if (avatarBytes != null) {
        try {
          avatarBytes = await circleCrop(avatarBytes);
        } catch (e) {
          debugPrint('Не удалось скруглить аватар: $e'); // останется как есть
        }
      }
    }

    final Person sender = Person(
      name: title ?? 'Отправитель',
      icon: avatarBytes != null ? ByteArrayAndroidIcon(avatarBytes) : null,
    );

    final styleInformation = MessagingStyleInformation(
      sender,
      conversationTitle: title,
      messages: [fln.Message(body ?? '', DateTime.now(), sender)],
    );

    final androidActions = isReplyable
        ? const <AndroidNotificationAction>[
            AndroidNotificationAction(
              replyActionId,
              'Ответить',
              showsUserInterface: false,
              cancelNotification: false,
              inputs: [AndroidNotificationActionInput(label: 'Ответить...')],
            ),
          ]
        : null;

    await _localNotifications.show(
      notificationId,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          'disalive_channel',
          'Disalive',
          icon: 'ic_notification',
          channelDescription: 'Уведомления Disalive',
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: styleInformation,
          largeIcon: avatarBytes != null
              ? ByteArrayAndroidBitmap(avatarBytes)
              : null,
          actions: androidActions,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          categoryIdentifier: isReplyable ? messageCategoryId : null,
        ),
      ),
      payload: payloadData,
    );
  }

  Future<void> _onNotificationTap(RemoteMessage? message) async {
    if (message == null) return;

    final type = message.data['type'];

    switch (type) {
      case 'new_call':
        final int? chatId = int.tryParse('${message.data['chatId']}');
        if (chatId == null) return;

        final homeContext = await _waitForHomeContext();
        if (homeContext == null) {
          _pendingNotification = message;
          debugPrint('❌ HomeScreen не готов, не могу открыть звонок');
          return;
        }

        final result = await sl<ChatRepository>().get();
        if (!homeContext.mounted) return;

        result.fold((err) => debugPrint('Чат звонка не найден: $err'), (chats) {
          final chat = chats.where((c) => c.id == chatId).firstOrNull;
          if (chat == null) {
            debugPrint('Чат звонка $chatId не найден в списке');
            return;
          }
          CallScreen.open(
            homeContext,
            chatId: chatId,
            entityKey: EntityKey(entityId: chatId, entityType: EntityType.chat),
            title: chat.name,
            lastIdMessage: chat.idLastMessage,
            announceCall: false,
          );
        });
        break;

      case 'new_message':
      case 'server_message':
      case 'new_server_message':
        final target = PushMessageTarget.fromData(message.data);
        if (target.chatId == null &&
            target.channelId == null &&
            target.serverId == null) {
          return;
        }

        final homeContext = await _waitForHomeContext();
        if (homeContext == null || !homeContext.mounted) {
          _pendingNotification = message;
          debugPrint('❌ HomeScreen не готов, не могу открыть чат');
          return;
        }

        if (target.isServerMessage || type != 'new_message') {
          await _openServerMessage(homeContext, target);
          return;
        }

        final chatId = target.chatId;
        if (chatId == null) return;

        final result = await sl<ChatRepository>().get();
        if (!homeContext.mounted) return;

        final chats = result.getOrElse(() => const []);
        final chat = chats.where((c) => c.id == chatId).firstOrNull;
        if (chat?.type == ChatType.channel) {
          await _openServerMessage(homeContext, target);
        } else if (chat != null) {
          await ChatScreen.open(homeContext, chat, false);
        } else {
          // Старые push могут содержать только chatId канала сервера.
          await _openServerMessage(homeContext, target);
        }
        break;

      case 'friend_request':
        final homeContext = await _waitForHomeContext();
        if (homeContext == null) _pendingNotification = message;
        if (homeContext != null && homeContext.mounted) {
          RequestsScreen.open(homeContext);
        }
        break;

      default:
        // Уже на главной или на неизвестном типе — ничего не делаем
        break;
    }
  }
}
