import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/presentation/features/polls/bloc/poll_bloc.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji_picker.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class PollCreateScreen extends StatefulWidget {
  const PollCreateScreen({
    super.key,
    required this.chatId,
    required this.entity,
  });

  final int chatId;
  final EntityKey entity;

  @override
  State<PollCreateScreen> createState() => _PollCreateScreenState();
}

class _Answer {
  final controller = TextEditingController();
  String? emoji;
}

class _PollCreateScreenState extends State<PollCreateScreen> {
  final question = TextEditingController();
  final answers = [_Answer(), _Answer()];
  final bloc = sl<PollBloc>();
  bool multiple = false, submitted = false;
  int duration = 86400;
  static const durations = {
    3600: '1 ч.',
    14400: '4 ч.',
    28800: '8 ч.',
    86400: '24 ч.',
    259200: '3 дня',
    604800: '7 дней',
  };

  bool get valid =>
      question.text.trim().isNotEmpty &&
      answers.every((a) => a.controller.text.trim().isNotEmpty);

  @override
  void dispose() {
    question.dispose();
    for (final answer in answers) {
      answer.controller.dispose();
    }
    super.dispose();
  }

  Widget field(
    TextEditingController controller,
    String placeholder,
    int max,
    bool busy,
  ) => CupertinoTextField(
    controller: controller,
    placeholder: placeholder,
    maxLength: max,
    enabled: !busy,
    padding: const EdgeInsets.all(12),
    style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
    placeholderStyle: AppText.mediumTextStyle.copyWith(
      color: AppColors.greyple,
    ),
    decoration: BoxDecoration(
      color: AppColors.darkGrey,
      borderRadius: BorderRadius.circular(12),
    ),
    onChanged: (_) => setState(() {}),
  );

