part of 'poll_bloc.dart';

class PollState {
  PollState({
    this.polls = const {},
    this.busy = const {},
    this.errors = const {},
    this.creating = false,
    this.createError,
    this.created,
  });
  final Map<int, Poll> polls;
  final Set<int> busy;
  final Map<int, String> errors;
  final bool creating;
  final String? createError;
  final Message? created;
  PollState copyWith({
    Map<int, Poll>? polls,
    Set<int>? busy,
    Map<int, String>? errors,
    bool? creating,
    String? createError,
    Message? created,
    bool clearCreate = false,
  }) => PollState(
    polls: polls ?? this.polls,
    busy: busy ?? this.busy,
    errors: errors ?? this.errors,
    creating: creating ?? this.creating,
    createError: clearCreate ? null : createError ?? this.createError,
    created: clearCreate ? null : created ?? this.created,
  );
}
