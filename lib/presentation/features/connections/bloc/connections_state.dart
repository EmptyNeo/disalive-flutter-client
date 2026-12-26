part of 'connections_bloc.dart';

class ConnectionsState extends Equatable {
  const ConnectionsState({
    this.userId,
    this.isLoading = false,
    this.hasLoaded = false,
    this.connections = const [],
    this.platforms = const [],
    this.authorizingPlatform,
    this.authorizeUrl,
    this.authorizeNonce = 0,
    this.updatingIds = const {},
    this.toastMessage,
    this.toastIsError = false,
    this.toastNonce = 0,
    this.errorMessage,
  });

  final int? userId;
  final bool isLoading;
  final bool hasLoaded;
  final List<UserConnection> connections;
  final List<ConnectionPlatformInfo> platforms;
  final String? authorizingPlatform;
  final String? authorizeUrl;
  final int authorizeNonce;
  final Set<int> updatingIds;
  final String? toastMessage;
  final bool toastIsError;
  final int toastNonce;
  final String? errorMessage;

  ConnectionsState copyWith({
    int? userId,
    bool setUserId = false,
    bool? isLoading,
    bool? hasLoaded,
    List<UserConnection>? connections,
    List<ConnectionPlatformInfo>? platforms,
    String? authorizingPlatform,
    bool clearAuthorizingPlatform = false,
    String? authorizeUrl,
    int? authorizeNonce,
    Set<int>? updatingIds,
    String? toastMessage,
    bool? toastIsError,
    int? toastNonce,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ConnectionsState(
      userId: setUserId ? userId : this.userId,
      isLoading: isLoading ?? this.isLoading,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      connections: connections ?? this.connections,
      platforms: platforms ?? this.platforms,
      authorizingPlatform: clearAuthorizingPlatform
          ? null
          : (authorizingPlatform ?? this.authorizingPlatform),
      authorizeUrl: authorizeUrl ?? this.authorizeUrl,
      authorizeNonce: authorizeNonce ?? this.authorizeNonce,
      updatingIds: updatingIds ?? this.updatingIds,
      toastMessage: toastMessage ?? this.toastMessage,
      toastIsError: toastIsError ?? this.toastIsError,
      toastNonce: toastNonce ?? this.toastNonce,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    userId,
    isLoading,
    hasLoaded,
    connections,
    platforms,
    authorizingPlatform,
    authorizeUrl,
    authorizeNonce,
    updatingIds,
    toastMessage,
    toastIsError,
    toastNonce,
    errorMessage,
  ];
}
