import 'package:equatable/equatable.dart';

class EntityBan extends Equatable {
  const EntityBan({this.reason, this.expiresAt});
  final String? reason;
  final String? expiresAt;

  factory EntityBan.fromMap(Map data) => EntityBan(
    reason: data['reason'] as String?,
    expiresAt: data['expiresAt'] as String?,
  );

  bool get isActive {
    final expiry = DateTime.tryParse(expiresAt ?? '');
    return expiry == null || expiry.isAfter(DateTime.now());
  }

  Map<String, dynamic> toMap() => {'reason': reason, 'expiresAt': expiresAt};

  @override
  List<Object?> get props => [reason, expiresAt];
}
