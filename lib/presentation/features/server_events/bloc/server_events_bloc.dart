import 'package:bloc/bloc.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/enums/server_event_status.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/domain/repositories/server_event_repository.dart';
import 'package:equatable/equatable.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'server_events_event.dart';
part 'server_events_state.dart';

class ServerEventsBloc extends Bloc<ServerEventsEvent, ServerEventsState> {
  ServerEventsBloc(
    this._repository, {
    SharedPreferences? sharedPreferences,
  }) : _prefs = sharedPreferences,
       super(
         ServerEventsState(
           dismissedBannerEventIds: _readDismissedBannerIds(sharedPreferences),
         ),
       ) {
    on<LoadServerEvents>(_onLoad);
    on<LoadMoreServerEvents>(_onLoadMore);
    on<ToggleEventInterest>(_onToggleInterest);
    on<CreateServerEvent>(_onCreate);
    on<UpdateServerEvent>(_onUpdate);
    on<StartServerEvent>(_onStart);
    on<EndServerEvent>(_onEnd);
    on<CancelServerEvent>(_onCancel);
    on<DismissActiveEventBanner>(_onDismissBanner);
  }

  static const String dismissedBannersPrefsKey =
      'dismissed_server_event_banners';

  final ServerEventRepository _repository;
  final SharedPreferences? _prefs;
  int _requestEpoch = 0;
  int? _activeServerId;

