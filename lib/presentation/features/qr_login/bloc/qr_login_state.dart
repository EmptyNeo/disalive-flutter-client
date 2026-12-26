part of 'qr_login_bloc.dart';

enum QrLoginStatus {
  scanning,
  invalidQr,
  loadingScan,
  awaitingConfirmation,
  confirming,
  confirmed,
  cancelling,
  cancelled,
  failure,
}

class QrLoginState extends Equatable {
  const QrLoginState({
    this.status = QrLoginStatus.scanning,
    this.token,
    this.scanResult,
    this.errorMessage,
  });

  final QrLoginStatus status;
  final String? token;
  final QrLoginScanResult? scanResult;
  final String? errorMessage;

  bool get isBusy =>
      status == QrLoginStatus.loadingScan ||
      status == QrLoginStatus.confirming ||
      status == QrLoginStatus.cancelling;

  QrLoginState copyWith({
    QrLoginStatus? status,
    String? token,
    bool clearToken = false,
    QrLoginScanResult? scanResult,
    bool clearScanResult = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return QrLoginState(
      status: status ?? this.status,
      token: clearToken ? null : (token ?? this.token),
      scanResult: clearScanResult ? null : (scanResult ?? this.scanResult),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, token, scanResult, errorMessage];
}
