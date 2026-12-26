import 'package:bloc/bloc.dart';
import 'package:disalive/domain/models/qr_login.dart';
import 'package:disalive/domain/repositories/qr_login_repository.dart';
import 'package:equatable/equatable.dart';

part 'qr_login_event.dart';
part 'qr_login_state.dart';

class QrLoginBloc extends Bloc<QrLoginEvent, QrLoginState> {
  QrLoginBloc(this._repository) : super(const QrLoginState()) {
    on<QrCodeDetected>(_onDetected);
    on<ConfirmQrLogin>(_onConfirm);
    on<CancelQrLogin>(_onCancel);
    on<ResetQrScanner>(_onReset);
  }

  final QrLoginRepository _repository;

  Future<void> _onDetected(
    QrCodeDetected event,
    Emitter<QrLoginState> emit,
  ) async {
    if (state.status != QrLoginStatus.scanning) return;

    final token = QrLoginUriParser.extractToken(event.rawValue);
    if (token == null) {
      emit(
        state.copyWith(
          status: QrLoginStatus.invalidQr,
          errorMessage: 'Это не QR-код для входа в Disalive',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: QrLoginStatus.loadingScan,
        token: token,
        clearScanResult: true,
        clearErrorMessage: true,
      ),
    );

    final result = await _repository.scan(token);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: QrLoginStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (scanResult) {
        emit(
          state.copyWith(
            status: QrLoginStatus.awaitingConfirmation,
            token: scanResult.token.isNotEmpty ? scanResult.token : token,
            scanResult: scanResult,
            clearErrorMessage: true,
          ),
        );
      },
    );
  }

  Future<void> _onConfirm(
    ConfirmQrLogin event,
    Emitter<QrLoginState> emit,
  ) async {
    final token = state.token;
    if (token == null || token.isEmpty || state.isBusy) return;

    emit(
      state.copyWith(
        status: QrLoginStatus.confirming,
        clearErrorMessage: true,
      ),
    );

    final result = await _repository.confirm(token);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            status: QrLoginStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (_) {
        emit(
          state.copyWith(
            status: QrLoginStatus.confirmed,
            clearErrorMessage: true,
          ),
        );
      },
    );
  }

  Future<void> _onCancel(
    CancelQrLogin event,
    Emitter<QrLoginState> emit,
  ) async {
    final token = state.token;
    if (token == null || token.isEmpty) {
      emit(
        state.copyWith(
          status: QrLoginStatus.cancelled,
          clearToken: true,
          clearScanResult: true,
          clearErrorMessage: true,
        ),
      );
      return;
    }

    if (event.silent) {
      emit(
        state.copyWith(
          status: QrLoginStatus.cancelled,
          clearToken: true,
          clearScanResult: true,
          clearErrorMessage: true,
        ),
      );
      // Fire-and-forget cancellation so web page does not stay pending.
      // ignore: unawaited_futures
      _repository.cancel(token);
      return;
    }

    emit(
      state.copyWith(
        status: QrLoginStatus.cancelling,
        clearErrorMessage: true,
      ),
    );

    await _repository.cancel(token);
    emit(
      state.copyWith(
        status: QrLoginStatus.cancelled,
        clearToken: true,
        clearScanResult: true,
        clearErrorMessage: true,
      ),
    );
  }

  void _onReset(
    ResetQrScanner event,
    Emitter<QrLoginState> emit,
  ) {
    emit(const QrLoginState(status: QrLoginStatus.scanning));
  }
}