  static Set<int> _readDismissedBannerIds(SharedPreferences? prefs) {
    final raw = prefs?.getStringList(dismissedBannersPrefsKey);
    if (raw == null || raw.isEmpty) return const {};
    return raw.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> _onLoad(
    LoadServerEvents event,
    Emitter<ServerEventsState> emit,
  ) async {
    final epoch = ++_requestEpoch;
    _activeServerId = event.serverId;

    final cached = _repository.getCached(event.serverId);
    if (cached != null) {
      emit(
        state.copyWith(
          serverId: event.serverId,
          events: cached.events,
          total: cached.total,
          activeCount: cached.activeCount,
          activeEvent: cached.activeEvent,
          clearActiveEvent: cached.activeEvent == null,
          page: cached.page,
          limit: cached.limit,
          hasMore: cached.hasMore,
          canManage: cached.canManage,
          isLoading: !event.refresh,
          isLoadingMore: false,
          clearErrorMessage: true,
          clearActionMessage: true,
          clearLastSavedEvent: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          serverId: event.serverId,
          events: const [],
          total: 0,
          activeCount: 0,
          clearActiveEvent: true,
          page: 1,
          hasMore: false,
          canManage: false,
          isLoading: true,
          isLoadingMore: false,
          clearErrorMessage: true,
          clearActionMessage: true,
          clearLastSavedEvent: true,
        ),
      );
    }

    final result = await _repository.list(
      serverId: event.serverId,
      page: 1,
      limit: state.limit,
    );

    if (epoch != _requestEpoch || _activeServerId != event.serverId) {
      return;
    }

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isLoading: false,
            errorMessage: failure.message,
          ),
        );
      },
      (pageData) {
        emit(
          state.copyWith(
            serverId: event.serverId,
            events: pageData.events,
            total: pageData.total,
            activeCount: pageData.activeCount,
            activeEvent: pageData.activeEvent,
            clearActiveEvent: pageData.activeEvent == null,
            page: pageData.page,
            limit: pageData.limit,
            hasMore: pageData.hasMore,
            canManage: pageData.canManage,
            isLoading: false,
            isLoadingMore: false,
            clearErrorMessage: true,
          ),
        );
      },
    );
  }

  Future<void> _onLoadMore(
    LoadMoreServerEvents event,
    Emitter<ServerEventsState> emit,
  ) async {
    if (state.isLoading ||
        state.isLoadingMore ||
        !state.hasMore ||
        state.serverId != event.serverId) {
      return;
    }

    final epoch = _requestEpoch;
    final nextPage = state.page + 1;
    emit(state.copyWith(isLoadingMore: true, clearErrorMessage: true));

    final result = await _repository.list(
      serverId: event.serverId,
      page: nextPage,
      limit: state.limit,
    );

    if (epoch != _requestEpoch || _activeServerId != event.serverId) {
      return;
    }

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isLoadingMore: false,
            errorMessage: failure.message,
          ),
        );
      },
      (pageData) {
        final merged = List<ServerEvent>.from(state.events);
        final existingIds = merged.map((e) => e.id).toSet();
        for (final item in pageData.events) {
          if (existingIds.add(item.id)) {
            merged.add(item);
          }
        }
        emit(
          state.copyWith(
            events: merged,
            total: pageData.total,
            activeCount: pageData.activeCount,
            activeEvent: pageData.activeEvent ?? state.activeEvent,
            page: pageData.page,
            limit: pageData.limit,
            hasMore: pageData.hasMore,
            canManage: pageData.canManage,
            isLoadingMore: false,
            clearErrorMessage: true,
          ),
        );
      },
    );
  }

  Future<void> _onToggleInterest(
    ToggleEventInterest event,
    Emitter<ServerEventsState> emit,
  ) async {
    if (state.togglingEventIds.contains(event.eventId)) return;

    final nextToggling = Set<int>.from(state.togglingEventIds)
      ..add(event.eventId);
    emit(
      state.copyWith(
        togglingEventIds: nextToggling,
        clearErrorMessage: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.toggleInterest(
      eventId: event.eventId,
      interested: event.interested,
    );

    final clearedToggling = Set<int>.from(state.togglingEventIds)
      ..remove(event.eventId);

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            togglingEventIds: clearedToggling,
            errorMessage: failure.message,
          ),
        );
      },
      (toggle) {
        final updatedEvents = state.events.map((item) {
          if (item.id != toggle.eventId) return item;
          return item.copyWith(
            isInterested: toggle.isInterested,
            interestedCount: toggle.interestedCount,
          );
        }).toList();

        ServerEvent? updatedActive = state.activeEvent;
        if (updatedActive != null && updatedActive.id == toggle.eventId) {
          updatedActive = updatedActive.copyWith(
            isInterested: toggle.isInterested,
            interestedCount: toggle.interestedCount,
          );
        }

        emit(
          state.copyWith(
            events: updatedEvents,
            activeEvent: updatedActive,
            togglingEventIds: clearedToggling,
          ),
        );
      },
    );
  }

  Future<void> _onCreate(
    CreateServerEvent event,
    Emitter<ServerEventsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearErrorMessage: true,
        clearActionMessage: true,
        clearLastSavedEvent: true,
      ),
    );

    final result = await _repository.create(
      serverId: event.serverId,
      locationType: event.locationType,
      channelId: event.channelId,
      locationText: event.locationText,
      title: event.title,
      description: event.description,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
      recurrence: event.recurrence,
      cover: event.cover,
    );

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: failure.message,
          ),
        );
      },
      (created) {
        if (state.serverId != null && state.serverId != created.serverId) {
          emit(
            state.copyWith(
              isSubmitting: false,
              lastSavedEvent: created,
              actionMessage: 'Мероприятие создано',
            ),
          );
          return;
        }
        final updated = _applyEventUpsert(created, isCreate: true);
        emit(
          updated.copyWith(
            isSubmitting: false,
            lastSavedEvent: created,
            actionMessage: 'Мероприятие создано',
          ),
        );
      },
    );
  }

  Future<void> _onUpdate(
    UpdateServerEvent event,
    Emitter<ServerEventsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearErrorMessage: true,
        clearActionMessage: true,
        clearLastSavedEvent: true,
      ),
    );

    final result = await _repository.update(
      eventId: event.eventId,
      locationType: event.locationType,
      channelId: event.channelId,
      locationText: event.locationText,
      title: event.title,
      description: event.description,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
      recurrence: event.recurrence,
      cover: event.cover,
      deleteCover: event.deleteCover,
    );

    result.fold(
      (failure) {
        emit(
          state.copyWith(
            isSubmitting: false,
            errorMessage: failure.message,
          ),
        );
      },
      (saved) {
        final updated = _applyEventUpsert(saved);
        emit(
          updated.copyWith(
            isSubmitting: false,
            lastSavedEvent: saved,
            actionMessage: 'Изменения сохранены',
          ),
        );
      },
    );
  }

  Future<void> _onStart(
    StartServerEvent event,
    Emitter<ServerEventsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearErrorMessage: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.start(event.eventId);
    result.fold(
      (failure) => emit(
        state.copyWith(isSubmitting: false, errorMessage: failure.message),
      ),
      (started) {
        final updated = _applyEventUpsert(started);
        emit(
          updated.copyWith(
            isSubmitting: false,
            actionMessage: 'Мероприятие началось',
          ),
        );
      },
    );
  }

  Future<void> _onEnd(
    EndServerEvent event,
    Emitter<ServerEventsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearErrorMessage: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.end(event.eventId);
    result.fold(
      (failure) => emit(
        state.copyWith(isSubmitting: false, errorMessage: failure.message),
      ),
      (ended) {
        final updated = _applyEventUpsert(ended);
        final message = ended.isScheduled
            ? 'Событие перенесено на следующую дату'
            : 'Мероприятие завершено';
        emit(
          updated.copyWith(
            isSubmitting: false,
            actionMessage: message,
          ),
        );
      },
    );
  }

  Future<void> _onCancel(
    CancelServerEvent event,
    Emitter<ServerEventsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearErrorMessage: true,
        clearActionMessage: true,
      ),
    );

    final result = await _repository.cancel(event.eventId);
    result.fold(
      (failure) => emit(
        state.copyWith(isSubmitting: false, errorMessage: failure.message),
      ),
      (canceled) {
        final updated = _applyEventUpsert(canceled);
        emit(
          updated.copyWith(
            isSubmitting: false,
            actionMessage: 'Мероприятие отменено',
          ),
        );
      },
    );
  }

  Future<void> _onDismissBanner(
    DismissActiveEventBanner event,
    Emitter<ServerEventsState> emit,
  ) async {
    final nextDismissed = Set<int>.from(state.dismissedBannerEventIds)
      ..add(event.eventId);
    emit(state.copyWith(dismissedBannerEventIds: nextDismissed));
    await _prefs?.setStringList(
      dismissedBannersPrefsKey,
      nextDismissed.map((id) => id.toString()).toList(),
    );
  }

  ServerEventsState _applyEventUpsert(
    ServerEvent event, {
    bool isCreate = false,
  }) {
    final list = List<ServerEvent>.from(state.events);
    final index = list.indexWhere((e) => e.id == event.id);
    final isRemoved =
        event.status == ServerEventStatus.completed ||
        event.status == ServerEventStatus.canceled;

    var total = state.total;
    if (isRemoved) {
      if (index != -1) {
        list.removeAt(index);
        if (total > 0) total--;
      }
    } else if (index != -1) {
      list[index] = event;
    } else if (isCreate) {
      list.add(event);
      total++;
    }

    list.sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.startsAt.compareTo(b.startsAt);
    });

    final activeEvents = list.where((e) => e.isActive).toList();
    final nextActive = activeEvents.isNotEmpty ? activeEvents.first : null;

    return state.copyWith(
      events: list,
      total: total,
      activeCount: activeEvents.length,
      activeEvent: nextActive,
      clearActiveEvent: nextActive == null,
    );
  }
}
