import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/chat_type.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:equatable/equatable.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'dart:math' as math;
import 'package:disalive/domain/models/entity_ban.dart';

class Chat extends Equatable {
  final EntityBan? ban;
  final bool hasBanInfo;
  final int id;
  final int? fkCreator;
  final int? roleId;
  final int? idLastMessage;
  final int? newMessagesCount;
  final int? memberCount;
  final String name;
  final String? pathImage;
  final ChatType? type;
  final String? lastActionTime;
  final String? lastMessageTime;
  final String? lastMessageText;
  FormattedMessage get formattedLastMessage =>
      MessageFormatting.parse(lastMessageText ?? '');
  String get lastMessagePreview =>
      MessageFormatting.plainText(lastMessageText ?? '', hideSpoilers: true);
  final int? lastMessageUserId;
  final bool? isBlocked;
  final bool? isCreator;
  final bool? isPersonal;
  final bool? isSoloChat;
  final int? idCreator;
  final Member? member;
  final RoleMember? role;
  final UserModel? user;

  final List<Member>? members;

  const Chat({
    this.ban,
    this.hasBanInfo = false,
    required this.id,
    this.fkCreator,
    this.roleId,
    this.idLastMessage,
    this.newMessagesCount,
    this.memberCount,
    required this.name,
    this.pathImage,
    this.type,
    this.lastActionTime,
    this.lastMessageTime,
    this.lastMessageText,
    this.lastMessageUserId,
    this.isBlocked,
    this.isCreator,
    this.isPersonal,
    this.isSoloChat,
    this.idCreator,
    this.member,
    this.role,
    this.user,
    this.members,
  });

  factory Chat.fromMap(Map<String, dynamic> map) {
    List<Member>? parsedMembers;
    if (map['members'] is List) {
      parsedMembers = (map['members'] as List)
          .map((e) => Member.fromMap(e as Map<String, dynamic>))
          .toList();
    }

    return Chat(
      ban: map['ban'] is Map ? EntityBan.fromMap(map['ban'] as Map) : null,
      hasBanInfo: map.containsKey('ban'),
      id: map['chatId'],
      fkCreator: map['fkCreator'],
      roleId: map['roleId'],
      idLastMessage: map['idLastMessage'],
      newMessagesCount: map['newMessagesCount'],
      memberCount: map['memberCount'],
      name: map['name'] ?? '',
      pathImage: map['pathImage'],
      type: map['type'] != null
          ? ChatType.fromString(map['type'] as String)
          : null,
      lastActionTime: map['lastActionTime'],
      lastMessageTime: map['lastMessageTime'],
      lastMessageText: map['lastMessageText'],
      lastMessageUserId: map['lastMessageUserId'],
      isBlocked: map['isBlocked'],
      isCreator: map['isCreator'],
      isPersonal: map['isPersonal'],
      isSoloChat: map['isSoloChat'],
      idCreator: map['idCreator'],
      member: map['member'] != null
          ? Member.fromMap(map['member'] as Map<String, dynamic>)
          : null,
      role: map['role'] != null
          ? RoleMember.fromMap(map['role'] as Map<String, dynamic>)
          : null,
      user: map['user'] != null
          ? UserModel.fromMap(map['user'] as Map<String, dynamic>)
          : null,
      members: parsedMembers,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (hasBanInfo || ban != null) 'ban': ban?.toMap(),
      'chatId': id,
      if (fkCreator != null) 'fkCreator': fkCreator,
      if (roleId != null) 'roleId': roleId,
      if (idLastMessage != null) 'idLastMessage': idLastMessage,
      if (newMessagesCount != null) 'newMessagesCount': newMessagesCount,
      if (memberCount != null) 'memberCount': memberCount,
      'name': name,
      if (pathImage != null) 'pathImage': pathImage,
      if (type != null) 'type': type?.value,
      if (lastActionTime != null) 'lastActionTime': lastActionTime,
      if (lastMessageTime != null) 'lastMessageTime': lastMessageTime,
      if (lastMessageText != null) 'lastMessageText': lastMessageText,
      if (lastMessageUserId != null) 'lastMessageUserId': lastMessageUserId,
      if (isBlocked != null) 'isBlocked': isBlocked,
      if (isCreator != null) 'isCreator': isCreator,
      if (isPersonal != null) 'isPersonal': isPersonal,
      if (isSoloChat != null) 'isSoloChat': isSoloChat,
      if (idCreator != null) 'idCreator': idCreator,
      if (member != null) 'member': member?.toMap(),
      if (role != null) 'role': role?.toMap(),
      if (user != null) 'user': user?.toMap(),
      if (members != null)
        'members': members
            ?.map(
              (m) => {
                'userId': m.fkUser,
                'lastIdReadMessage': m.lastIdReadMessage ?? 0,
              },
            )
            .toList(),
    };
  }

