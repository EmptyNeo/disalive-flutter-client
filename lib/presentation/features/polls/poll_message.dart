import 'dart:async';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/poll.dart';
import 'package:disalive/presentation/features/polls/bloc/poll_bloc.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:disalive/presentation/utils/ui/pluralize.dart';

class PollMessage extends StatefulWidget {
  const PollMessage({
    super.key,
    required this.poll,
    required this.messageId,
    required this.chatId,
    this.entity,
    this.readOnly = false,
    this.isMine = false,
  });
  final Poll poll;
  final int messageId, chatId;
  final EntityKey? entity;
  final bool readOnly;
  final bool isMine;
  @override
  State<PollMessage> createState() => _PollMessageState();
}

class _PollMessageState extends State<PollMessage> {
  late final PollBloc bloc = sl<PollBloc>();
  late Set<String> chosen = {...?widget.poll.myVotes};
  List<String>? previousVotes;
  bool results = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    previousVotes = widget.poll.myVotes;
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    if (!widget.readOnly && widget.entity != null) {
      bloc.add(PollRequested(widget.chatId, widget.messageId, widget.entity!));
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<PollBloc, PollState>(
    bloc: bloc,
    listenWhen: (a, b) =>
        a.errors[widget.messageId] != b.errors[widget.messageId],
    listener: (context, state) {
      final error = state.errors[widget.messageId];
      if (error != null) CustomToast.open(context: context, message: error);
    },
    builder: (context, state) {
      final live = state.polls[widget.messageId];
      final poll = live != null && live.version >= widget.poll.version
          ? live
          : widget.poll;
      final votes = poll.myVotes ?? previousVotes ?? const <String>[];
      if (votes.join(',') != previousVotes?.join(',')) {
        chosen = {...votes};
        previousVotes = votes;
        results = votes.isNotEmpty;
      }
      final busy = state.busy.contains(widget.messageId);
      final voted = votes.isNotEmpty;
      final visible = widget.readOnly || results || voted || poll.ended;
      final foreground = widget.isMine ? AppColors.onBlurple : AppColors.white;
      final secondary = widget.isMine
          ? foreground.withValues(alpha: 0.75)
          : AppColors.greyple;
      final progressColor = widget.isMine ? foreground : AppColors.blurple;
      final showChoice = !widget.readOnly && (!poll.ended || voted);
      final disabled =
          widget.readOnly ||
          busy ||
          voted ||
          poll.ended ||
          widget.entity == null;
      final minutes =
          ((poll.expiresAt?.difference(DateTime.now()).inSeconds ?? 0) / 60)
              .ceil()
              .clamp(1, 10080);
      return ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 220, maxWidth: 340),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              poll.question,
              style: AppText.mediumTextStyle.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              poll.multiple
                  ? 'Выберите один или несколько ответов'
                  : 'Выберите один ответ',
              style: AppText.lowTextStyle.copyWith(color: secondary),
            ),
            const SizedBox(height: 8),
            for (final option in poll.options)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 44),
                  onPressed: disabled
                      ? null
                      : () => setState(() {
                          if (!chosen.remove(option.id)) {
                            if (!poll.multiple) chosen.clear();
                            chosen.add(option.id);
                          }
                          results = false;
                        }),
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: foreground.withValues(
                        alpha: widget.isMine ? 0.12 : 0.08,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Stack(
                      children: [
                        if (visible)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _PollProgress(
                              value: poll.totalVoters == 0
                                  ? 0
                                  : (poll.count(option.id) / poll.totalVoters)
                                        .clamp(0, 1),
                              color: progressColor,
                            ),
                          ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            10,
                            10,
                            10,
                            visible ? 15 : 10,
                          ),
                          child: Row(
                            children: [
                              if (option.emoji != null) ...[
                                RoleEmoji(option.emoji, size: 20),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: Text(
                                  option.text,
                                  style: AppText.mediumTextStyle.copyWith(
                                    color: foreground,
                                  ),
                                ),
                              ),
                              if (visible)
                                Text(
                                  '${poll.count(option.id)} · ${poll.totalVoters == 0 ? 0 : (poll.count(option.id) * 100 / poll.totalVoters).round()}%',
                                  style: AppText.lowTextStyle.copyWith(
                                    color: foreground,
                                  ),
                                ),
                              if (showChoice) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  (poll.ended
                                          ? votes.contains(option.id)
                                          : chosen.contains(option.id))
                                      ? CupertinoIcons.check_mark_circled_solid
                                      : CupertinoIcons.circle,
                                  size: 19,
                                  color: foreground,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Text(
              '${poll.totalVoters} ${Pluralize.format(poll.totalVoters, 'голос', 'голоса', 'голосов')} · ${poll.ended ? 'Опрос завершён' : 'Осталось: ${minutes >= 60 ? '${(minutes / 60).ceil()} ч.' : '$minutes мин.'}'}',
              style: AppText.lowTextStyle.copyWith(color: secondary),
            ),
            if (!widget.readOnly && !poll.ended) ...[
              if (!voted)
                CupertinoButton(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  minimumSize: Size.zero,
                  onPressed: () => setState(() => results = !results),
                  child: Text(
                    results ? 'Назад к голосованию' : 'Показать итоги',
                    style: AppText.lowTextStyle.copyWith(color: foreground),
                  ),
                ),
              CupertinoButton(
                color: widget.isMine
                    ? foreground.withValues(alpha: 0.18)
                    : AppColors.blurple,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 34),
                onPressed:
                    busy || widget.entity == null || (!voted && chosen.isEmpty)
                    ? null
                    : () => bloc.add(
                        PollRequested(
                          widget.chatId,
                          widget.messageId,
                          widget.entity!,
                          action: 'vote',
                          answers: voted ? [] : chosen.toList(),
                        ),
                      ),
                child: busy
                    ? CupertinoActivityIndicator(
                        color: widget.isMine ? foreground : AppColors.onBlurple,
                      )
                    : Text(
                        voted ? 'Удалить голос' : 'Проголосовать',
                        style: AppText.lowTextStyle.copyWith(
                          color: widget.isMine
                              ? foreground
                              : AppColors.onBlurple,
                        ),
                      ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _PollProgress extends StatelessWidget {
  const _PollProgress({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 4,
    child: ColoredBox(
      color: color.withValues(alpha: 0.15),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: const Duration(milliseconds: 250),
        builder: (context, fraction, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: fraction,
          child: ColoredBox(color: color),
        ),
      ),
    ),
  );
}
