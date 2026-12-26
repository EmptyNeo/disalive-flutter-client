import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/server_event_location_type.dart';
import 'package:disalive/domain/enums/server_event_recurrence.dart';
import 'package:disalive/domain/enums/server_event_status.dart';
import 'package:disalive/domain/models/channel_server.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/server_event.dart';
import 'package:disalive/domain/models/upload_file.dart';
import 'package:disalive/presentation/features/server_events/bloc/server_events_bloc.dart';
import 'package:disalive/presentation/features/server_events/widgets/server_event_card.dart';
import 'package:disalive/presentation/features/server_events/widgets/server_event_date_formatter.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/actions/action_button.dart';
import 'package:disalive/presentation/widgets/app_date_time_picker_sheet.dart';
import 'package:disalive/presentation/widgets/app_selection_sheet.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/media_picker_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/screens/banner_crop_screen.dart';
import 'package:disalive/presentation/widgets/step_progress_indicator.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:disalive/presentation/widgets/upload_file_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:photo_manager/photo_manager.dart';

class ServerEventFormScreen extends StatefulWidget {
  const ServerEventFormScreen({
    super.key,
    required this.server,
    required this.voiceChannels,
    required this.bloc,
    this.initialEvent,
  });

  final Server server;
  final List<ChannelServer> voiceChannels;
  final ServerEventsBloc bloc;
  final ServerEvent? initialEvent;

  static Future<ServerEvent?> open(
    BuildContext context, {
    required Server server,
    required List<ChannelServer> voiceChannels,
    required ServerEventsBloc bloc,
    ServerEvent? initialEvent,
  }) {
    return SwipeToDismissRoute.push<ServerEvent>(
      context,
      (_) => BlocProvider.value(
        value: bloc,
        child: ServerEventFormScreen(
          server: server,
          voiceChannels: voiceChannels,
          bloc: bloc,
          initialEvent: initialEvent,
        ),
      ),
    );
  }

  @override
  State<ServerEventFormScreen> createState() => _ServerEventFormScreenState();
}

class _ServerEventFormScreenState extends State<ServerEventFormScreen> {
  static const int _maxTitleLength = 100;
  static const int _maxDescriptionLength = 1000;
  static const int _maxLocationLength = 255;

  int _step = 0; // 0: Место, 1: Сведения о событии, 2: Просмотреть

  late ServerEventLocationType _locationType;
  int? _selectedChannelId;
  late final TextEditingController _locationController;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late DateTime _startsAt;
  DateTime? _endsAt;
  late ServerEventRecurrence _recurrence;

  UploadFile? _coverFile;
  String? _existingCoverUrl;
  bool _deleteCover = false;

  bool get _isEditing => widget.initialEvent != null;

  bool get _hasCover =>
      _coverFile != null ||
      (!_deleteCover &&
          _existingCoverUrl != null &&
          _existingCoverUrl!.isNotEmpty);

