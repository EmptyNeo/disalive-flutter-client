import 'package:disalive/data/repositories/account_deletion_repository_impl.dart';
import 'package:disalive/data/repositories/app_update_repository_impl.dart';
import 'package:disalive/data/repositories/auth_repository_impl.dart';
import 'package:disalive/data/repositories/avatar_decoration_repository_impl.dart';
import 'package:disalive/data/repositories/category_channel_repository_impl.dart';
import 'package:disalive/data/repositories/calls_repository_impl.dart';
import 'package:disalive/data/repositories/channel_server_repository_impl.dart';
import 'package:disalive/data/repositories/chat_repository_impl.dart';
import 'package:disalive/data/repositories/complaint_repository_impl.dart';
import 'package:disalive/data/repositories/appeal_repository_impl.dart';
import 'package:disalive/data/repositories/local_chat_state_repository.dart';
import 'package:disalive/data/repositories/chat_server_repository_impl.dart';
import 'package:disalive/data/repositories/connections_repository_impl.dart';
import 'package:disalive/data/repositories/email_repository_impl.dart';
import 'package:disalive/data/repositories/friends_repository_impl.dart';
import 'package:disalive/data/repositories/gifs_repository_impl.dart';
import 'package:disalive/data/repositories/guild_tag_repository_impl.dart';
import 'package:disalive/data/repositories/ice_event_repository_impl.dart';
import 'package:disalive/data/repositories/invite_repository_impl.dart';
import 'package:disalive/data/repositories/members_repository_impl.dart';
import 'package:disalive/data/repositories/media_filter_repository_impl.dart';
import 'package:disalive/data/repositories/media_stats_repository_impl.dart';
import 'package:disalive/data/repositories/message_repository_impl.dart';
import 'package:disalive/data/repositories/message_pin_repository_impl.dart';
import 'package:disalive/data/repositories/bot_button_repository_impl.dart';
import 'package:disalive/data/repositories/bot_repository_impl.dart';
import 'package:disalive/data/repositories/poll_repository_impl.dart';
import 'package:disalive/domain/repositories/app_update_repository.dart';
import 'package:disalive/domain/repositories/poll_repository.dart';
import 'package:disalive/presentation/features/polls/bloc/poll_bloc.dart';
import 'package:disalive/data/repositories/permission_repository_impl.dart';
import 'package:disalive/data/repositories/preferred_emojis_repository_impl.dart';
import 'package:disalive/data/repositories/preferred_reactions_repository_impl.dart';
import 'package:disalive/data/repositories/profile_comments_repository_impl.dart';
import 'package:disalive/data/repositories/profile_comment_likes_repository_impl.dart';
import 'package:disalive/data/repositories/qr_login_repository_impl.dart';
import 'package:disalive/data/repositories/reactions_repository_impl.dart';
import 'package:disalive/data/repositories/requests_repository_impl.dart';
import 'package:disalive/data/repositories/role_member_repository_impl.dart';
import 'package:disalive/data/repositories/setting_repository_impl.dart';
import 'package:disalive/data/repositories/session_repository_impl.dart';
import 'package:disalive/data/repositories/server_repository_impl.dart';
import 'package:disalive/data/repositories/server_list_repository_impl.dart';
import 'package:disalive/data/repositories/server_emoji_pack_repository_impl.dart';
import 'package:disalive/data/repositories/server_event_repository_impl.dart';
import 'package:disalive/data/repositories/sticker_pack_repository_impl.dart';
import 'package:disalive/data/repositories/stickers_repository_impl.dart';
import 'package:disalive/data/repositories/totp_repository_impl.dart';
import 'package:disalive/data/repositories/user_repository_impl.dart';
import 'package:disalive/data/repositories/user_stickers_pack_repository_impl.dart';
import 'package:disalive/data/repositories/ws_repository_impl.dart';
import 'package:disalive/domain/repositories/account_deletion_repository.dart';
import 'package:disalive/domain/repositories/auth_repository.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:disalive/domain/repositories/category_channel_repository.dart';
import 'package:disalive/domain/repositories/calls_repository.dart';
import 'package:disalive/domain/repositories/channel_server_repository.dart';
import 'package:disalive/domain/repositories/chat_repository.dart';
import 'package:disalive/domain/repositories/complaint_repository.dart';
import 'package:disalive/domain/repositories/appeal_repository.dart';
import 'package:disalive/domain/repositories/chat_server_repository.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/domain/repositories/email_repository.dart';
import 'package:disalive/domain/repositories/friends_repository.dart';
import 'package:disalive/domain/repositories/gifs_repository.dart';
import 'package:disalive/domain/repositories/guild_tag_repository.dart';
import 'package:disalive/domain/repositories/ice_event_repository.dart';
import 'package:disalive/domain/repositories/invite_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/media_filter_repository.dart';
import 'package:disalive/domain/repositories/media_stats_repository.dart';
import 'package:disalive/domain/repositories/message_repository.dart';
import 'package:disalive/domain/repositories/message_pin_repository.dart';
import 'package:disalive/domain/repositories/bot_button_repository.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:disalive/domain/repositories/permission_repository.dart';
import 'package:disalive/domain/repositories/preferred_emojis_repository.dart';
import 'package:disalive/domain/repositories/preferred_reactions_repository.dart';
import 'package:disalive/domain/repositories/profile_comments_repository.dart';
import 'package:disalive/domain/repositories/profile_comment_likes_repository.dart';
import 'package:disalive/domain/repositories/qr_login_repository.dart';
import 'package:disalive/domain/repositories/reactions_repository.dart';
import 'package:disalive/domain/repositories/requests_repository.dart';
import 'package:disalive/domain/repositories/role_member_repository.dart';
import 'package:disalive/domain/repositories/setting_repository.dart';
import 'package:disalive/domain/repositories/session_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/repositories/server_list_repository.dart';
import 'package:disalive/domain/repositories/server_emoji_pack_repository.dart';
import 'package:disalive/domain/repositories/server_event_repository.dart';
import 'package:disalive/domain/repositories/sticker_pack_repository.dart';
import 'package:disalive/domain/repositories/stickers_repository.dart';
import 'package:disalive/domain/repositories/totp_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/repositories/user_stickers_pack_repository.dart';
import 'package:disalive/domain/repositories/ws_repository.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/adult_content_access_service.dart';
import 'package:disalive/domain/services/connections_oauth_bus.dart';
import 'package:disalive/domain/services/read_status_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/domain/services/ws_event_bus.dart';
import 'package:disalive/presentation/bloc/auth/auth_bloc.dart';
import 'package:disalive/presentation/bloc/session/session_bloc.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/features/chat/bloc/chat_bloc.dart';
import 'package:disalive/presentation/features/chat_server/bloc/chat_server_bloc.dart';
import 'package:disalive/presentation/features/complaints/bloc/complaint_bloc.dart';
import 'package:disalive/presentation/features/connections/bloc/connections_bloc.dart';
import 'package:disalive/presentation/features/appeals/bloc/appeal_bloc.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_chat_bloc.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_discovery_bloc.dart';
import 'package:disalive/presentation/features/bots/bloc/bot_install_bloc.dart';
import 'package:disalive/presentation/features/gifs/bloc/gif_bloc.dart';
import 'package:disalive/presentation/features/ice_event/bloc/ice_event_bloc.dart';
import 'package:disalive/presentation/features/invites/bloc/invites_bloc.dart';
import 'package:disalive/presentation/features/members/bloc/members_bloc.dart';
import 'package:disalive/presentation/features/media_stats/bloc/media_stats_bloc.dart';
import 'package:disalive/presentation/features/message/bloc/message_bloc.dart';
import 'package:disalive/presentation/features/profile/bloc/avatar_decorations_bloc.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_comments_bloc.dart';
import 'package:disalive/presentation/features/qr_login/bloc/qr_login_bloc.dart';
import 'package:disalive/presentation/features/reactions/bloc/preferred_reactions_bloc.dart';
import 'package:disalive/presentation/features/reactions/bloc/reaction_details_bloc.dart';
import 'package:disalive/presentation/features/register/bloc/register_bloc.dart';
import 'package:disalive/presentation/features/requests/bloc/requests_bloc.dart';
import 'package:disalive/presentation/features/role_members/bloc/role_members_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/server_list_cubit.dart';
import 'package:disalive/presentation/features/server_emoji_packs/bloc/server_emoji_packs_bloc.dart';
import 'package:disalive/presentation/features/server_events/bloc/server_events_bloc.dart';
import 'package:disalive/presentation/features/reset/bloc/reset_password_bloc.dart';
import 'package:disalive/presentation/features/stickers/bloc/stickers_pack_bloc.dart';
import 'package:disalive/presentation/features/verify/bloc/verify_code_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sl = GetIt.instance;

