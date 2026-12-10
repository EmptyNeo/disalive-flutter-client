import 'package:bloc/bloc.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:equatable/equatable.dart';

abstract class AvatarDecorationsEvent extends Equatable {
  const AvatarDecorationsEvent();

  @override
  List<Object?> get props => [];
}

class LoadAvatarDecorations extends AvatarDecorationsEvent {
  const LoadAvatarDecorations({this.forceRefresh = false});

  final bool forceRefresh;

  @override
  List<Object?> get props => [forceRefresh];
}

class AvatarDecorationsState extends Equatable {
  static const Object _unset = Object();

  const AvatarDecorationsState({
    this.decorations = const [],
    this.isLoading = false,
    this.error,
  });

  final List<AvatarDecoration> decorations;
  final bool isLoading;
  final Failure? error;

  AvatarDecorationsState copyWith({
    List<AvatarDecoration>? decorations,
    bool? isLoading,
    Object? error = _unset,
  }) {
    return AvatarDecorationsState(
      decorations: decorations ?? this.decorations,
      isLoading: isLoading ?? this.isLoading,
      error: identical(error, _unset) ? this.error : error as Failure?,
    );
  }

  @override
  List<Object?> get props => [decorations, isLoading, error];
}

class AvatarDecorationsBloc
    extends Bloc<AvatarDecorationsEvent, AvatarDecorationsState> {
  AvatarDecorationsBloc(this._repository)
    : super(AvatarDecorationsState(decorations: _repository.getCached())) {
    on<LoadAvatarDecorations>(_onLoad);
  }

  final AvatarDecorationRepository _repository;

  Future<void> _onLoad(
    LoadAvatarDecorations event,
    Emitter<AvatarDecorationsState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    final result = await _repository.getAvailable(
      forceRefresh: event.forceRefresh,
    );
    result.fold(
      (failure) => emit(state.copyWith(isLoading: false, error: failure)),
      (decorations) => emit(
        state.copyWith(
          isLoading: false,
          decorations: decorations,
          error: null,
        ),
      ),
    );
  }
}
