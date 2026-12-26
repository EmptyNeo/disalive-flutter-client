import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class ConnectionPlatformInfo extends Equatable {
  const ConnectionPlatformInfo({
    required this.platform,
    required this.label,
    required this.authType,
    required this.configured,
  });

  final String platform;
  final String label;
  final String authType;
  final bool configured;

  ConnectionPlatform get platformType => ConnectionPlatform.fromString(platform);

  String get effectiveLabel =>
      label.trim().isNotEmpty ? label.trim() : platformType.label;

  factory ConnectionPlatformInfo.fromMap(Map<String, dynamic> map) {
    final rawPlatform = (map['platform'] ?? '').toString().trim().toLowerCase();
    final type = ConnectionPlatform.fromString(rawPlatform);
    final rawLabel = (map['label'] ?? '').toString().trim();
    final rawConfigured = map['configured'];
    bool configured = false;
    if (rawConfigured is bool) {
      configured = rawConfigured;
    } else if (rawConfigured is num) {
      configured = rawConfigured != 0;
    } else if (rawConfigured is String) {
      final norm = rawConfigured.trim().toLowerCase();
      configured = norm == '1' || norm == 'true' || norm == 'yes';
    } else {
      configured = DataParser.parseBool(rawConfigured) ?? false;
    }
    return ConnectionPlatformInfo(
      platform: rawPlatform,
      label: rawLabel.isNotEmpty ? rawLabel : type.label,
      authType: (map['authType'] ?? map['auth_type'] ?? 'oauth2')
          .toString()
          .trim(),
      configured: configured,
    );
  }

  @override
  List<Object?> get props => [platform, label, authType, configured];
}

class ConnectionAuthorizeResult extends Equatable {
  const ConnectionAuthorizeResult({
    required this.authorizeUrl,
    this.state,
    required this.platform,
    this.authType,
  });

  final String authorizeUrl;
  final String? state;
  final String platform;
  final String? authType;

  factory ConnectionAuthorizeResult.fromMap(Map<String, dynamic> map) {
    return ConnectionAuthorizeResult(
      authorizeUrl: (map['authorizeUrl'] ?? map['authorize_url'] ?? '')
          .toString()
          .trim(),
      state: map['state']?.toString().trim(),
      platform: (map['platform'] ?? '').toString().trim().toLowerCase(),
      authType: (map['authType'] ?? map['auth_type'])?.toString().trim(),
    );
  }

  @override
  List<Object?> get props => [authorizeUrl, state, platform, authType];
}