Future<void> setupDependencies() async {
  SharedPreferences sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton<SharedPreferences>(() => sharedPreferences);
  sl.registerLazySingleton<LocalChatStateRepository>(
    () => LocalChatStateRepository(sl<SharedPreferences>()),
  );

  sl.registerLazySingleton<SettingsRepository>(
    () => SettingsRepositoryImpl(sl()),
  );

  sl.registerLazySingleton<SecureStorageService>(() => SecureStorageService());

  sl.registerLazySingleton<HttpClientService>(
    () => HttpClientService(secureStorage: sl()),
  );
  sl.registerLazySingleton<ReadStatusService>(
    () => ReadStatusService(sl(), sl(), sl()),
  );

  sl.registerFactory(() => ThemeCubit(sl<SettingsRepository>()));

  // Repositories
  sl.registerLazySingleton<WsEventBus>(() => WsEventBus());
  sl.registerLazySingleton<WsRepository>(() => WsRepositoryImpl());
  sl.registerLazySingleton<ChatServerRepository>(
    () => ChatServerRepositoryImpl(sl(), sl()),
  );
  sl.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl());
  sl.registerLazySingleton<AccountDeletionRepository>(
    () => AccountDeletionRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<AvatarDecorationRepository>(
    () => AvatarDecorationRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<UserRepository>(() => UserRepositoryImpl());
  sl.registerLazySingleton<AdultContentAccessService>(
    () => AdultContentAccessService(sl<UserRepository>()),
  );
  sl.registerLazySingleton<SessionRepository>(() => SessionRepositoryImpl());
  sl.registerLazySingleton<ServerRepository>(() => ServerRepositoryImpl());
  sl.registerLazySingleton<ServerListRepository>(
    () => ServerListRepositoryImpl(sl()),
  );
  sl.registerLazySingleton<ServerEmojiPackRepository>(
    () => ServerEmojiPackRepositoryImpl(),
  );
  sl.registerLazySingleton<ChannelServerRepository>(
    () => ChannelServerRepositoryImpl(),
  );
  sl.registerLazySingleton<CategoryChannelRepository>(
    () => CategoryChannelRepositoryImpl(),
  );
  sl.registerLazySingleton<ChatRepository>(() => ChatRepositoryImpl());
  sl.registerLazySingleton<ComplaintRepository>(
    () => ComplaintRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<AppealRepository>(
    () => AppealRepositoryImpl(
      sl<HttpClientService>(),
      sl<SecureStorageService>(),
    ),
  );
  sl.registerLazySingleton<CallsRepository>(() => CallsRepositoryImpl());
  sl.registerLazySingleton<MediaStatsRepository>(
    () => MediaStatsRepositoryImpl(),
  );
  sl.registerLazySingleton<MediaFilterRepository>(
    () => MediaFilterRepositoryImpl(),
  );
  sl.registerLazySingleton<ProfileCommentsRepository>(
    () => ProfileCommentsRepositoryImpl(),
  );
  sl.registerLazySingleton<ProfileCommentLikesRepository>(
    () => ProfileCommentLikesRepositoryImpl(),
  );
  sl.registerLazySingleton<MessageRepository>(() => MessageRepositoryImpl());
  sl.registerLazySingleton<BotButtonRepository>(
    () => BotButtonRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<BotRepository>(
    () => BotRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<IceEventRepository>(
    () => IceEventRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<PollRepository>(() => PollRepositoryImpl(sl()));
  sl.registerLazySingleton<PollBloc>(() => PollBloc(sl(), sl(), sl(), sl()));
  sl.registerLazySingleton<MessagePinRepository>(
    () => MessagePinRepositoryImpl(),
  );
  sl.registerLazySingleton<PermissionRepository>(
    () => PermissionRepositoryImpl(),
  );
  sl.registerLazySingleton<RequestsRepository>(() => RequestsRepositoryImpl());
  sl.registerLazySingleton<InviteRepository>(() => InviteRepositoryImpl());
  sl.registerLazySingleton<RoleMemberRepository>(
    () => RoleMemberRepositoryImpl(),
  );
  sl.registerLazySingleton<MembersRepository>(() => MembersRepositoryImpl());
  sl.registerLazySingleton<FriendsRepository>(() => FriendsRepositoryImpl());
  sl.registerLazySingleton<EmailRepository>(() => EmailRepositoryImpl());
  sl.registerLazySingleton<TotpRepository>(() => TotpRepositoryImpl());
  sl.registerLazySingleton<GifsRepository>(() => GifsRepositoryImpl());
  sl.registerLazySingleton<StickerPackRepository>(
    () => StickerPackRepositoryImpl(),
  );
  sl.registerLazySingleton<ReactionsRepository>(
    () => ReactionsRepositoryImpl(),
  );
  sl.registerLazySingleton<PreferredReactionsRepository>(
    () => PreferredReactionsRepositoryImpl(),
  );
  sl.registerLazySingleton<PreferredEmojisRepository>(
    () => PreferredEmojisRepositoryImpl(),
  );
  sl.registerLazySingleton<UserStickersPackRepository>(
    () => UserStickersPackRepositoryImpl(),
  );
  sl.registerLazySingleton<StickersRepository>(() => StickersRepositoryImpl());
  sl.registerLazySingleton<AppUpdateRepository>(() => AppUpdateRepositoryImpl());
  sl.registerLazySingleton<ConnectionsOAuthBus>(() => ConnectionsOAuthBus());
  sl.registerLazySingleton<ConnectionsRepository>(
    () => ConnectionsRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<GuildTagRepository>(
    () => GuildTagRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<ServerEventRepository>(
    () => ServerEventRepositoryImpl(sl<HttpClientService>()),
  );
  sl.registerLazySingleton<QrLoginRepository>(
    () => QrLoginRepositoryImpl(sl<HttpClientService>()),
  );

  // BLoC
  sl.registerFactory<AuthBloc>(() => AuthBloc(sl(), sl()));
  sl.registerFactory<ProfileBloc>(() => ProfileBloc(sl(), sl(), sl()));
  sl.registerFactory<AvatarDecorationsBloc>(
    () => AvatarDecorationsBloc(sl<AvatarDecorationRepository>()),
  );
  sl.registerFactory<ProfileCommentsBloc>(
    () => ProfileCommentsBloc(sl(), sl()),
  );
  sl.registerFactory<ChatBloc>(() => ChatBloc(sl(), sl()));
  sl.registerFactory<ComplaintBloc>(
    () => ComplaintBloc(sl<ComplaintRepository>()),
  );
  sl.registerFactory<AppealBloc>(() => AppealBloc(sl<AppealRepository>()));
  sl.registerFactory<BotChatBloc>(() => BotChatBloc(sl<BotRepository>()));
  sl.registerFactory<BotDiscoveryBloc>(
    () => BotDiscoveryBloc(sl<BotRepository>()),
  );
  sl.registerFactory<BotInstallBloc>(() => BotInstallBloc(sl<BotRepository>()));
  sl.registerFactory<MessageBloc>(
    () => MessageBloc(sl(), sl(), sl(), sl(), sl<BotButtonRepository>()),
  );
  sl.registerFactory<ChatServerBloc>(() => ChatServerBloc(sl()));
  sl.registerFactory<RequestsBloc>(() => RequestsBloc(sl(), sl()));
  sl.registerFactory<MembersBloc>(() => MembersBloc(sl(), sl()));
  sl.registerFactory<InvitesBloc>(() => InvitesBloc(sl<InviteRepository>()));
  sl.registerFactory<MediaStatsBloc>(
    () => MediaStatsBloc(sl<MediaStatsRepository>()),
  );
  sl.registerFactoryParam<RoleMembersBloc, int, EntityType>(
    (entityId, entityType) => RoleMembersBloc(
      sl<RoleMemberRepository>(),
      sl<WsEventBus>(),
      entityId: entityId,
      entityType: entityType,
    ),
  );
  sl.registerFactory(
    () => ServersBloc(sl<ServerRepository>(), sl<WsEventBus>()),
  );
  sl.registerFactory<ServerListCubit>(() => ServerListCubit(sl()));
  sl.registerFactory<ServerEmojiPacksBloc>(
    () => ServerEmojiPacksBloc(sl<ServerEmojiPackRepository>()),
  );
  sl.registerFactory<ServerEventsBloc>(
    () => ServerEventsBloc(
      sl<ServerEventRepository>(),
      sharedPreferences: sl<SharedPreferences>(),
    ),
  );
  sl.registerFactory<SessionBloc>(
    () => SessionBloc(sl(), sl(), sl(), sl(), sl()),
  );
  sl.registerFactory<RegisterBloc>(() => RegisterBloc(sl(), sl()));
  sl.registerFactory<VerifyCodeBloc>(() => VerifyCodeBloc(sl(), sl()));
  sl.registerFactory<ResetPasswordBloc>(() => ResetPasswordBloc(sl(), sl()));
  sl.registerFactory<GifBloc>(() => GifBloc(sl()));
  sl.registerFactory<StickersPackBloc>(
    () => StickersPackBloc(sl(), sl(), sl()),
  );
  sl.registerLazySingleton<PreferredReactionsBloc>(
    () => PreferredReactionsBloc(sl<PreferredReactionsRepositoryImpl>()),
  );
  sl.registerFactory<ReactionDetailsBloc>(
    () => ReactionDetailsBloc(sl<ReactionsRepository>()),
  );
  sl.registerFactory<IceEventBloc>(
    () => IceEventBloc(sl<IceEventRepository>(), sl<WsEventBus>()),
  );
  sl.registerFactory<ConnectionsBloc>(
    () => ConnectionsBloc(
      sl<ConnectionsRepository>(),
      oauthBus: sl<ConnectionsOAuthBus>(),
    ),
  );
  sl.registerFactory<QrLoginBloc>(
    () => QrLoginBloc(sl<QrLoginRepository>()),
  );
}