  Chat copyWith({
    EntityBan? ban,
    bool clearBan = false,
    bool? hasBanInfo,
    int? chatId,
    int? fkCreator,
    int? roleId,
    int? idLastMessage,
    bool clearIdLastMessage = false,
    int? newMessagesCount,
    int? memberCount,
    String? name,
    String? pathImage,
    ChatType? type,
    String? lastActionTime,
    String? lastMessageTime,
    String? lastMessageText,
    bool clearLastMessageText = false,
    int? lastMessageUserId,
    bool clearLastMessageUserId = false,
    bool? isBlocked,
    bool? isCreator,
    bool? isPersonal,
    bool? isSoloChat,
    int? idCreator,
    Member? member,
    RoleMember? role,
    UserModel? user,
    List<Member>? members,
  }) {
    return Chat(
      ban: clearBan ? null : ban ?? this.ban,
      hasBanInfo: hasBanInfo ?? (clearBan || ban != null || this.hasBanInfo),
      id: chatId ?? id,
      fkCreator: fkCreator ?? this.fkCreator,
      roleId: roleId ?? this.roleId,
      idLastMessage: clearIdLastMessage
          ? null
          : (idLastMessage ?? this.idLastMessage),
      newMessagesCount: newMessagesCount ?? this.newMessagesCount,
      memberCount: memberCount ?? this.memberCount,
      name: name ?? this.name,
      pathImage: pathImage ?? this.pathImage,
      type: type ?? this.type,
      lastActionTime: lastActionTime ?? this.lastActionTime,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      lastMessageText: clearLastMessageText
          ? null
          : (lastMessageText ?? this.lastMessageText),
      lastMessageUserId: clearLastMessageUserId
          ? null
          : (lastMessageUserId ?? this.lastMessageUserId),
      isBlocked: isBlocked ?? this.isBlocked,
      isCreator: isCreator ?? this.isCreator,
      isPersonal: isPersonal ?? this.isPersonal,
      isSoloChat: isSoloChat ?? this.isSoloChat,
      idCreator: idCreator ?? this.idCreator,
      member: member ?? this.member,
      role: role ?? this.role,
      user: user ?? this.user,
      members: members ?? this.members,
    );
  }

  bool get hasUnreadMessages => unreadCount > 0;

  bool get isPersonalChat => !isService && (isPersonal ?? false);

  bool get isGroup =>
      !isService && !(isPersonal ?? false) && !(isSoloChat ?? false);

  bool get isService => type == ChatType.service;

  bool get isSolo => isSoloChat ?? false;

  bool get isOwner => isCreator ?? false;

  bool get isChatBlocked => isBlocked ?? false;

  bool get isAnyBlocked => user?.isAnyBlocked ?? false;

  String get urlAvatar => Domain.transformUrl(pathImage);

  int get unreadCount {
    if (newMessagesCount != null) {
      return math.max(0, newMessagesCount!);
    }

    return math.max(0, (idLastMessage ?? 0) - (member?.lastIdReadMessage ?? 0));
  }

  Map<int, int> get membersReadStatus => {
    for (final m in members ?? [])
      if (m.fkUser != null && m.lastIdReadMessage != null)
        m.fkUser!: m.lastIdReadMessage!,
  };

  @override
  List<Object?> get props => [
    ban,
    hasBanInfo,
    id,
    fkCreator,
    roleId,
    idLastMessage,
    newMessagesCount,
    memberCount,
    name,
    pathImage,
    type,
    lastActionTime,
    lastMessageTime,
    lastMessageText,
    lastMessageUserId,
    isBlocked,
    isCreator,
    isPersonal,
    isSoloChat,
    idCreator,
    member,
    role,
    user,
    members,
  ];
}