  ChannelServer? get _selectedChannel {
    if (_selectedChannelId == null) return null;
    for (final channel in widget.voiceChannels) {
      if (channel.id == _selectedChannelId) return channel;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEvent;
    if (initial != null) {
      _locationType = initial.locationType;
      _selectedChannelId = initial.channelId;
      _locationController = TextEditingController(
        text: initial.locationText ?? '',
      );
      _titleController = TextEditingController(text: initial.title);
      _descriptionController = TextEditingController(
        text: initial.description ?? '',
      );
      _startsAt = initial.startsAt;
      _endsAt = initial.endsAt;
      _recurrence = initial.recurrence;
      _existingCoverUrl = initial.coverPath;
    } else {
      _locationType = widget.voiceChannels.isNotEmpty
          ? ServerEventLocationType.voice
          : ServerEventLocationType.external;
      _selectedChannelId = widget.voiceChannels.isNotEmpty
          ? widget.voiceChannels.first.id
          : null;
      _locationController = TextEditingController();
      _titleController = TextEditingController();
      _descriptionController = TextEditingController();
      final now = DateTime.now();
      _startsAt = DateTime(now.year, now.month, now.day, now.hour + 1);
      _endsAt = _locationType == ServerEventLocationType.external
          ? _startsAt.add(const Duration(hours: 2))
          : null;
      _recurrence = ServerEventRecurrence.none;
    }

    _locationController.addListener(_refresh);
    _titleController.addListener(_refresh);
    _descriptionController.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _locationController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool _validateStep0({bool showToast = false}) {
    if (_locationType == ServerEventLocationType.voice) {
      if (_selectedChannelId == null) {
        if (showToast) {
          CustomToast.open(
            context: context,
            message: 'Выберите голосовой канал',
          );
        }
        return false;
      }
      return true;
    }

    final text = _locationController.text.trim();
    if (text.isEmpty) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Укажите место проведения',
        );
      }
      return false;
    }
    if (text.length > _maxLocationLength) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Место не должно превышать $_maxLocationLength символов',
        );
      }
      return false;
    }
    return true;
  }

  bool _validateStep1({bool showToast = false}) {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Введите тему мероприятия',
        );
      }
      return false;
    }
    if (title.length > _maxTitleLength) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Тема не должна превышать $_maxTitleLength символов',
        );
      }
      return false;
    }
    if (_descriptionController.text.trim().length > _maxDescriptionLength) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message:
              'Описание не должно превышать $_maxDescriptionLength символов',
        );
      }
      return false;
    }
    if (_locationType == ServerEventLocationType.external && _endsAt == null) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Укажите время окончания события',
        );
      }
      return false;
    }
    if (_endsAt != null && !_endsAt!.isAfter(_startsAt)) {
      if (showToast) {
        CustomToast.open(
          context: context,
          message: 'Время окончания должно быть позже начала',
        );
      }
      return false;
    }
    return true;
  }

  void _onNextStep() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (!_validateStep0(showToast: true)) return;
      if (_locationType == ServerEventLocationType.external &&
          _endsAt == null) {
        _endsAt = _startsAt.add(const Duration(hours: 2));
      }
      setState(() => _step = 1);
    } else if (_step == 1) {
      if (!_validateStep1(showToast: true)) return;
      setState(() => _step = 2);
    }
  }

  void _onPreviousStep() {
    FocusScope.of(context).unfocus();
    if (_step > 0) {
      setState(() => _step -= 1);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickVoiceChannel() async {
    if (widget.voiceChannels.isEmpty) {
      CustomToast.open(
        context: context,
        message: 'На сервере нет голосовых каналов',
      );
      return;
    }
    final selected = await AppSelectionSheet.show<int>(
      context,
      title: 'Голосовой канал',
      selectedValue: _selectedChannelId,
      options: widget.voiceChannels
          .where((c) => c.id != null)
          .map(
            (channel) => AppSelectionOption<int>(
              value: channel.id!,
              label: channel.chatName ?? 'Голосовой канал',
              icon: CupertinoIcons.mic_fill,
            ),
          )
          .toList(),
    );
    if (selected != null && mounted) {
      setState(() => _selectedChannelId = selected);
    }
  }

  Future<void> _pickStartsAt() async {
    final picked = await AppDateTimePickerSheet.show(
      context,
      initialDate: _startsAt,
      title: 'Начало события',
      confirmLabel: 'Выбрать',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _startsAt = picked;
      if (_endsAt != null && !_endsAt!.isAfter(_startsAt)) {
        _endsAt = _startsAt.add(const Duration(hours: 1));
      }
    });
  }

  Future<void> _pickEndsAt() async {
    final initial = _endsAt ?? _startsAt.add(const Duration(hours: 1));
    final picked = await AppDateTimePickerSheet.show(
      context,
      initialDate: initial,
      title: 'Окончание события',
      confirmLabel: 'Выбрать',
    );
    if (picked == null || !mounted) return;
    if (!picked.isAfter(_startsAt)) {
      CustomToast.open(
        context: context,
        message: 'Время окончания должно быть позже начала',
      );
      return;
    }
    setState(() => _endsAt = picked);
  }

  Future<void> _pickRecurrence() async {
    final picked = await AppSelectionSheet.show<ServerEventRecurrence>(
      context,
      title: 'Частота повторения',
      selectedValue: _recurrence,
      options: ServerEventRecurrence.values
          .map(
            (r) => AppSelectionOption<ServerEventRecurrence>(
              value: r,
              label: r.label,
              icon: CupertinoIcons.repeat,
            ),
          )
          .toList(),
    );
    if (picked != null && mounted) {
      setState(() => _recurrence = picked);
    }
  }

  Future<void> _pickCover() async {
    final files = await MediaPickerBottomSheet.open(
      context: context,
      type: RequestType.image,
      onlyInitialType: true,
      allowMultiple: false,
    );
    if (files == null || files.isEmpty || !mounted) return;
    final cropped = await BannerCropModal.open(context, file: files.first);
    if (cropped == null || !mounted) return;
    setState(() {
      _coverFile = cropped;
      _deleteCover = false;
    });
  }

  void _removeCover() {
    setState(() {
      _coverFile = null;
      if (_existingCoverUrl != null) {
        _deleteCover = true;
      }
    });
  }

  void _submit() {
    if (!_validateStep0(showToast: true) || !_validateStep1(showToast: true)) {
      return;
    }

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final locationText = _locationController.text.trim();

    if (_isEditing) {
      widget.bloc.add(
        UpdateServerEvent(
          eventId: widget.initialEvent!.id,
          locationType: _locationType,
          channelId: _locationType == ServerEventLocationType.voice
              ? _selectedChannelId
              : null,
          locationText: _locationType == ServerEventLocationType.external
              ? locationText
              : null,
          title: title,
          description: description,
          startsAt: _startsAt,
          endsAt: _endsAt,
          recurrence: _recurrence,
          cover: _coverFile,
          deleteCover: _deleteCover && _coverFile == null,
        ),
      );
    } else {
      widget.bloc.add(
        CreateServerEvent(
          serverId: widget.server.id!,
          locationType: _locationType,
          channelId: _locationType == ServerEventLocationType.voice
              ? _selectedChannelId
              : null,
          locationText: _locationType == ServerEventLocationType.external
              ? locationText
              : null,
          title: title,
          description: description.isEmpty ? null : description,
          startsAt: _startsAt,
          endsAt: _endsAt,
          recurrence: _recurrence,
          cover: _coverFile,
        ),
      );
    }
  }

  ServerEvent _buildPreviewEvent() {
    final initial = widget.initialEvent;
    return ServerEvent(
      id: initial?.id ?? 0,
      serverId: widget.server.id ?? 0,
      serverName: widget.server.name,
      creatorId: initial?.creatorId ?? 0,
      creator: initial?.creator,
      locationType: _locationType,
      channelId: _locationType == ServerEventLocationType.voice
          ? _selectedChannelId
          : null,
      channelName: _locationType == ServerEventLocationType.voice
          ? (_selectedChannel?.chatName ?? initial?.channelName)
          : null,
      locationText: _locationType == ServerEventLocationType.external
          ? _locationController.text.trim()
          : null,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      startsAt: _startsAt,
      endsAt: _endsAt,
      recurrence: _recurrence,
      coverPath: _deleteCover ? null : _existingCoverUrl,
      status: initial?.status ?? ServerEventStatus.scheduled,
      interestedCount: initial?.interestedCount ?? 1,
      isInterested: initial?.isInterested ?? true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final stepTitles = const [
      'Место',
      'Сведения о событии',
      'Просмотреть',
    ];

    return BlocConsumer<ServerEventsBloc, ServerEventsState>(
      listenWhen: (prev, curr) =>
          (prev.isSubmitting && !curr.isSubmitting) &&
          (curr.lastSavedEvent != null || curr.errorMessage != null),
      listener: (context, state) {
        if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
          CustomToast.open(context: context, message: state.errorMessage!);
        } else if (state.lastSavedEvent != null) {
          Navigator.of(context).pop(state.lastSavedEvent);
        }
      },
      builder: (context, state) {
        return CupertinoPageScaffold(
          backgroundColor: CupertinoColors.transparent,
          child: GestureDetector(
            onTap: () => FocusScope.of(context).unfocus(),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: AppColors.mainBackground,
                    border: Border.all(
                      color: AppColors.white.withValues(alpha: 0.12),
                      width: 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  56,
                                  12,
                                  16,
                                  8,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _isEditing
                                            ? 'Редактировать событие'
                                            : 'Новое мероприятие',
                                        textAlign: TextAlign.left,
                                        style: AppText.highTextStyle.copyWith(
                                          color: AppColors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Шаг ${_step + 1} из 3 · ${stepTitles[_step]}',
                                        textAlign: TextAlign.left,
                                        style: AppText.lowTextStyle.copyWith(
                                          color: AppColors.greyple,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: StepProgressIndicator(
                                  currentStep: _step,
                                  totalSteps: 3,
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    10,
                                    16,
                                    92,
                                  ),
                                  child: _step == 0
                                      ? _buildStepLocation()
                                      : _step == 1
                                      ? _buildStepDetails()
                                      : _buildStepPreview(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildFloatingActionBar(state.isSubmitting),
                        ),
                        const CustomBackButton(positioned: 10),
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

  Widget _buildStepLocation() {
    final selectedChannel = _selectedChannel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Где пройдёт мероприятие?'),
        const SizedBox(height: 10),
        _LocationTypeTile(
          icon: CupertinoIcons.mic_fill,
          title: 'Голосовой канал',
          subtitle: 'Общайтесь с участниками голосом прямо на сервере',
          selected: _locationType == ServerEventLocationType.voice,
          onTap: () => setState(() {
            _locationType = ServerEventLocationType.voice;
            if (_selectedChannelId == null && widget.voiceChannels.isNotEmpty) {
              _selectedChannelId = widget.voiceChannels.first.id;
            }
          }),
        ),
        const SizedBox(height: 10),
        _LocationTypeTile(
          icon: CupertinoIcons.location_solid,
          title: 'В другом месте',
          subtitle: 'Текстовый канал, внешняя ссылка или физический адрес',
          selected: _locationType == ServerEventLocationType.external,
          onTap: () => setState(() {
            _locationType = ServerEventLocationType.external;
            _endsAt ??= _startsAt.add(const Duration(hours: 2));
          }),
        ),
        const SizedBox(height: 20),
        if (_locationType == ServerEventLocationType.voice) ...[
          _fieldLabel('Голосовой канал'),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: _pickVoiceChannel,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.actionGrey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.mic_fill,
                    size: 18,
                    color: AppColors.accent,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: selectedChannel != null
                        ? Text.rich(
                            TextSpan(
                              children: EmojiTextParser.parse(
                                selectedChannel.chatName ?? 'Голосовой канал',
                                emojiSize: 16,
                                animateEmoji: false,
                              ),
                            ),
                            style: AppText.mediumTextStyle.copyWith(
                              color: AppColors.white,
                            ),
                          )
                        : Text(
                            widget.voiceChannels.isEmpty
                                ? 'Нет доступных голосовых каналов'
                                : 'Выберите голосовой канал',
                            style: AppText.mediumTextStyle.copyWith(
                              color: AppColors.greyple,
                            ),
                          ),
                  ),
                  Icon(
                    CupertinoIcons.chevron_down,
                    size: 16,
                    color: AppColors.iconGrey,
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          _fieldLabel(
            'Место проведения',
            trailing:
                '${_locationController.text.length}/$_maxLocationLength',
          ),
          const SizedBox(height: 8),
          CupertinoTextField(
            controller: _locationController,
            maxLength: _maxLocationLength,
            placeholder: 'Например, ссылка на стрим или адрес',
            placeholderStyle: AppText.mediumTextStyle.copyWith(
              color: AppColors.greyple,
            ),
            style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.actionGrey,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStepDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(
          'Тема мероприятия *',
          trailing: '${_titleController.text.length}/$_maxTitleLength',
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _titleController,
          maxLength: _maxTitleLength,
          placeholder: 'О чём будет событие?',
          placeholderStyle: AppText.mediumTextStyle.copyWith(
            color: AppColors.greyple,
          ),
          style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
        ),
        const SizedBox(height: 16),
        _fieldLabel('Начало *'),
        const SizedBox(height: 8),
        _PickerRow(
          icon: CupertinoIcons.calendar,
          value: ServerEventDateFormatter.formatDateTime(_startsAt),
          onTap: _pickStartsAt,
        ),
        const SizedBox(height: 16),
        _fieldLabel(
          _locationType == ServerEventLocationType.external
              ? 'Окончание *'
              : 'Окончание (необязательно)',
        ),
        const SizedBox(height: 8),
        _PickerRow(
          icon: CupertinoIcons.clock,
          value: _endsAt != null
              ? ServerEventDateFormatter.formatDateTime(_endsAt!)
              : 'Не указано',
          isPlaceholder: _endsAt == null,
          onTap: _pickEndsAt,
          onClear:
              _endsAt != null && _locationType == ServerEventLocationType.voice
              ? () => setState(() => _endsAt = null)
              : null,
        ),
        const SizedBox(height: 16),
        _fieldLabel('Повторение'),
        const SizedBox(height: 8),
        _PickerRow(
          icon: CupertinoIcons.repeat,
          value: _recurrence.label,
          onTap: _pickRecurrence,
        ),
        const SizedBox(height: 16),
        _fieldLabel(
          'Описание',
          trailing:
              '${_descriptionController.text.length}/$_maxDescriptionLength',
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _descriptionController,
          maxLength: _maxDescriptionLength,
          minLines: 3,
          maxLines: 6,
          placeholder: 'Расскажите подробнее о событии…',
          placeholderStyle: AppText.mediumTextStyle.copyWith(
            color: AppColors.greyple,
          ),
          style: AppText.mediumTextStyle.copyWith(color: AppColors.white),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
        ),
        const SizedBox(height: 18),
        _fieldLabel('Обложка (350:140)'),
        const SizedBox(height: 8),
        if (_hasCover) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 350 / 140,
              child: _coverFile != null
                  ? UploadFileImage(
                      _coverFile!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                    )
                  : CachedNetworkImage(
                      imageUrl: _existingCoverUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _SecondaryButton(
                  icon: CupertinoIcons.photo,
                  label: 'Заменить обложку',
                  onTap: _pickCover,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SecondaryButton(
                  icon: CupertinoIcons.trash,
                  label: 'Удалить обложку',
                  isDestructive: true,
                  onTap: _removeCover,
                ),
              ),
            ],
          ),
        ] else
          GestureDetector(
            onTap: _pickCover,
            child: Container(
              height: 92,
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.actionGrey,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    CupertinoIcons.photo_on_rectangle,
                    size: 24,
                    color: AppColors.accent,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Загрузить обложку',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStepPreview() {
    final preview = _buildPreviewEvent();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Так событие увидят участники сервера'),
        const SizedBox(height: 12),
        ServerEventCard(
          event: preview,
          coverFile: _coverFile,
          isPreview: true,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Icon(
                CupertinoIcons.info_circle,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isEditing
                      ? 'Проверьте обновлённые сведения перед сохранением.'
                      : 'После создания участники сервера смогут отметить «Интересно».',
                  style: AppText.lowTextStyle.copyWith(
                    color: AppColors.greyple,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFloatingActionBar(bool isSubmitting) {
    final canProceed = _step == 0
        ? _validateStep0()
        : _step == 1
        ? _validateStep1()
        : true;
    final primaryTitle = _step < 2
        ? 'Далее'
        : (_isEditing ? 'Сохранить изменения' : 'Создать событие');

    if (_step == 0) {
      return ActionButton(
        onTap: _onNextStep,
        canPress: canProceed && !isSubmitting,
        isLoading: isSubmitting,
        title: primaryTitle,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: isSubmitting ? null : _onPreviousStep,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.actionGrey,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.12),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  'Назад',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: GestureDetector(
              onTap: (canProceed && !isSubmitting)
                  ? (_step < 2 ? _onNextStep : _submit)
                  : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: (canProceed && !isSubmitting)
                      ? AppColors.blurple
                      : AppColors.blurple.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CupertinoActivityIndicator(
                          color: CupertinoColors.white,
                          radius: 11,
                        ),
                      )
                    : Text(
                        primaryTitle,
                        style: TextStyle(
                          color: AppColors.onBlurple,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: AppText.highTextStyle.copyWith(
      color: AppColors.white,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _fieldLabel(String text, {String? trailing}) => Row(
    children: [
      Expanded(
        child: Text(
          text.toUpperCase(),
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ),
      if (trailing != null)
        Text(
          trailing,
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11.5,
          ),
        ),
    ],
  );
}

class _LocationTypeTile extends StatelessWidget {
  const _LocationTypeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.14)
              : AppColors.actionGrey,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.2)
                    : AppColors.lightGrey,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(
                icon,
                size: 20,
                color: selected ? AppColors.accent : AppColors.iconGrey,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.greyple,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.circle,
              color: selected ? AppColors.accent : AppColors.iconGrey,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.icon,
    required this.value,
    required this.onTap,
    this.isPlaceholder = false,
    this.onClear,
  });

  final IconData icon;
  final String value;
  final VoidCallback onTap;
  final bool isPlaceholder;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value,
                style: AppText.mediumTextStyle.copyWith(
                  color: isPlaceholder ? AppColors.greyple : AppColors.white,
                ),
              ),
            ),
            if (onClear != null)
              CupertinoButton(
                padding: const EdgeInsets.only(right: 6),
                minimumSize: const Size(24, 24),
                onPressed: onClear,
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  size: 18,
                  color: AppColors.iconGrey,
                ),
              ),
            Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: AppColors.iconGrey,
            ),
          ],
        ),
      ),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final color = isDestructive ? AppColors.errorRed : AppColors.white;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isDestructive
              ? AppColors.errorRed.withValues(alpha: 0.14)
              : AppColors.actionGrey,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDestructive
                ? AppColors.errorRed.withValues(alpha: 0.4)
                : AppColors.divider,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.lowTextStyle.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
