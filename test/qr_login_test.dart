import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:disalive/data/repositories/qr_login_repository_impl.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/qr_login.dart';
import 'package:disalive/domain/repositories/qr_login_repository.dart';
import 'package:disalive/domain/services/http_client_service.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/presentation/features/qr_login/bloc/qr_login_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeSecureStorage extends SecureStorageService {
  @override
  Future<String?> getKeySession() async => 'test_session_key';
}

class _StubQrLoginRepository implements QrLoginRepository {
  final List<String> calls = [];
  Either<Failure, QrLoginScanResult> scanResult = const Right(
    QrLoginScanResult(
      token: _validToken,
      status: 'scanned',
      expiresIn: 60,
      device: QrLoginDevice(
        label: 'Chrome · Windows',
        browser: 'Chrome',
        os: 'Windows',
        deviceType: 'desktop',
        ip: '1.2.3.4',
      ),
    ),
  );
  Either<Failure, bool> confirmResult = const Right(true);
  Either<Failure, bool> cancelResult = const Right(true);

  @override
  Future<Either<Failure, QrLoginScanResult>> scan(String token) async {
    calls.add('scan:$token');
    return scanResult;
  }

  @override
  Future<Either<Failure, bool>> confirm(String token) async {
    calls.add('confirm:$token');
    return confirmResult;
  }

  @override
  Future<Either<Failure, bool>> cancel(String token) async {
    calls.add('cancel:$token');
    return cancelResult;
  }
}

const String _validToken =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

void main() {
  group('QrLoginUriParser', () {
    test('extracts valid 64-char hex token from disalive://qr-login', () {
      final token = QrLoginUriParser.extractToken(
        'disalive://qr-login?token=${_validToken.toUpperCase()}',
      );
      expect(token, _validToken);
    });

    test('rejects non-Disalive QR codes and malformed tokens', () {
      expect(
        QrLoginUriParser.extractToken('https://example.com?token=$_validToken'),
        isNull,
      );
      expect(
        QrLoginUriParser.extractToken('disalive://profiles/neo'),
        isNull,
      );
      expect(
        QrLoginUriParser.extractToken('disalive://qr-login?token=short123'),
        isNull,
      );
      expect(
        QrLoginUriParser.extractToken(
          'disalive://qr-login?token=${'z' * 64}',
        ),
        isNull,
      );
      expect(QrLoginUriParser.extractToken('random text'), isNull);
    });
  });

  group('QrLoginRepositoryImpl', () {
    test('calls auth/qr.php for scan, confirm, cancel and handles errors', () async {
      final recorded = <Map<String, String>>[];
      var failScanWith410 = false;

      http.Response jsonResponse(Map<String, dynamic> body, [int status = 200]) {
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      final client = MockClient((request) async {
        expect(request.url.path, '/v1/auth/qr.php');
        final fields = Map<String, String>.from(request.bodyFields);
        recorded.add(fields);
        expect(fields['keySession'], 'test_session_key');

        switch (fields['action']) {
          case 'scan':
            if (failScanWith410) {
              return jsonResponse(
                {'success': false, 'error': 'QR-код истёк'},
                410,
              );
            }
            return jsonResponse({
              'success': true,
              'data': {
                'token': _validToken,
                'status': 'scanned',
                'expiresIn': 60,
                'device': {
                  'label': 'Chrome · Windows',
                  'browser': 'Chrome',
                  'os': 'Windows',
                  'deviceType': 'desktop',
                  'ip': '1.2.3.4',
                },
              },
            });
          case 'confirm':
            return jsonResponse({
              'success': true,
              'data': {'confirmed': true, 'status': 'confirmed'},
            });
          case 'cancel':
            return jsonResponse({
              'success': true,
              'data': {'cancelled': true, 'status': 'cancelled'},
            });
        }
        return jsonResponse({'success': false}, 400);
      });

      final httpClient = HttpClientService(
        client: client,
        secureStorage: _FakeSecureStorage(),
      );
      addTearDown(httpClient.dispose);
      final repo = QrLoginRepositoryImpl(httpClient);

      final scan = (await repo.scan(_validToken))
          .getOrElse(() => throw StateError('expected right'));
      expect(scan.token, _validToken);
      expect(scan.device.effectiveLabel, 'Chrome · Windows');
      expect(scan.device.ip, '1.2.3.4');

      final confirm = (await repo.confirm(_validToken))
          .getOrElse(() => throw StateError('expected right'));
      expect(confirm, isTrue);

      final cancel = (await repo.cancel(_validToken))
          .getOrElse(() => throw StateError('expected right'));
      expect(cancel, isTrue);

      failScanWith410 = true;
      final expired = await repo.scan(_validToken);
      expect(expired.isLeft(), isTrue);
      expect(
        expired.fold((l) => l.message, (_) => ''),
        'QR-код истёк',
      );
      expect(recorded.map((e) => e['action']).toList(), [
        'scan',
        'confirm',
        'cancel',
        'scan',
      ]);
    });
  });

  group('QrLoginBloc', () {
    test('handles invalid QR, reset, scan->confirm and silent cancel', () async {
      final repo = _StubQrLoginRepository();
      final bloc = QrLoginBloc(repo);
      addTearDown(bloc.close);

      bloc.add(const QrCodeDetected('https://google.com'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, QrLoginStatus.invalidQr);
      expect(repo.calls, isEmpty);

      bloc.add(const ResetQrScanner());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state.status, QrLoginStatus.scanning);

      bloc.add(const QrCodeDetected('disalive://qr-login?token=$_validToken'));
      // Duplicate detection while loading must be ignored
      bloc.add(const QrCodeDetected('disalive://qr-login?token=$_validToken'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, QrLoginStatus.awaitingConfirmation);
      expect(bloc.state.scanResult?.device.effectiveLabel, 'Chrome · Windows');
      expect(repo.calls, ['scan:$_validToken']);

      // Silent cancel (e.g., Back button on confirmation sheet)
      bloc.add(const CancelQrLogin(silent: true));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, QrLoginStatus.cancelled);
      expect(repo.calls, ['scan:$_validToken', 'cancel:$_validToken']);

      // Reset, scan again, and confirm
      bloc.add(const ResetQrScanner());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      bloc.add(const QrCodeDetected('disalive://qr-login?token=$_validToken'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const ConfirmQrLogin());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, QrLoginStatus.confirmed);
      expect(repo.calls.last, 'confirm:$_validToken');
    });
  });
}
