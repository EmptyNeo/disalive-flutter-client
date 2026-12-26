part of 'qr_login_bloc.dart';

abstract class QrLoginEvent extends Equatable {
  const QrLoginEvent();

  @override
  List<Object?> get props => [];
}

class QrCodeDetected extends QrLoginEvent {
  const QrCodeDetected(this.rawValue);

  final String rawValue;

  @override
  List<Object?> get props => [rawValue];
}

class ConfirmQrLogin extends QrLoginEvent {
  const ConfirmQrLogin();
}

class CancelQrLogin extends QrLoginEvent {
  const CancelQrLogin({this.silent = false});

  final bool silent;

  @override
  List<Object?> get props => [silent];
}

class ResetQrScanner extends QrLoginEvent {
  const ResetQrScanner();
}
