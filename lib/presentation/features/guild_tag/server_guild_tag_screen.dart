import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/guild_tag_badge.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/repositories/guild_tag_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/bloc/theme/theme_cubit.dart';
import 'package:disalive/presentation/bloc/theme/theme_state.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/app_text_input_sheet.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class _UpperCaseTagFormatter extends TextInputFormatter {
  static final RegExp _allowed = RegExp(r'[A-Za-zА-Яа-яЁё0-9]');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final buffer = StringBuffer();
    for (final rune in newValue.text.runes) {
      final ch = String.fromCharCode(rune);
      if (_allowed.hasMatch(ch)) {
        buffer.write(ch.toUpperCase());
      }
    }
    var filtered = buffer.toString();
    if (filtered.length > 4) {
      filtered = filtered.substring(0, 4);
    }
    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}

class ServerGuildTagScreen extends StatefulWidget {
  const ServerGuildTagScreen({
    super.key,
    required this.server,
    this.guildTagRepository,
  });

  final Server server;
  final GuildTagRepository? guildTagRepository;

  static const List<String> presetColors = [
    '#0e6ee2',
    '#3ba55d',
    '#faa81a',
    '#ed4245',
    '#9146ff',
    '#e91e63',
    '#00bcd4',
    '#f15f2c',
    '#8ec07c',
    '#949ba4',
  ];

  static Future<void> open(BuildContext context, {required Server server}) {
    return SwipeToDismissRoute.push(
      context,
      (_) => ServerGuildTagScreen(server: server),
    );
  }

  @override
  State<ServerGuildTagScreen> createState() => _ServerGuildTagScreenState();
}

class _ServerGuildTagScreenState extends State<ServerGuildTagScreen> {
  static final RegExp _hexRegex = RegExp(r'^#?[0-9A-Fa-f]{6}$');

  late final TextEditingController _tagController;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  GuildTag? _initialTag;
  GuildTagBadge _selectedBadge = GuildTagBadge.shield;
  String _selectedColor = ServerGuildTagScreen.presetColors.first;
  List<GuildTagBadge> _availableBadges = GuildTagBadge.values;

  GuildTagRepository get _repo =>
      widget.guildTagRepository ?? sl<GuildTagRepository>();

  int get _serverId => widget.server.id ?? 0;

