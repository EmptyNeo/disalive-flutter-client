import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class UserConnection extends Equatable {
  const UserConnection({
    required this.id,
    required this.userId,
    required this.platform,
    this.platformLabel,
    this.externalId,
    this.handle,
    this.displayName,
    this.profileUrl,
    this.showOnProfile = true,
    this.isVerified = false,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final int userId;
  final String platform;
  final String? platformLabel;
  final String? externalId;
  final String? handle;
  final String? displayName;
  final String? profileUrl;
  final bool showOnProfile;
  final bool isVerified;
  final String? createdAt;
  final String? updatedAt;

  ConnectionPlatform get platformType => ConnectionPlatform.fromString(platform);

  String get effectivePlatformLabel {
    final raw = platformLabel?.trim();
    if (raw != null && raw.isNotEmpty) return raw;
    return platformType.label;
  }

  String get effectiveName {
    final display = displayName?.trim();
    if (display != null && display.isNotEmpty) return display;
    final h = handle?.trim();
    if (h != null && h.isNotEmpty) return h;
    return effectivePlatformLabel;
  }

  bool get hasProfileUrl {
    final url = profileUrl?.trim();
    return url != null && url.isNotEmpty;
  }

  static bool _parseBool(dynamic value, {required bool fallback}) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == '1' || normalized == 'true' || normalized == 'yes') {
        return true;
      }
      if (normalized == '0' || normalized == 'false' || normalized == 'no') {
        return false;
      }
    }
    return DataParser.parseBool(value) ?? fallback;
  }

  static String? _parseNullableString(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  factory UserConnection.fromMap(Map<String, dynamic> map) {
    final rawPlatform = (map['platform'] ?? '').toString().trim().toLowerCase();
    return UserConnection(
      id: DataParser.parseInt(map['id']) ?? 0,
      userId: DataParser.parseInt(map['userId'] ?? map['user_id']) ?? 0,
      platform: rawPlatform,
      platformLabel: _parseNullableString(
        map['platformLabel'] ?? map['platform_label'],
      ),
      externalId: _parseNullableString(map['externalId'] ?? map['external_id']),
      handle: _parseNullableString(map['handle']),
      displayName: _parseNullableString(
        map['displayName'] ?? map['display_name'],
      ),
      profileUrl: _parseNullableString(map['profileUrl'] ?? map['profile_url']),
      showOnProfile: _parseBool(
        map['showOnProfile'] ?? map['show_on_profile'],
        fallback: true,
      ),
      isVerified: _parseBool(
        map['isVerified'] ?? map['is_verified'],
        fallback: false,
      ),
      createdAt: _parseNullableString(map['createdAt'] ?? map['created_at']),
      updatedAt: _parseNullableString(map['updatedAt'] ?? map['updated_at']),
    );
  }

  UserConnection copyWith({
    int? id,
    int? userId,
    String? platform,
    String? platformLabel,
    String? externalId,
    String? handle,
    String? displayName,
    String? profileUrl,
    bool? showOnProfile,
    bool? isVerified,
    String? createdAt,
    String? updatedAt,
  }) {
    return UserConnection(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      platform: platform ?? this.platform,
      platformLabel: platformLabel ?? this.platformLabel,
      externalId: externalId ?? this.externalId,
      handle: handle ?? this.handle,
      displayName: displayName ?? this.displayName,
      profileUrl: profileUrl ?? this.profileUrl,
      showOnProfile: showOnProfile ?? this.showOnProfile,
      isVerified: isVerified ?? this.isVerified,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    platform,
    platformLabel,
    externalId,
    handle,
    displayName,
    profileUrl,
    showOnProfile,
    isVerified,
    createdAt,
    updatedAt,
  ];
}
