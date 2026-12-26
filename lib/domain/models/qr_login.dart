import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class QrLoginUriParser {
  const QrLoginUriParser._();

  static final RegExp _tokenRegex = RegExp(r'^[a-fA-F0-9]{64}$');

  /// Extracts a valid 64-char hex token from a Disalive QR login payload,
  /// e.g. `disalive://qr-login?token=<64-hex>`.
  /// Returns `null` if the QR code is not a valid Disalive QR login code.
  static String? extractToken(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();
    final isDisaliveQrUri = scheme == 'disalive' && host == 'qr-login';
    if (!isDisaliveQrUri) return null;

    final token = uri.queryParameters['token']?.trim();
    if (token == null || !_tokenRegex.hasMatch(token)) return null;

    return token.toLowerCase();
  }
}

class QrLoginDevice extends Equatable {
  const QrLoginDevice({
    this.label,
    this.browser,
    this.os,
    this.deviceType,
    this.ip,
  });

  final String? label;
  final String? browser;
  final String? os;
  final String? deviceType;
  final String? ip;

  String get effectiveLabel {
    final direct = label?.trim();
    if (direct != null && direct.isNotEmpty) return direct;
    final parts = [
      browser?.trim(),
      os?.trim(),
    ].where((p) => p != null && p.isNotEmpty).cast<String>().toList();
    if (parts.isNotEmpty) return parts.join(' · ');
    return 'Неизвестное устройство';
  }

  factory QrLoginDevice.fromMap(Map<String, dynamic> map) {
    String? opt(dynamic v) {
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty ? null : s;
    }

    return QrLoginDevice(
      label: opt(map['label']),
      browser: opt(map['browser']),
      os: opt(map['os']),
      deviceType: opt(map['deviceType']),
      ip: opt(map['ip']),
    );
  }

  @override
  List<Object?> get props => [label, browser, os, deviceType, ip];
}

class QrLoginScanResult extends Equatable {
  const QrLoginScanResult({
    required this.token,
    required this.status,
    required this.expiresIn,
    required this.device,
  });

  final String token;
  final String status;
  final int expiresIn;
  final QrLoginDevice device;

  factory QrLoginScanResult.fromMap(Map<String, dynamic> map) {
    final rawDevice = map['device'];
    final device = rawDevice is Map
        ? QrLoginDevice.fromMap(Map<String, dynamic>.from(rawDevice))
        : const QrLoginDevice();

    return QrLoginScanResult(
      token: map['token']?.toString() ?? '',
      status: map['status']?.toString() ?? 'scanned',
      expiresIn: DataParser.parseInt(map['expiresIn']) ?? 60,
      device: device,
    );
  }

  @override
  List<Object?> get props => [token, status, expiresIn, device];
}
