import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class BoostyVerificationResult extends Equatable {
  final bool subscribed;
  final bool badgeGranted;
  final bool decorationGranted;
  final bool alreadyHad;
  final int? decorationId;
  final String? maskedEmail;
  final String? message;

  const BoostyVerificationResult({
    required this.subscribed,
    this.badgeGranted = false,
    this.decorationGranted = false,
    this.alreadyHad = false,
    this.decorationId,
    this.maskedEmail,
    this.message,
  });

  factory BoostyVerificationResult.fromMap(Map<String, dynamic> map) {
    final rawMessage = map['message']?.toString().trim();
    final rawMaskedEmail = map['maskedEmail']?.toString().trim();
    return BoostyVerificationResult(
      subscribed: DataParser.parseBool(map['subscribed']) ?? false,
      badgeGranted: DataParser.parseBool(map['badgeGranted']) ?? false,
      decorationGranted: DataParser.parseBool(map['decorationGranted']) ?? false,
      alreadyHad: DataParser.parseBool(map['alreadyHad']) ?? false,
      decorationId: DataParser.parseInt(map['decorationId']),
      maskedEmail: rawMaskedEmail != null && rawMaskedEmail.isNotEmpty
          ? rawMaskedEmail
          : null,
      message: rawMessage != null && rawMessage.isNotEmpty ? rawMessage : null,
    );
  }

  @override
  List<Object?> get props => [
    subscribed,
    badgeGranted,
    decorationGranted,
    alreadyHad,
    decorationId,
    maskedEmail,
    message,
  ];
}