  /// Такая же обёртка секции, что и в DirectProfileScreen._buildSection —
  /// лёгкая карточка lightGrey с лейблом сверху.
  Widget _sectionCard({required String label, required Widget child}) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                label,
                style: AppText.lowTextStyle.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.greyple,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            child,
          ],
        ),
      );

  /// Квадратная кнопка-иконка с фоном и скруглением — для эмодзи и мусорки
  /// в строке ответа.
  Widget _squareIconButton({
    required Widget child,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
  }) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(36, 36),
    onPressed: onPressed,
    onLongPress: onLongPress,
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.darkGrey,
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    ),
  );

  Widget _listTile({
    required Widget child,
    VoidCallback? onTap,
    bool showDivider = true,
  }) => Column(
    children: [
      if (onTap != null)
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          onPressed: onTap,
          child: child,
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: child,
        ),
      if (showDivider)
        Container(height: 1, color: AppColors.divider.withValues(alpha: 0.4)),
    ],
  );

  @override
  Widget build(BuildContext context) => BlocConsumer<PollBloc, PollState>(
    bloc: bloc,
    listenWhen: (previous, current) => previous.creating && !current.creating,
    listener: (context, state) {
      if (submitted && !state.creating && state.created != null) {
        Navigator.of(context).pop(state.created);
      }
    },
    builder: (context, state) {
      final busy = state.creating;
      return PopScope(
        canPop: !busy,
        child: CupertinoPageScaffold(
          backgroundColor: AppColors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: AppColors.backgroundGradient == null
                      ? AppColors.mainBackground
                      : null,
                  gradient: AppColors.backgroundGradient,
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                    width: 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(52, 18, 20, 18),
                            child: Text(
                              'Создание опроса',
                              textAlign: TextAlign.left,
                              style: AppText.highTextStyle.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                              children: [
                                _sectionCard(
                                  label: 'ВОПРОС',
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      field(
                                        question,
                                        'Задайте вопрос',
                                        300,
                                        busy,
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 4,
                                          right: 4,
                                        ),
                                        child: Text(
                                          '${question.text.characters.length} / 300',
                                          style: AppText.lowTextStyle.copyWith(
                                            color: AppColors.greyple,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _sectionCard(
                                  label: 'ОТВЕТЫ',
                                  child: Column(
                                    children: [
                                      for (var i = 0; i < answers.length; i++)
                                        Padding(
                                          key: ObjectKey(answers[i]),
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          child: Row(
                                            children: [
                                              _squareIconButton(
                                                onPressed: busy
                                                    ? null
                                                    : () async {
                                                        final answer =
                                                            answers[i];
                                                        final emoji =
                                                            await RoleEmojiPicker.show(
                                                              context,
                                                            );
                                                        if (mounted &&
                                                            emoji != null &&
                                                            answers.contains(
                                                              answer,
                                                            )) {
                                                          setState(
                                                            () => answer.emoji =
                                                                emoji,
                                                          );
                                                        }
                                                      },
                                                onLongPress: busy
                                                    ? null
                                                    : () => setState(
                                                        () => answers[i].emoji =
                                                            null,
                                                      ),
                                                child: answers[i].emoji == null
                                                    ? Icon(
                                                        CupertinoIcons.smiley,
                                                        color: AppColors.white,
                                                        size: 18,
                                                      )
                                                    : RoleEmoji(
                                                        answers[i].emoji,
                                                      ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: field(
                                                  answers[i].controller,
                                                  'Ответ ${i + 1}',
                                                  55,
                                                  busy,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              _squareIconButton(
                                                onPressed:
                                                    busy || answers.length <= 2
                                                    ? null
                                                    : () {
                                                        final removed =
                                                            answers[i];
                                                        setState(
                                                          () => answers
                                                              .removeAt(i),
                                                        );
                                                        removed.controller
                                                            .dispose();
                                                      },
                                                child: Icon(
                                                  CupertinoIcons.trash,
                                                  color: answers.length <= 2
                                                      ? AppColors.greyple
                                                      : AppColors.red,
                                                  size: 18,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      Center(
                                        child: CupertinoButton(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 8,
                                          ),
                                          minimumSize: Size.zero,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          color: AppColors.darkGrey,
                                          onPressed:
                                              busy || answers.length >= 10
                                              ? null
                                              : () => setState(
                                                  () => answers.add(_Answer()),
                                                ),
                                          child: Text(
                                            '+ Добавить ещё один ответ',
                                            style: AppText.mediumTextStyle
                                                .copyWith(
                                                  color: answers.length >= 10
                                                      ? AppColors.greyple
                                                      : AppColors.linkBlue,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _sectionCard(
                                  label: 'НАСТРОЙКИ',
                                  child: Column(
                                    children: [
                                      _listTile(
                                        onTap: busy
                                            ? null
                                            : () => ActionBottomSheet.show(
                                                context,
                                                title: 'Срок опроса',
                                                actions: [
                                                  for (final item
                                                      in durations.entries)
                                                    ActionItem(
                                                      icon: duration == item.key
                                                          ? CupertinoIcons
                                                                .check_mark
                                                          : CupertinoIcons
                                                                .clock,
                                                      label: item.value,
                                                      onTap: () => setState(
                                                        () =>
                                                            duration = item.key,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Срок опроса',
                                                style: AppText.mediumTextStyle
                                                    .copyWith(
                                                      color: AppColors.white,
                                                    ),
                                              ),
                                            ),
                                            Text(
                                              durations[duration]!,
                                              style: AppText.mediumTextStyle
                                                  .copyWith(
                                                    color: AppColors.greyple,
                                                  ),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              CupertinoIcons.chevron_down,
                                              color: AppColors.greyple,
                                              size: 14,
                                            ),
                                          ],
                                        ),
                                      ),
                                      _listTile(
                                        showDivider: false,
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'Разрешить несколько ответов',
                                                style: AppText.mediumTextStyle
                                                    .copyWith(
                                                      color: AppColors.white,
                                                    ),
                                              ),
                                            ),
                                            CupertinoSwitch(
                                              value: multiple,
                                              onChanged: busy
                                                  ? null
                                                  : (v) => setState(
                                                      () => multiple = v,
                                                    ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (submitted && state.createError != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Text(
                                      state.createError!,
                                      style: AppText.mediumTextStyle.copyWith(
                                        color: AppColors.red,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: CupertinoButton(
                          color: AppColors.blurple,
                          borderRadius: BorderRadius.circular(12),
                          onPressed: busy || !valid
                              ? null
                              : () {
                                  submitted = true;
                                  bloc.add(
                                    PollCreated(widget.chatId, widget.entity, {
                                      'question': question.text.trim(),
                                      'answers': [
                                        for (final a in answers)
                                          {
                                            'text': a.controller.text.trim(),
                                            'emoji': a.emoji,
                                          },
                                      ],
                                      'duration': duration,
                                      'multiple': multiple,
                                    }),
                                  );
                                },
                          child: busy
                              ? const CupertinoActivityIndicator()
                              : Text(
                                  'Опубликовать',
                                  style: AppText.mediumTextStyle.copyWith(
                                    color: AppColors.onBlurple,
                                  ),
                                ),
                        ),
                      ),
                      const CustomBackButton(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
