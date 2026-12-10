import 'package:bloc/bloc.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/bot_install_targets.dart';
import 'package:disalive/domain/repositories/bot_repository.dart';
import 'package:equatable/equatable.dart';

part 'bot_install_event.dart';
part 'bot_install_state.dart';

class BotInstallBloc extends Bloc<BotInstallEvent, BotInstallState> {
  BotInstallBloc(this._botRepository) : super(const BotInstallState()) {
    on<LoadBotInstallTargets>(_onLoadTargets);
    on<SearchBotInstallServers>(_onSearch);
    on<ToggleBotInstallServer>(_onToggleServer);
    on<SubmitBotInstall>(_onSubmit);
    on<ClearBotInstallError>(_onClearError);
  }

  final BotRepository _botRepository;

  Future<void> _onLoadTargets(
    LoadBotInstallTargets event,
    Emitter<BotInstallState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoading: true,
        error: null,
        submitError: null,
        installedCount: null,
      ),
    );
    final result = await _botRepository.getInstallTargets(event.username);
    result.fold(
      (failure) => emit(state.copyWith(isLoading: false, error: failure)),
      (targets) => emit(
        state.copyWith(
          isLoading: false,
          botId: targets.botId,
          servers: targets.servers,
          selectedServerIds: const {},
          error: null,
        ),
      ),
    );
  }

  void _onSearch(
    SearchBotInstallServers event,
    Emitter<BotInstallState> emit,
  ) {
    emit(state.copyWith(searchQuery: event.query));
  }

  void _onToggleServer(
    ToggleBotInstallServer event,
    Emitter<BotInstallState> emit,
  ) {
    final target = state.servers
        .where((server) => server.id == event.serverId)
        .firstOrNull;
    if (target == null || target.installed || state.isSubmitting) return;

    final next = Set<int>.from(state.selectedServerIds);
    if (!next.remove(event.serverId)) {
      next.add(event.serverId);
    }
    emit(state.copyWith(selectedServerIds: next, submitError: null));
  }

  Future<void> _onSubmit(
    SubmitBotInstall event,
    Emitter<BotInstallState> emit,
  ) async {
    final botId = state.botId;
    if (botId == null ||
        botId <= 0 ||
        state.selectedServerIds.isEmpty ||
        state.isSubmitting) {
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        submitError: null,
        installedCount: null,
      ),
    );

    final installedIds = <int>{};
    String? firstError;
    for (final serverId in state.selectedServerIds.toList()) {
      final result = await _botRepository.installBot(
        botId: botId,
        serverId: serverId,
      );
      result.fold(
        (failure) => firstError ??= failure.message,
        (_) => installedIds.add(serverId),
      );
    }

    final updatedServers = state.servers
        .map(
          (server) => installedIds.contains(server.id)
              ? server.copyWith(installed: true)
              : server,
        )
        .toList();
    final remainingSelected = state.selectedServerIds.difference(installedIds);

    if (firstError != null && installedIds.isEmpty) {
      emit(
        state.copyWith(
          isSubmitting: false,
          servers: updatedServers,
          selectedServerIds: remainingSelected,
          submitError: firstError,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: false,
        servers: updatedServers,
        selectedServerIds: remainingSelected,
        submitError: firstError,
        installedCount: installedIds.length,
      ),
    );
  }

  void _onClearError(
    ClearBotInstallError event,
    Emitter<BotInstallState> emit,
  ) {
    emit(state.copyWith(submitError: null));
  }
}
