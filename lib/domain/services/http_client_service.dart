import 'dart:async';
import 'dart:convert';
import 'package:dartz/dartz.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/api_type.dart';
import 'package:disalive/domain/services/secure_storage_service.dart';
import 'package:disalive/domain/services/user_agent_client.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:mime/mime.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:flutter/foundation.dart'; // Для kIsWeb, если нужно

class HttpClientService {
  final http.Client _client;
  final SecureStorageService _secureStorage;
  final StreamController<String> _accountInvalidatedController =
      StreamController<String>.broadcast();

  /// Emits an error message when any authenticated request receives HTTP 403
  /// with `ACCOUNT_DELETED` or `ACCOUNT_PENDING_DELETION`.
  Stream<String> get accountInvalidatedStream =>
      _accountInvalidatedController.stream;

  HttpClientService({
    http.Client? client,
    required SecureStorageService secureStorage,
  }) : _client =
           client ?? (kIsWeb ? http.Client() : UserAgentClient(http.Client())),
       _secureStorage = secureStorage;

  Future<Either<Failure, T>> postJson<T>({
    required String endpoint,
    required Map<String, dynamic> data,
    required T Function(dynamic json) fromJson,
    ApiType apiType = ApiType.v1,
    bool requireAuth = true,
    bool includeResponseMessage = false,
    Map<String, String>? headers,
  }) async {
    try {
      final payload = <String, dynamic>{...data};
      if (requireAuth) {
        final keySession = await _secureStorage.getKeySession();
        if (keySession == null) return const Left(UnauthorizedFailure());
        payload['keySession'] = keySession;
      }
      final response = await _client.post(
        Uri.parse('${_getBaseUrl(apiType)}$endpoint'),
        headers: {'Content-Type': 'application/json', ...?headers},
        body: jsonEncode(payload),
      );
      return _handleResponse<T>(
        response: response,
        fromJson: fromJson,
        endpoint: endpoint,
        requireAuth: requireAuth,
        includeResponseMessage: includeResponseMessage,
      );
    } catch (_) {
      return const Left(NetworkFailure());
    }
  }

  Future<Either<Failure, T>> postFormData<T>({
    required String endpoint,
    Map<String, dynamic>? data,
    required T Function(dynamic json) fromJson,
    ApiType apiType = ApiType.v1,
    bool requireAuth = true,
    bool includeResponseMessage = false,
    String? errorMessage,
    VoidCallback? onUnauthorized,
  }) async {
    try {
      final formData = <String, String>{};

      if (requireAuth) {
        final keySession = await _secureStorage.getKeySession();
        if (keySession == null) {
          return Left(UnauthorizedFailure());
        }
        formData['keySession'] = keySession;
      }

      if (data != null) {
        data.forEach((key, value) {
          if (value != null) {
            formData[key] = value.toString();
          }
        });
      }

      final baseUrl = _getBaseUrl(apiType);

      final response = await _client.post(
        Uri.parse('$baseUrl$endpoint'),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: formData,
      );

      return _handleResponse<T>(
        response: response,
        fromJson: fromJson,
        endpoint: endpoint,
        requireAuth: requireAuth,
        includeResponseMessage: includeResponseMessage,
        onUnauthorized: onUnauthorized,
        errorMessage: errorMessage,
      );
    } catch (e) {
      return Left(NetworkFailure());
    }
  }

