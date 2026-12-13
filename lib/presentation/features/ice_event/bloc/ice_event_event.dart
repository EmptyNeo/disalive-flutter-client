part of 'ice_event_bloc.dart';

abstract class IceEventEvent extends Equatable {
  const IceEventEvent();

  @override
  List<Object?> get props => [];
}

class LoadIceEventState extends IceEventEvent {
  const LoadIceEventState({this.silent = false});

  final bool silent;

  @override
  List<Object?> get props => [silent];
}

class IceEventClicked extends IceEventEvent {
  const IceEventClicked({
    this.isCritical = false,
    this.isAutoClick = false,
  });

  final bool isCritical;
  final bool isAutoClick;

  @override
  List<Object?> get props => [isCritical, isAutoClick];
}

class LoadIceEventLeaderboard extends IceEventEvent {
  const LoadIceEventLeaderboard({
    this.loadMore = false,
    this.silent = false,
  });

  final bool loadMore;
  final bool silent;

  @override
  List<Object?> get props => [loadMore, silent];
}

class EquipIceEventReward extends IceEventEvent {
  const EquipIceEventReward();
}

class ThrowIceEventSnowball extends IceEventEvent {
  const ThrowIceEventSnowball(this.targetUserId);

  final int targetUserId;

  @override
  List<Object?> get props => [targetUserId];
}

class ActivateIceEventSelfShield extends IceEventEvent {
  const ActivateIceEventSelfShield();
}

class ActivateIceEventAutoClick extends IceEventEvent {
  const ActivateIceEventAutoClick();
}

class SetIceEventScreenOpen extends IceEventEvent {
  const SetIceEventScreenOpen(this.isOpen);

  final bool isOpen;

  @override
  List<Object?> get props => [isOpen];
}

class AcknowledgeIceEventCompletion extends IceEventEvent {
  const AcknowledgeIceEventCompletion();
}

class ClearIceEventFeedback extends IceEventEvent {
  const ClearIceEventFeedback();
}

class _IceEventWsReceived extends IceEventEvent {
  const _IceEventWsReceived(this.wsEvent);

  final WsEvent wsEvent;

  @override
  List<Object?> get props => [wsEvent];
}
