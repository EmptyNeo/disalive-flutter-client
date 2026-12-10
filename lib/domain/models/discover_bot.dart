import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/bot_category.dart';
import 'package:disalive/domain/enums/user_status.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class DiscoverBot extends Equatable {
  final int id;
  final int userId;
  final String username;
  final String name;
  final String? avatar;
  final String? banner;
  final String? bannerColor;
  final String? badgeMainColor;
  final String? badgeAdditionalColor;
  final UserStatus? status;
  final String? description;
  final BotCategory category;
  final String? createdAt;
  final int serverCount;

  const DiscoverBot({
    required this.id,
    required this.userId,
    required this.username,
    required this.name,
    this.avatar,
    this.banner,
    this.bannerColor,
    this.badgeMainColor,
    this.badgeAdditionalColor,
    this.status,
    this.description,
    this.category = BotCategory.utilities,
    this.createdAt,
    this.serverCount = 0,
  });

  factory DiscoverBot.fromMap(Map<String, dynamic> map) {
    final rawStatus = map['status']?.toString();
    return DiscoverBot(
      id: DataParser.parseInt(map['id']) ?? 0,
      userId: DataParser.parseInt(map['userId'] ?? map['user_id']) ?? 0,
      username: (map['username'] ?? '').toString(),
      name: (map['name'] ?? map['displayName'] ?? '').toString(),
      avatar: map['avatar']?.toString(),
      banner: map['banner']?.toString(),
      bannerColor: map['bannerColor']?.toString(),
      badgeMainColor: map['badgeMainColor']?.toString(),
      badgeAdditionalColor: map['badgeAdditionalColor']?.toString(),
      status: rawStatus != null && rawStatus.isNotEmpty
          ? UserStatus.fromString(rawStatus)
          : null,
      description: map['description']?.toString(),
      category: BotCategory.fromString(map['category']?.toString()),
      createdAt: map['createdAt']?.toString(),
      serverCount: DataParser.parseInt(map['serverCount']) ?? 0,
    );
  }

  bool get isOnline =>
      status != null &&
      status != UserStatus.offline &&
      status != UserStatus.invisible;

  String? get avatarUrl {
    final path = avatar?.trim();
    if (path == null || path.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(path);
    return resolved.isEmpty ? null : resolved;
  }

  String? get bannerUrl {
    final path = banner?.trim();
    if (path == null || path.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(path);
    return resolved.isEmpty ? null : resolved;
  }

  String get displayName => name.trim().isNotEmpty ? name.trim() : username;

  UserModel toInitialUser() => UserModel(
    id: userId > 0 ? userId : null,
    username: username,
    displayName: displayName,
    pathImage: avatar,
    pathBanner: banner,
    bannerColor: bannerColor,
    bageMainColor: badgeMainColor,
    bageAdditionalColor: badgeAdditionalColor,
    status: status,
    aboutMe: description,
    isBot: true,
  );

  DiscoverBot copyWith({int? serverCount}) => DiscoverBot(
    id: id,
    userId: userId,
    username: username,
    name: name,
    avatar: avatar,
    banner: banner,
    bannerColor: bannerColor,
    badgeMainColor: badgeMainColor,
    badgeAdditionalColor: badgeAdditionalColor,
    status: status,
    description: description,
    category: category,
    createdAt: createdAt,
    serverCount: serverCount ?? this.serverCount,
  );

  @override
  List<Object?> get props => [
    id,
    userId,
    username,
    name,
    avatar,
    banner,
    bannerColor,
    badgeMainColor,
    badgeAdditionalColor,
    status,
    description,
    category,
    createdAt,
    serverCount,
  ];
}