  Future<Either<Failure, T>> postMultipart<T>({
    required String endpoint,
    Map<String, dynamic>? data,
    required Map<String, List<UploadFile?>> files,
    required T Function(dynamic json) fromJson,
    ApiType apiType = ApiType.v1,
    bool requireAuth = true,
    String? errorMessage,
    VoidCallback? onUnauthorized,
  }) async {
    try {
      final baseUrl = _getBaseUrl(apiType);
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl$endpoint'),
      );

      if (requireAuth) {
        final keySession = await _secureStorage.getKeySession();
        if (keySession == null) {
          return const Left(UnauthorizedFailure());
        }
        request.fields['keySession'] = keySession;
      }

      if (data != null) {
        data.forEach((key, value) {
          if (value != null) {
            request.fields[key] = value.toString();
          }
        });
      }

      for (final entry in files.entries) {
        final fieldName = entry.key;
        final fileList = entry.value;

        for (final file in fileList) {
          if (file == null) continue;
          request.files.add(await _multipartFile(fieldName, file));
        }
      }

      final streamedResponse = await _client.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      return _handleResponse<T>(
        response: response,
        fromJson: fromJson,
        endpoint: endpoint,
        requireAuth: requireAuth,
        onUnauthorized: onUnauthorized,
        errorMessage: errorMessage,
      );
    } catch (e) {
      return const Left(NetworkFailure());
    }
  }

  Future<Either<Failure, Uint8List>> postMultipartBytes({
    required String endpoint,
    required Map<String, dynamic> data,
    required Map<String, List<UploadFile?>> files,
    ApiType apiType = ApiType.v1,
    bool requireAuth = true,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${_getBaseUrl(apiType)}$endpoint'),
      );
      if (requireAuth) {
        final keySession = await _secureStorage.getKeySession();
        if (keySession == null) return const Left(UnauthorizedFailure());
        request.fields['keySession'] = keySession;
      }
      for (final entry in data.entries) {
        request.fields[entry.key] = entry.value.toString();
      }
      for (final entry in files.entries) {
        for (final file in entry.value) {
          if (file == null) continue;
          request.files.add(await _multipartFile(entry.key, file));
        }
      }
      final response = await http.Response.fromStream(
        await _client.send(request),
      );
      if (response.statusCode == 401 || response.statusCode == 403) {
        return const Left(UnauthorizedFailure());
      }
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          response.headers['content-type']?.toLowerCase().startsWith(
                'image/gif',
              ) ==
              true) {
        return Right(response.bodyBytes);
      }
      try {
        final payload = jsonDecode(response.body) as Map<String, dynamic>;
        final error = payload['error']?.toString() ?? 'Ошибка обрезки GIF';
        return Left(
          response.statusCode >= 500
              ? ServerFailure(error)
              : ClientFailure(error),
        );
      } catch (_) {
        return const Left(ParsingFailure('Некорректный ответ обрезки GIF'));
      }
    } catch (_) {
      return const Left(NetworkFailure());
    }
  }

  Future<Either<Failure, T>> get<T>({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Map<String, String>? headers,
    required T Function(dynamic json) fromJson,
    ApiType apiType = ApiType.v1,
    bool requireAuth = true,
    String? errorMessage,
    VoidCallback? onUnauthorized,
  }) async {
    try {
      final Map<String, dynamic> params = {...?queryParams};

      if (requireAuth) {
        final keySession = await _secureStorage.getKeySession();
        if (keySession == null) {
          return const Left(UnauthorizedFailure());
        }
        params['keySession'] = keySession;
      }

      final Map<String, String> stringQueryParams = params.map(
        (key, value) => MapEntry(key, value.toString()),
      );

      final baseUrl = _getBaseUrl(apiType);
      final uri = Uri.parse(
        '$baseUrl$endpoint',
      ).replace(queryParameters: stringQueryParams);

      final response = await _client.get(uri, headers: headers);

      return _handleResponse<T>(
        response: response,
        fromJson: fromJson,
        endpoint: stringQueryParams['action'] == null
            ? endpoint
            : '$endpoint?action=${stringQueryParams['action']}',
        requireAuth: requireAuth,
        onUnauthorized: onUnauthorized,
        errorMessage: errorMessage,
      );
    } catch (e) {
      return const Left(NetworkFailure());
    }
  }

  Either<Failure, T> _handleResponse<T>({
    required http.Response response,
    required T Function(dynamic json) fromJson,
    required String endpoint,
    required bool requireAuth,
    bool includeResponseMessage = false,
    VoidCallback? onUnauthorized,
    String? errorMessage,
  }) {
    try {
      final Map<String, dynamic> jsonResponse;
      try {
        jsonResponse = jsonDecode(response.body);
      } catch (e) {
        return Left(
          ParsingFailure(
            'Некорректный ответ $endpoint (HTTP ${response.statusCode})',
          ),
        );
      }

      final bool success = jsonResponse['success'];

      if (!success) {
        final rawError = jsonResponse['error'] ?? jsonResponse['message'];
        final error = rawError != null && rawError.toString().trim().isNotEmpty
            ? rawError.toString()
            : 'Ошибка запроса (HTTP ${response.statusCode})';

        final responseData = jsonResponse['data'];
        final rawErrors = jsonResponse['errors'];
        final errorsCode = rawErrors is Map ? rawErrors['code'] : null;
        final code =
            jsonResponse['code'] ??
            errorsCode ??
            (responseData is Map ? responseData['code'] : null);
        if (response.statusCode == 403 && code == 'ACCOUNT_BANNED') {
          return Left(AccountBannedFailure(error));
        }
        if (response.statusCode == 403 &&
            (code == 'ACCOUNT_DELETED' || code == 'ACCOUNT_PENDING_DELETION')) {
          if (requireAuth && !_accountInvalidatedController.isClosed) {
            _accountInvalidatedController.add(error);
          }
          return Left(AccountDeletedFailure(error, code: code?.toString()));
        }
        if (response.statusCode == 410 && code == 'ACCOUNT_DELETED') {
          return Left(AccountDeletedFailure(error, code: code?.toString()));
        }
        if (response.statusCode == 403 && code == 'BANNED') {
          final details = responseData is Map ? responseData : jsonResponse;
          final ban = details['ban'] is Map ? details['ban'] as Map : details;
          return Left(
            EntityBannedFailure(
              error,
              reason: ban['reason'] as String?,
              expiresAt: ban['expiresAt'] as String?,
            ),
          );
        }

        if (response.statusCode == 401) {
          if (!requireAuth) {
            return Left(ClientFailure(error));
          }
          if (onUnauthorized != null) {
            onUnauthorized();
          }
          return Left(UnauthorizedFailure());
        }

        if (response.statusCode == 422) {
          final errors = jsonResponse['errors'];
          if (errors != null && errors is Map) {
            return Left(ValidationFailure(errors));
          }
        }

        if (response.statusCode == 429) {
          final errors = jsonResponse['errors'] is Map
              ? jsonResponse['errors'] as Map
              : null;
          final rawRetry =
              errors?['retryAfterMs'] ??
              (responseData is Map ? responseData['retryAfterMs'] : null) ??
              jsonResponse['retryAfterMs'];
          final retryAfterMs = rawRetry is num
              ? rawRetry.toInt()
              : int.tryParse(rawRetry?.toString() ?? '');
          return Left(
            RateLimitFailure(
              error,
              retryAfterMs: retryAfterMs,
              errors: errors,
            ),
          );
        }

        if (response.statusCode == 409) {
          final errors = jsonResponse['errors'] is Map
              ? jsonResponse['errors'] as Map
              : (responseData is Map ? responseData : null);
          return Left(ConflictFailure(error, errors: errors));
        }

        if (response.statusCode == 423) {
          final errors = jsonResponse['errors'] is Map
              ? jsonResponse['errors'] as Map
              : (responseData is Map ? responseData : null);
          final rawReason = errors?['reason']?.toString();
          final rawUntil = errors?['frozenUntil']?.toString();
          final rawFatiguedUntil = errors?['fatiguedUntil']?.toString();
          final rawBy = errors?['frozenBy']?.toString();
          final rawRem = errors?['remainingMs'];
          final remainingMs = rawRem is num
              ? rawRem.toInt()
              : int.tryParse(rawRem?.toString() ?? '');
          return Left(
            FrozenFailure(
              error,
              reason: rawReason,
              frozenUntil: rawUntil != null
                  ? DateTime.tryParse(rawUntil)?.toUtc()
                  : null,
              fatiguedUntil: rawFatiguedUntil != null
                  ? DateTime.tryParse(rawFatiguedUntil)?.toUtc()
                  : null,
              frozenBy: rawBy,
              remainingMs: remainingMs,
            ),
          );
        }

        if (response.statusCode == 500) {
          return Left(ServerFailure(error));
        }

        return Left(
          ClientFailure(errorMessage != null ? '$errorMessage: $error' : error),
        );
      }

      final data = jsonResponse['data'];
      final topLevelMessage = jsonResponse['message'];

      if (data == null) {
        // Для некоторых запросов может не быть data, но success true
        try {
          return Right(
            fromJson({
              'success': success,
              if (includeResponseMessage && topLevelMessage != null)
                'message': topLevelMessage,
            }),
          );
        } catch (e) {
          return Left(
            ParsingFailure('Failed to parse empty response: ${e.toString()}'),
          );
        }
      }

      try {
        if (includeResponseMessage &&
            data is Map &&
            topLevelMessage != null &&
            !data.containsKey('message')) {
          return Right(
            fromJson({
              ...Map<String, dynamic>.from(data),
              'message': topLevelMessage,
            }),
          );
        }
        return Right(fromJson(data));
      } catch (e) {
        return Left(ParsingFailure('Failed to parse data: ${e.toString()}'));
      }
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  String _getBaseUrl(ApiType apiType) {
    switch (apiType) {
      case ApiType.v1:
        return Domain.api;
      case ApiType.php:
        return Domain.baseUrl;
    }
  }

  void dispose() {
    _accountInvalidatedController.close();
    _client.close();
  }

  Future<http.MultipartFile> _multipartFile(
    String fieldName,
    UploadFile file,
  ) async {
    final mimeType =
        file.mimeType ??
        lookupMimeType(file.name, headerBytes: file.bytes) ??
        'application/octet-stream';
    final contentType = MediaType.parse(mimeType);
    if (file.hasNativePath) {
      return http.MultipartFile.fromPath(
        fieldName,
        file.path,
        filename: file.name,
        contentType: contentType,
      );
    }
    return http.MultipartFile.fromBytes(
      fieldName,
      await file.readAsBytes(),
      filename: file.name,
      contentType: contentType,
    );
  }
}