  @override
  void initState() {
    super.initState();
    _tagController = TextEditingController();
    _tagController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadServerTag();
  }

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _loadServerTag() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    final result = await _repo.getServerTag(_serverId);
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() {
          _isLoading = false;
          _loadError = failure.message;
        });
      },
      (response) {
        final existing = response.serverTag;
        final badges = response.badges.isNotEmpty
            ? response.badges.map(GuildTagBadge.fromString).toSet().toList()
            : GuildTagBadge.values;
        setState(() {
          _isLoading = false;
          _initialTag = existing;
          _availableBadges = badges;
          _tagController.text = (existing?.tag ?? '').toUpperCase();
          _selectedBadge = existing?.badgeEnum ?? GuildTagBadge.shield;
          _selectedColor = (existing?.color ?? '#0e6ee2').toLowerCase();
        });
      },
    );
  }

  bool get _hasChanges {
    final currentText = _tagController.text.trim().toUpperCase();
    final initialText = (_initialTag?.tag ?? '').trim().toUpperCase();
    final initialBadge = _initialTag?.badgeEnum ?? GuildTagBadge.shield;
    final initialColor = (_initialTag?.color ?? '#0e6ee2').toLowerCase();
    return currentText != initialText ||
        _selectedBadge != initialBadge ||
        _selectedColor.toLowerCase() != initialColor;
  }

  bool get _isValidTagLength {
    final len = _tagController.text.trim().length;
    return len >= 2 && len <= 4;
  }

  void _syncProfileIfAffected(GuildTag? savedTag) {
    if (!sl.isRegistered<UserRepository>()) return;
    final userRepo = sl<UserRepository>();
    final currentUser = userRepo.getCurrentUser();
    if (currentUser == null || currentUser.serverTag?.serverId != _serverId) {
      return;
    }
    final updated = currentUser.copyWith(
      serverTag: savedTag,
      clearServerTag: savedTag == null,
    );
    userRepo.setCurrentUser(updated);
    try {
      context.read<ProfileBloc>().add(UpdateCurrentUser(updated));
    } catch (_) {}
  }

  Future<void> _saveTag() async {
    if (_isSaving || !_hasChanges) return;
    final tagText = _tagController.text.trim().toUpperCase();
    if (tagText.length < 2 || tagText.length > 4) {
      CustomToast.open(
        context: context,
        icon: CupertinoIcons.exclamationmark_circle_fill,
        color: AppColors.errorRed,
        message: 'Тег должен содержать от 2 до 4 символов',
      );
      return;
    }

    setState(() => _isSaving = true);
    final result = await _repo.saveServerTag(
      serverId: _serverId,
      tag: tagText,
      badge: _selectedBadge,
      color: _selectedColor,
    );
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() => _isSaving = false);
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: AppColors.errorRed,
          message: failure.message,
        );
      },
      (saved) {
        _syncProfileIfAffected(saved);
        setState(() {
          _isSaving = false;
          _initialTag = saved;
          if (saved != null) {
            _tagController.text = saved.tag.toUpperCase();
            _selectedBadge = saved.badgeEnum;
            _selectedColor = saved.color.toLowerCase();
          }
        });
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.checkmark_alt_circle_fill,
          color: AppColors.green,
          message: 'Тег сервера сохранён',
        );
      },
    );
  }

  Future<void> _deleteTag() async {
    if (_isSaving || _initialTag == null) return;
    final confirmed =
        await showConfirmationDialog(
          context,
          title: 'Удалить тег сервера',
          description:
              'Тег «${_initialTag!.tag}» будет удалён и автоматически снят со всех участников сервера.',
          confirmText: 'Удалить',
        ) ??
        false;

    if (!confirmed || !mounted) return;

    setState(() => _isSaving = true);
    final result = await _repo.saveServerTag(
      serverId: _serverId,
      tag: '',
      badge: _selectedBadge,
      color: _selectedColor,
    );
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() => _isSaving = false);
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: AppColors.errorRed,
          message: failure.message,
        );
      },
      (_) {
        _syncProfileIfAffected(null);
        setState(() {
          _isSaving = false;
          _initialTag = null;
          _tagController.clear();
        });
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.checkmark_alt_circle_fill,
          color: AppColors.green,
          message: 'Тег сервера удалён',
        );
      },
    );
  }

  Future<void> _pickCustomColor() async {
    final result = await AppTextInputSheet.show(
      context,
      title: 'Свой цвет (HEX)',
      initialValue: _selectedColor,
      placeholder: '#0e6ee2',
      actionLabel: 'Выбрать',
      maxLength: 7,
      validator: (value) {
        if (!_hexRegex.hasMatch(value.trim())) {
          return 'Введите цвет в формате #rrggbb';
        }
        return null;
      },
    );
    if (result == null || !mounted) return;
    final trimmed = result.trim();
    final normalized = (trimmed.startsWith('#') ? trimmed : '#$trimmed')
        .toLowerCase();
    if (_hexRegex.hasMatch(normalized)) {
      setState(() => _selectedColor = normalized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = sl.isRegistered<UserRepository>()
        ? sl<UserRepository>().getCurrentUser()
        : null;

    final previewText = _tagController.text.trim().isNotEmpty
        ? _tagController.text.trim().toUpperCase()
        : 'TAG';
    final previewTag = GuildTag(
      serverId: _serverId,
      serverName: widget.server.name,
      pathAvatar: widget.server.pathAvatar,
      tag: previewText,
      badge: _selectedBadge.value,
      color: _selectedColor,
    );

    final content = CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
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
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(56, 16, 16, 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Тег сервера',
                                style: AppText.highTextStyle.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CupertinoActivityIndicator())
                            : _loadError != null
                            ? _buildLoadError()
                            : SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  6,
                                  16,
                                  32,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _buildPreviewCard(
                                      displayName:
                                          currentUser?.getDisplayName ??
                                          'Участник',
                                      avatarUrl: currentUser?.urlAvatar,
                                      decorationUrl:
                                          currentUser?.avatarDecorationUrl,
                                      previewTag: previewTag,
                                    ),
                                    const SizedBox(height: 20),
                                    _buildTagInputSection(),
                                    const SizedBox(height: 20),
                                    _buildBadgeGrid(),
                                    const SizedBox(height: 20),
                                    _buildColorPalette(),
                                    const SizedBox(height: 24),
                                    SizedBox(
                                      width: double.infinity,
                                      child: CupertinoButton(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13,
                                        ),
                                        color: AppColors.blurple,
                                        borderRadius: BorderRadius.circular(12),
                                        onPressed:
                                            (_isSaving ||
                                                !_hasChanges ||
                                                !_isValidTagLength)
                                            ? null
                                            : _saveTag,
                                        child: _isSaving
                                            ? const CupertinoActivityIndicator(
                                                color: CupertinoColors.white,
                                                radius: 9,
                                              )
                                            : Text(
                                                'Сохранить',
                                                style: AppText.mediumTextStyle
                                                    .copyWith(
                                                      color:
                                                          CupertinoColors.white,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 14.5,
                                                    ),
                                              ),
                                      ),
                                    ),
                                    if (_initialTag != null) ...[
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        width: double.infinity,
                                        child: CupertinoButton(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          color: AppColors.errorRed.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          onPressed: _isSaving
                                              ? null
                                              : _deleteTag,
                                          child: Text(
                                            'Удалить тег',
                                            style: AppText.mediumTextStyle
                                                .copyWith(
                                                  color: AppColors.errorRed,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 14,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                  const CustomBackButton(positioned: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    try {
      context.read<ThemeCubit>();
      return BlocBuilder<ThemeCubit, ThemeState>(builder: (_, _) => content);
    } catch (_) {
      return content;
    }
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _loadError ?? 'Не удалось загрузить тег сервера',
              textAlign: TextAlign.center,
              style: AppText.mediumTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            CupertinoButton(
              color: AppColors.blurple,
              borderRadius: BorderRadius.circular(12),
              onPressed: _loadServerTag,
              child: const Text(
                'Повторить',
                style: TextStyle(color: CupertinoColors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard({
    required String displayName,
    String? avatarUrl,
    String? decorationUrl,
    required GuildTag previewTag,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.actionGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ПРЕДПРОСМОТР',
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              BuildAvatar(
                url: avatarUrl,
                decorationUrl: decorationUrl,
                wh: 38,
                size: 24,
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GuildTagChip(tag: previewTag, interactive: false),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTagInputSection() {
    final len = _tagController.text.trim().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'ТЕКСТ ТЕГА',
                style: AppText.lowTextStyle.copyWith(
                  color: AppColors.greyple,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            Text(
              '$len/4',
              style: AppText.lowTextStyle.copyWith(
                color: (len > 0 && len < 2)
                    ? AppColors.errorRed
                    : AppColors.greyple,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: _tagController,
          placeholder: 'Например, DSLV',
          placeholderStyle: AppText.mediumTextStyle.copyWith(
            color: AppColors.greyple,
          ),
          style: AppText.mediumTextStyle.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.divider),
          ),
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [_UpperCaseTagFormatter()],
        ),
        const SizedBox(height: 6),
        Text(
          'От 2 до 4 символов: латиница, кириллица или цифры.',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildBadgeGrid() {
    final activeColor = GuildTagChip.parseTagColor(_selectedColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ЗНАЧОК',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 420 ? 6 : 4;
            const spacing = 8.0;
            final itemWidth =
                (constraints.maxWidth - spacing * (crossAxisCount - 1)) /
                crossAxisCount;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: _availableBadges.map((badge) {
                final selected = badge == _selectedBadge;
                return SizedBox(
                  width: itemWidth,
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedBadge = badge),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 4,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.blurple.withValues(alpha: 0.18)
                            : AppColors.actionGrey,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? AppColors.blurple
                              : AppColors.divider,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GuildTagBadgeIcon(
                            badge: badge,
                            color: activeColor,
                            size: 22,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            badge.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.lowTextStyle.copyWith(
                              color: AppColors.white,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildColorPalette() {
    final isCustomColor = !ServerGuildTagScreen.presetColors.contains(
      _selectedColor.toLowerCase(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ЦВЕТ ЗНАЧКА',
          style: AppText.lowTextStyle.copyWith(
            color: AppColors.greyple,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final hex in ServerGuildTagScreen.presetColors)
              _buildColorDot(
                hex: hex,
                selected: _selectedColor.toLowerCase() == hex,
                onTap: () => setState(() => _selectedColor = hex),
              ),
            GestureDetector(
              onTap: _pickCustomColor,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isCustomColor
                      ? GuildTagChip.parseTagColor(_selectedColor)
                      : AppColors.actionGrey,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isCustomColor
                        ? AppColors.white
                        : AppColors.divider,
                    width: isCustomColor ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.eyedropper,
                      size: 14,
                      color: isCustomColor
                          ? CupertinoColors.white
                          : AppColors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isCustomColor ? _selectedColor.toUpperCase() : 'Свой',
                      style: AppText.lowTextStyle.copyWith(
                        color: isCustomColor
                            ? CupertinoColors.white
                            : AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildColorDot({
    required String hex,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final color = GuildTagChip.parseTagColor(hex);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? AppColors.white : CupertinoColors.transparent,
            width: 2.5,
          ),
        ),
        child: selected
            ? const Icon(
                CupertinoIcons.checkmark_alt,
                size: 18,
                color: CupertinoColors.white,
              )
            : null,
      ),
    );
  }
}
