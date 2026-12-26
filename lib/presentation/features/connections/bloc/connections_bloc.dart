import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:disalive/domain/enums/connection_platform.dart';
import 'package:disalive/domain/models/connection_platform_info.dart';
import 'package:disalive/domain/models/user_connection.dart';
import 'package:disalive/domain/repositories/connections_repository.dart';
import 'package:disalive/domain/services/app_deep_link.dart';
import 'package:disalive/domain/services/connections_oauth_bus.dart';
import 'package:equatable/equatable.dart';

part 'connections_event.dart';
part 'connections_state.dart';

class ConnectionsBloc extends Bloc<ConnectionsEvent, ConnectionsState> {
  ConnectionsBloc(
    this._repository, {
    ConnectionsOAuthBus? oauthBus,
    bool listenToOAuthCallbacks = true,
  }) : _oauthBus = oauthBus,
       super(const ConnectionsState()) {
    on<LoadConnections>(_onLoadConnections);
    on<StartConnectionOAuth>(_onStartOAuth);
    on<ConnectionOAuthCompleted>(_onOAuthCompleted);
    on<ToggleConnectionVisibility>(_onToggleVisibility);
    on<DeleteConnection>(_onDeleteConnection);

    if (listenToOAuthCallbacks && _oauthBus != null) {
      _oauthSubscription = _oauthBus.stream.listen((callback) {
        if (!isClosed && state.userId == null) {
          add(
            ConnectionOAuthCompleted(
              status: callback.status,
              platform: callback.platform,
              message: callback.message,
            ),
          );
        }
      });
    }
  }

  final ConnectionsRepository _repository;
  final ConnectionsOAuthBus? _oauthBus;
  StreamSubscription<ConnectionCallbackDeepLinkTarget>? _oauthSubscription;

  int _loadRequestSeq = 0;

  Future<void> _onLoadConnections(
    LoadConnections event,
    Emitter<ConnectionsState> emit,
  ) async {
    final requestSeq = ++_loadRequestSeq;
    final userChanged = state.userId != event.userId;

    if (!event.silent) {
      emit(
        state.copyWith(
          userId: event.userId,
          setUserId: true,
          isLoading: true,
          clearError: true,
          connections: userChanged ? const [] : null,
          platforms: userChanged && event.userId != null ? const [] : null,
        ),
      );
    } else if (userChanged) {
      emit(state.copyWith(userId: event.userId, setUserId: true));
    }

    final result = await _repository.getConnections(
      userId: event.userId,
      forceRefresh: event.forceRefresh,
    );

    // Защита от устаревших ответов при смене userId или новом запросе
    if (requestSeq != _loadRequestSeq || state.userId != event.userId) {
      return;
    }

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isLoading: false,
            hasLoaded: true,
            errorMessage: event.silent && state.connections.isNotEmpty
                ? null
                : failure.message,
          ),
        );
      },
      (data) {
        emit(
          state.copyWith(
            isLoading: false,
            hasLoaded: true,
            connections: data.connections,
            platforms: data.platforms.isNotEmpty
                ? data.platforms
                : state.platforms,
            clearError: true,
          ),
        );
      },
    );
  }

  Future<void> _onStartOAuth(
    StartConnectionOAuth event,
    Emitter<ConnectionsState> emit,
  ) async {
    if (state.authorizingPlatform != null) return;

    emit(
      state.copyWith(
        authorizingPlatform: event.platform,
        clearError: true,
      ),
    );

    final result = await _repository.authorizeConnection(event.platform);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            clearAuthorizingPlatform: true,
            toastMessage: failure.message,
            toastIsError: true,
            toastNonce: state.toastNonce + 1,
          ),
        );
      },
      (authResult) {
        if (authResult.authorizeUrl.isEmpty) {
          emit(
            state.copyWith(
              clearAuthorizingPlatform: true,
              toastMessage: 'Не удалось получить ссылку авторизации',
              toastIsError: true,
              toastNonce: state.toastNonce + 1,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            clearAuthorizingPlatform: true,
            authorizeUrl: authResult.authorizeUrl,
            authorizeNonce: state.authorizeNonce + 1,
          ),
        );
      },
    );
  }

  Future<void> _onOAuthCompleted(
    ConnectionOAuthCompleted event,
    Emitter<ConnectionsState> emit,
  ) async {
    final platformLabel = event.platform != null
        ? ConnectionPlatform.fromString(event.platform).label
        : 'Аккаунт';
    final fallbackMsg = event.isSuccess
        ? 'Интеграция $platformLabel подключена'
        : 'Не удалось подключить $platformLabel';
    final message = (event.message != null && event.message!.trim().isNotEmpty)
        ? event.message!.trim()
        : fallbackMsg;

    emit(
      state.copyWith(
        toastMessage: message,
        toastIsError: !event.isSuccess,
        toastNonce: state.toastNonce + 1,
      ),
    );

    if (event.isSuccess) {
      _repository.clearCache();
      add(const LoadConnections(forceRefresh: true, silent: true));
    }
  }

  Future<void> _onToggleVisibility(
    ToggleConnectionVisibility event,
    Emitter<ConnectionsState> emit,
  ) async {
    if (state.updatingIds.contains(event.id)) return;
    final index = state.connections.indexWhere((c) => c.id == event.id);
    if (index == -1) return;

    final previousList = List<UserConnection>.from(state.connections);
    final optimisticList = List<UserConnection>.from(state.connections);
    optimisticList[index] = optimisticList[index].copyWith(
      showOnProfile: event.showOnProfile,
    );

    final nextUpdating = Set<int>.from(state.updatingIds)..add(event.id);
    emit(
      state.copyWith(
        connections: optimisticList,
        updatingIds: nextUpdating,
      ),
    );

    final result = await _repository.updateConnectionVisibility(
      id: event.id,
      showOnProfile: event.showOnProfile,
    );

    final doneUpdating = Set<int>.from(state.updatingIds)..remove(event.id);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            connections: previousList,
            updatingIds: doneUpdating,
            toastMessage: failure.message,
            toastIsError: true,
            toastNonce: state.toastNonce + 1,
          ),
        );
      },
      (updated) {
        final merged = List<UserConnection>.from(state.connections);
        final idx = merged.indexWhere((c) => c.id == updated.id);
        if (idx != -1) {
          merged[idx] = updated;
        }
        emit(
          state.copyWith(
            connections: merged,
            updatingIds: doneUpdating,
          ),
        );
      },
    );
  }

  Future<void> _onDeleteConnection(
    DeleteConnection event,
    Emitter<ConnectionsState> emit,
  ) async {
    if (state.updatingIds.contains(event.id)) return;

    final nextUpdating = Set<int>.from(state.updatingIds)..add(event.id);
    emit(state.copyWith(updatingIds: nextUpdating));

    final result = await _repository.deleteConnection(event.id);

    final doneUpdating = Set<int>.from(state.updatingIds)..remove(event.id);
    result.fold(
      (failure) {
        emit(
          state.copyWith(
            updatingIds: doneUpdating,
            toastMessage: failure.message,
            toastIsError: true,
            toastNonce: state.toastNonce + 1,
          ),
        );
      },
      (deletedId) {
        final remaining = state.connections
            .where((c) => c.id != deletedId)
            .toList();
        emit(
          state.copyWith(
            connections: remaining,
            updatingIds: doneUpdating,
            toastMessage: 'Аккаунт отвязан',
            toastIsError: false,
            toastNonce: state.toastNonce + 1,
          ),
        );
      },
    );
  }

  @override
  Future<void> close() {
    _oauthSubscription?.cancel();
    return super.close();
  }
}
