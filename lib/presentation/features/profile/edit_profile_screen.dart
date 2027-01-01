import 'dart:async';
import 'dart:math' as math;
import 'package:disalive/domain/models/upload_file.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/domain/models/ui/action_item.dart';
import 'package:disalive/domain/models/ui/font_option.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/repositories/guild_tag_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/domain/utils/reserved_names.dart';
import 'package:disalive/presentation/features/guild_tag/guild_tag_picker_sheet.dart';
import 'package:disalive/presentation/features/profile/bloc/avatar_decorations_bloc.dart';
import 'package:disalive/presentation/features/profile/bloc/featured_server_bloc.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/features/profile/widgets/edit_screen/live_preview_delegate.dart';
import 'package:disalive/presentation/features/profile/widgets/edit_screen/section_divider.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/color_hex_extension.dart';
import 'package:disalive/presentation/utils/ui/color_service.dart';
import 'package:disalive/presentation/utils/ui/birth_date_input.dart';
import 'package:disalive/presentation/utils/ui/max_lines_input_formatter.dart';
import 'package:disalive/presentation/widgets/action_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:disalive/presentation/widgets/media_picker_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/screens/avatar_crop_screen.dart';
import 'package:disalive/presentation/widgets/screens/banner_crop_screen.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:photo_manager/photo_manager.dart';

class EditProfileScreen extends StatefulWidget {
  final UserModel user;
  final AvatarDecorationsBloc? avatarDecorationsBloc;

  const EditProfileScreen({
    super.key,
    required this.user,
    this.avatarDecorationsBloc,
  });

  static Future<void> open(BuildContext context, UserModel user) {
    ProfileBloc profileBloc = context.read<ProfileBloc>();
    return SwipeToDismissRoute.push(
      context,
      (context) => BlocProvider.value(
        value: profileBloc,
        child: EditProfileScreen(user: user),
      ),
    );
  }

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen>
    with SingleTickerProviderStateMixin {
  bool _isSaving = false;
  bool _allowPop = false;
  bool _highlightSaveButton = false;
  Timer? _highlightTimer;
  late final AnimationController _shakeController;
  late StreamSubscription<Failure> _errorSubscription;
  late final FeaturedServerBloc _featuredServerBloc;
  AvatarDecorationsBloc? _avatarDecorationsBloc;
  bool _ownsDecorationsBloc = false;
  int? _selectedFeaturedServerId;
  int? _selectedAvatarDecorationId;
  int? _initialGuildTagServerId;
  GuildTag? _initialGuildTag;
  int? _selectedGuildTagServerId;
  GuildTag? _selectedGuildTag;
  List<GuildTag> _availableGuildTags = const [];
  bool _loadingGuildTags = false;

  late final TextEditingController _displayNameCtrl;
  late final TextEditingController _usernameCtrl;
  late final TextEditingController _aboutMeCtrl;
  late final TextEditingController _dateOfBirthCtrl;
  late final TextEditingController _myThinkCtrl;

  UploadFile? _newAvatarFile;
  bool _isAvatarDeleted = false;
  UploadFile? _newBannerFile;
  bool _isBannerDeleted = false;

  late Color _originalBannerColor;
  late Color _bannerColor;
  late Color _originalMainProfileColor;
  late Color _mainProfileColor;
  late Color _originalAdditionalProfileColor;
  late Color _additionalProfileColor;

  String _selectedFont = 'Стандартный';
  final List<FontOption> _availableFonts = [
    FontOption('Стандартный', ''),
    FontOption('Inter', 'Inter'),
    FontOption('Roboto', 'Roboto'),
    FontOption('Poppins', 'Poppins'),
    FontOption('Playfair Display', 'Playfair Display'),
    FontOption('Montserrat', 'Montserrat'),
    FontOption('Raleway', 'Raleway'),
    FontOption('Ubuntu', 'Ubuntu'),
    FontOption('Oswald', 'Oswald'),
    FontOption('Georgia', 'Georgia'),
    FontOption('Courier New', 'Courier New'),
    FontOption('Times New Roman', 'Times New Roman'),
    FontOption('Comic Sans MS', 'Comic Sans MS'),
    FontOption('Trebuchet MS', 'Trebuchet MS'),
    FontOption('Arial', 'Arial'),
    FontOption('Impact', 'Impact'),
    FontOption('Sakura', 'Fredoka'),
    FontOption('Medieval', 'Cinzel'),
    FontOption('8Bit', 'BitCustom'),
    FontOption('Vampyre', 'Tangerine'),
    FontOption('Buka Bird', 'Buka Bird'),
    FontOption('Buse', 'Buse'),
    FontOption('Correction Tape', 'Correction Tape'),
    FontOption('Third Street (Только англ. буквы)', 'Third Street'),
    FontOption('Rhombic', 'Rhombic'),
    FontOption('Kom Post', 'Kom Post'),
    FontOption('Blast Hollow', 'Blast Hollow'),
  ];

  int _selectedBadgeIndex = 0;
  late int _originalBadgeIndex;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _selectedFeaturedServerId = widget.user.featuredServerId;
    _selectedAvatarDecorationId = widget.user.fkAvatarDecoration;
    _initialGuildTagServerId = widget.user.serverTag?.serverId;
    _initialGuildTag = widget.user.serverTag;
    _selectedGuildTagServerId = _initialGuildTagServerId;
    _selectedGuildTag = _initialGuildTag;
    _loadAvailableGuildTags();
    if (widget.avatarDecorationsBloc != null) {
      _avatarDecorationsBloc = widget.avatarDecorationsBloc;
    } else if (sl.isRegistered<AvatarDecorationsBloc>()) {
      _avatarDecorationsBloc = sl<AvatarDecorationsBloc>()
        ..add(const LoadAvatarDecorations());
      _ownsDecorationsBloc = true;
    }
    _featuredServerBloc = FeaturedServerBloc(
      sl<ServerRepository>(),
      sl<MembersRepository>(),
    );
    if (widget.user.id != null) {
      _featuredServerBloc.add(LoadFeaturedServerChoices(widget.user.id!));
    }
    _displayNameCtrl = TextEditingController(
      text: widget.user.displayName ?? '',
    );
    _usernameCtrl = TextEditingController(text: widget.user.username ?? '');
    _aboutMeCtrl = TextEditingController(text: widget.user.aboutMe ?? '');
    _dateOfBirthCtrl = TextEditingController(
      text: BirthDateInput.display(widget.user.dateOfBirth),
    );
    _myThinkCtrl = TextEditingController(text: widget.user.myThink ?? '');

    _originalBannerColor = ColorService.parseColor(widget.user.bannerColor);
    _bannerColor = _originalBannerColor;

    _originalMainProfileColor = ColorService.parseColor(
      widget.user.bageMainColor,
    );
    _mainProfileColor = _originalMainProfileColor;

    _originalAdditionalProfileColor = ColorService.parseColor(
      widget.user.bageAdditionalColor,
    );
    _additionalProfileColor = _originalAdditionalProfileColor;

    _selectedFont = widget.user.fontUsername ?? '';

    _originalBadgeIndex = -1;
    _selectedBadgeIndex = -1;

    if (widget.user.badges != null && widget.user.badges!.isNotEmpty) {
      if (widget.user.mainBadge != null) {
        _originalBadgeIndex = widget.user.badges!.indexWhere(
          (b) => b.badge?.id == widget.user.mainBadge!.id,
        );
        _selectedBadgeIndex = _originalBadgeIndex;
      }
    }
    _errorSubscription = context.read<ProfileBloc>().errorStream.listen((
      failure,
    ) {
      if (!mounted) return;
      CustomToast.open(
        context: context,
        icon: CupertinoIcons.clear,
        color: AppColors.errorRed,
        message: failure.message,
      );
      setState(() => _isSaving = false); // Разблокируем кнопку
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _shakeController.dispose();
    _errorSubscription.cancel();
    _featuredServerBloc.close();
    if (_ownsDecorationsBloc) {
      _avatarDecorationsBloc?.close();
    }
    _displayNameCtrl.dispose();
    _usernameCtrl.dispose();
    _aboutMeCtrl.dispose();
    _dateOfBirthCtrl.dispose();
    _myThinkCtrl.dispose();
    super.dispose();
  }

  int? get _currentSelectedBadgeId {
    if (_selectedBadgeIndex == -1) {
      return null;
    }

    if (widget.user.badges != null &&
        _selectedBadgeIndex >= 0 &&
        _selectedBadgeIndex < widget.user.badges!.length) {
      return widget.user.badges![_selectedBadgeIndex].badge?.id;
    }

    return null;
  }

  bool get _hasGuildTagChange =>
      _selectedGuildTagServerId != _initialGuildTagServerId;

  bool get _hasProfileFieldChanges {
    return _displayNameCtrl.text != (widget.user.displayName ?? '') ||
        _usernameCtrl.text != (widget.user.username ?? '') ||
        _aboutMeCtrl.text != (widget.user.aboutMe ?? '') ||
        _dateOfBirthCtrl.text !=
            BirthDateInput.display(widget.user.dateOfBirth) ||
        _myThinkCtrl.text != (widget.user.myThink ?? '') ||
        _isAvatarDeleted ||
        _isBannerDeleted ||
        _newAvatarFile != null ||
        _newBannerFile != null ||
        _bannerColor.toARGB32() != _originalBannerColor.toARGB32() ||
        _mainProfileColor.toARGB32() != _originalMainProfileColor.toARGB32() ||
        _additionalProfileColor.toARGB32() !=
            _originalAdditionalProfileColor.toARGB32() ||
        _selectedFont != (widget.user.fontUsername ?? '') ||
        _currentSelectedBadgeId != widget.user.fkMainBadge ||
        _selectedFeaturedServerId != widget.user.featuredServerId ||
        _selectedAvatarDecorationId != widget.user.fkAvatarDecoration;
  }

  bool get _hasChanges => _hasProfileFieldChanges || _hasGuildTagChange;

  Future<void> _loadAvailableGuildTags() async {
    if (!sl.isRegistered<GuildTagRepository>()) return;
    setState(() => _loadingGuildTags = true);
    final result = await sl<GuildTagRepository>().getUserTags(
      forceRefresh: true,
    );
    if (!mounted) return;
    result.fold(
      (_) => setState(() => _loadingGuildTags = false),
      (data) {
        final shouldSyncInitial = !_hasGuildTagChange;
        setState(() {
          _loadingGuildTags = false;
          _availableGuildTags = data.availableTags;
          if (shouldSyncInitial) {
            _initialGuildTagServerId = data.activeServerId;
            _initialGuildTag = data.activeTag;
            _selectedGuildTagServerId = data.activeServerId;
            _selectedGuildTag = data.activeTag;
          }
        });
      },
    );
  }

  AvatarDecoration? _resolveSelectedDecoration(
    List<AvatarDecoration> decorations,
  ) {
    final id = _selectedAvatarDecorationId;
    if (id == null || id <= 0) return null;
    for (final item in decorations) {
      if (item.id == id) return item;
    }
    if (widget.user.fkAvatarDecoration == id) {
      return widget.user.resolvedAvatarDecoration;
    }
    return null;
  }

  Widget _buildAvatarDecorationsSection() {
    final bloc = _avatarDecorationsBloc;
    if (bloc == null) return const SizedBox.shrink();
    final previewAvatarFile = _isAvatarDeleted ? null : _newAvatarFile;
    final previewAvatarUrl = _isAvatarDeleted ? null : widget.user.urlAvatar;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('УКРАШЕНИЕ АВАТАРА', style: _sectionTitleStyle()),
          const SizedBox(height: 12),
          BlocBuilder<AvatarDecorationsBloc, AvatarDecorationsState>(
            bloc: bloc,
            builder: (context, state) {
              if (state.isLoading && state.decorations.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CupertinoActivityIndicator()),
                );
              }
              final decorations = state.decorations;
              final itemCount = 1 + decorations.length;

              return GridView.builder(
                key: const ValueKey('avatar_decorations_grid'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: itemCount,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.05,
                ),
                itemBuilder: (context, index) {
                  final decoration = index == 0 ? null : decorations[index - 1];
                  final isSelected =
                      _selectedAvatarDecorationId == decoration?.id;
                  return _buildDecorationCard(
                    decoration: decoration,
                    isSelected: isSelected,
                    avatarFile: previewAvatarFile,
                    avatarUrl: previewAvatarUrl,
                    onTap: () {
                      setState(() {
                        _selectedAvatarDecorationId = decoration?.id;
                      });
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDecorationCard({
    required AvatarDecoration? decoration,
    required bool isSelected,
    required UploadFile? avatarFile,
    required String? avatarUrl,
    required VoidCallback onTap,
  }) {
    final title = decoration?.name.isNotEmpty == true
        ? decoration!.name
        : 'Без украшения';

    return GestureDetector(
      key: ValueKey('avatar_decoration_option_${decoration?.id ?? 'none'}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.blurple.withValues(alpha: 0.16)
              : AppColors.lightGrey,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? AppColors.blurple
                : AppColors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  BuildAvatar(
                    url: avatarFile != null ? null : avatarUrl,
                    file: avatarFile,
                    decorationUrl: decoration?.imageUrl,
                    wh: 58,
                    size: 28,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  CupertinoIcons.check_mark_circled_solid,
                  color: AppColors.blurple,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMedia(bool isAvatar) async {
    final files = await MediaPickerBottomSheet.open(
      context: context,
      type: RequestType.image,
      onlyInitialType: true,
      allowMultiple: false,
    );

    if (files != null && files.isNotEmpty && mounted) {
      if (isAvatar) {
        final croppedFile = await AvatarCropScreen.open(
          context,
          file: files.first,
        );

        setState(() {
          _newAvatarFile = croppedFile;
          _isAvatarDeleted = false;
        });
      } else {
        final croppedFile = await BannerCropModal.open(
          context,
          file: files.first,
        );

        setState(() {
          _newBannerFile = croppedFile;
          _isBannerDeleted = false;
        });
      }
    }
  }

  void _triggerUnsavedExitAttempt() {
    HapticFeedback.heavyImpact();
    _highlightTimer?.cancel();
    if (!_highlightSaveButton) {
      setState(() => _highlightSaveButton = true);
    }
    _shakeController.forward(from: 0);
    _highlightTimer = Timer(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() => _highlightSaveButton = false);
    });
  }

  void _resetChanges() {
    if (_isSaving || !_hasChanges) return;
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    _highlightTimer?.cancel();
    setState(() {
      _displayNameCtrl.text = widget.user.displayName ?? '';
      _usernameCtrl.text = widget.user.username ?? '';
      _aboutMeCtrl.text = widget.user.aboutMe ?? '';
      _dateOfBirthCtrl.text = BirthDateInput.display(widget.user.dateOfBirth);
      _myThinkCtrl.text = widget.user.myThink ?? '';
      _newAvatarFile = null;
      _isAvatarDeleted = false;
      _newBannerFile = null;
      _isBannerDeleted = false;
      _bannerColor = _originalBannerColor;
      _mainProfileColor = _originalMainProfileColor;
      _additionalProfileColor = _originalAdditionalProfileColor;
      _selectedFont = widget.user.fontUsername ?? '';
      _selectedBadgeIndex = _originalBadgeIndex;
      _selectedFeaturedServerId = widget.user.featuredServerId;
      _selectedAvatarDecorationId = widget.user.fkAvatarDecoration;
      _selectedGuildTagServerId = _initialGuildTagServerId;
      _selectedGuildTag = _initialGuildTag;
      _highlightSaveButton = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final aboutMeHeight = _calculateAboutMeHeight(context);

    final previewBadge =
        (_selectedBadgeIndex >= 0 &&
            widget.user.badges != null &&
            _selectedBadgeIndex < widget.user.badges!.length)
        ? widget.user.badges![_selectedBadgeIndex].badge
        : null;

    return PopScope(
      canPop: _allowPop || (!_hasChanges && !_isSaving),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_hasChanges && !_isSaving) {
          _triggerUnsavedExitAttempt();
        }
      },
      child: CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            FocusScope.of(context).unfocus();
          },
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 6.0,
                ),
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
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: LivePreviewDelegate(
                            displayName: _displayNameCtrl.text,
                            username: _usernameCtrl.text,
                            aboutMe: _aboutMeCtrl.text,
                            myThink: _myThinkCtrl.text,
                            avatarFile: _isAvatarDeleted
                                ? null
                                : _newAvatarFile,
                            avatarUrl: _isAvatarDeleted
                                ? null
                                : widget.user.urlAvatar,
                            avatarDecorationUrl: _resolveSelectedDecoration(
                              _avatarDecorationsBloc?.state.decorations ??
                                  const [],
                            )?.imageUrl,
                            bannerFile: _isBannerDeleted
                                ? null
                                : _newBannerFile,
                            bannerUrl: _isBannerDeleted
                                ? null
                                : widget.user.pathBanner,
                            bannerColor: _bannerColor,
                            mainColor: _mainProfileColor,
                            additionalColor: _additionalProfileColor,
                            badge: previewBadge,
                            aboutMeHeight: aboutMeHeight,
                            onAvatarTap: () => _pickMedia(true),
                            onBannerTap: () => _pickMedia(false),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildTextField(
                                  label: 'Отображаемое имя',
                                  controller: _displayNameCtrl,
                                  placeholder: 'Имя',
                                  maxLength: 30,
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Имя пользователя',
                                  controller: _usernameCtrl,
                                  placeholder: 'username',
                                  prefix: '@',
                                  maxLength: 20,
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'О себе',
                                  controller: _aboutMeCtrl,
                                  placeholder: 'Расскажите о себе',
                                  maxLines: 4,
                                  maxLength: 200,
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Дата рождения (необязательно)',
                                  controller: _dateOfBirthCtrl,
                                  placeholder: 'ДД.ММ.ГГГГ',
                                  maxLength: 10,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [
                                    BirthDateInputFormatter(),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                _buildTextField(
                                  label: 'Мои мысли',
                                  controller: _myThinkCtrl,
                                  placeholder: 'Что у вас на уме?',
                                  maxLines: 2,
                                  maxLength: 90,
                                ),
                                const SizedBox(height: 16),
                                _buildDropdown(
                                  label: 'Отображаемый значок',
                                  value: previewBadge?.name ?? 'Не выбран',
                                  onTap: _showBadgePicker,
                                ),
                                const SizedBox(height: 16),
                                BlocBuilder<
                                  FeaturedServerBloc,
                                  FeaturedServerState
                                >(
                                  bloc: _featuredServerBloc,
                                  builder: (context, state) {
                                    final selected =
                                        _selectedFeaturedServerId == null
                                        ? null
                                        : state.choices
                                                  .where(
                                                    (server) =>
                                                        server.id ==
                                                        _selectedFeaturedServerId,
                                                  )
                                                  .firstOrNull ??
                                              (_selectedFeaturedServerId ==
                                                      widget
                                                          .user
                                                          .featuredServerId
                                                  ? widget.user.featuredServer
                                                  : null);
                                    return _buildFeaturedServerField(
                                      selected,
                                      state,
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                _buildGuildTagField(),
                              ],
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(child: SectionDivider()),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('АВАТАР', style: _sectionTitleStyle()),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildActionButton(
                                        title: 'Изменить',
                                        icon: CupertinoIcons.photo,
                                        color: AppColors.blurple,
                                        onTap: () => _pickMedia(true),
                                      ),
                                    ),
                                    if (!_isAvatarDeleted &&
                                        (widget.user.urlAvatar.isNotEmpty ==
                                                true ||
                                            _newAvatarFile != null)) ...[
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _buildActionButton(
                                          title: 'Удалить',
                                          icon: CupertinoIcons.trash,
                                          color: AppColors.errorRed,
                                          onTap: () => setState(() {
                                            _newAvatarFile = null;
                                            _isAvatarDeleted = true;
                                          }),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_avatarDecorationsBloc != null) ...[
                          SliverToBoxAdapter(child: SectionDivider()),
                          SliverToBoxAdapter(
                            child: _buildAvatarDecorationsSection(),
                          ),
                        ],
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('БАННЕР', style: _sectionTitleStyle()),
                                const SizedBox(height: 12),
                                _buildColorPickerField(
                                  label: 'Цвет фона (если нет изображения)',
                                  selectedColor: _bannerColor,
                                  onColorSelected: (c) =>
                                      setState(() => _bannerColor = c),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildActionButton(
                                        title: 'Изменить',
                                        icon: CupertinoIcons.photo_on_rectangle,
                                        color: AppColors.blurple,
                                        onTap: () => _pickMedia(false),
                                      ),
                                    ),
                                    if (!_isBannerDeleted &&
                                        (widget.user.pathBanner?.isNotEmpty ==
                                                true ||
                                            _newBannerFile != null)) ...[
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _buildActionButton(
                                          title: 'Удалить',
                                          icon: CupertinoIcons.trash,
                                          color: AppColors.errorRed,
                                          onTap: () => setState(() {
                                            _newBannerFile = null;
                                            _isBannerDeleted = true;
                                          }),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Рекомендуется 350×150 и больше. Максимум 10 МБ.',
                                  style: AppText.lowTextStyle.copyWith(
                                    color: AppColors.greyple,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SectionDivider()),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'СТИЛЬ ПРОФИЛЯ',
                                  style: _sectionTitleStyle(),
                                ),
                                const SizedBox(height: 12),
                                _buildDropdown(
                                  label: 'Шрифт имени пользователя',
                                  value: _getFontLabel(_selectedFont),
                                  onTap: _showFontPicker,
                                ),
                                const SizedBox(height: 16),
                                _buildColorPickerField(
                                  label: 'Основной цвет профиля',
                                  selectedColor: _mainProfileColor,
                                  onColorSelected: (c) =>
                                      setState(() => _mainProfileColor = c),
                                ),
                                const SizedBox(height: 16),
                                _buildColorPickerField(
                                  label: 'Дополнительный цвет профиля',
                                  selectedColor: _additionalProfileColor,
                                  onColorSelected: (c) => setState(
                                    () => _additionalProfileColor = c,
                                  ),
                                ),
                                const SizedBox(height: 80),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const CustomBackButton(positioned: 15),
              BlocListener<ProfileBloc, ProfileState>(
                listener: (context, state) {
                  if (_isSaving &&
                      state is ProfileLoaded &&
                      state.saveSucceeded) {
                    if (!state.loadingFields.contains('save_profile')) {
                      setState(() {
                        _isSaving = false;
                        _allowPop = true;
                      });
                      Navigator.of(context).pop();
                    }
                  }
                },
                child: BlocBuilder<ProfileBloc, ProfileState>(
                  builder: (context, state) {
                    final isLoading =
                        _isSaving ||
                        (state is ProfileLoaded &&
                            state.loadingFields.contains('save_profile'));
                    final canInteract = _hasChanges && !isLoading;

                    return Positioned(
                      left: 20,
                      right: 20,
                      bottom: 20,
                      child: Row(
                        children: [
                          if (_hasChanges) ...[
                            CupertinoButton(
                              key: const ValueKey(
                                'edit_profile_reset_button',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 15,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              color: AppColors.actionGrey,
                              onPressed: isLoading ? null : _resetChanges,
                              child: Text(
                                'Сбросить',
                                style: TextStyle(
                                  color: isLoading
                                      ? AppColors.greyple
                                      : AppColors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: AnimatedBuilder(
                              animation: _shakeController,
                              builder: (context, child) {
                                final progress = _shakeController.value;
                                final offsetX = progress == 0
                                    ? 0.0
                                    : math.sin(progress * math.pi * 6) *
                                          (1 - progress) *
                                          10.0;
                                return Transform.translate(
                                  offset: Offset(offsetX, 0),
                                  child: child,
                                );
                              },
                              child: AnimatedScale(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutBack,
                                scale: _highlightSaveButton ? 1.035 : 1.0,
                                child: AnimatedContainer(
                                  key: const ValueKey(
                                    'edit_profile_save_highlight',
                                  ),
                                  duration: const Duration(milliseconds: 180),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: _highlightSaveButton
                                          ? AppColors.white
                                          : CupertinoColors.transparent,
                                      width: 2,
                                    ),
                                    boxShadow: _highlightSaveButton
                                        ? [
                                            BoxShadow(
                                              color: AppColors.blurple
                                                  .withValues(alpha: 0.72),
                                              blurRadius: 20,
                                              spreadRadius: 2,
                                            ),
                                          ]
                                        : _hasChanges
                                        ? [
                                            BoxShadow(
                                              color: CupertinoColors.black
                                                  .withValues(alpha: 0.25),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 200),
                                    opacity: canInteract || isLoading
                                        ? 1.0
                                        : 0.5,
                                    child: CupertinoButton.filled(
                                      key: const ValueKey(
                                        'edit_profile_save_button',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 15,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      onPressed: canInteract
                                          ? _saveProfile
                                          : null,
                                      child: isLoading
                                          ? const SizedBox(
                                              height: 20,
                                              width: 20,
                                              child: CupertinoActivityIndicator(
                                                color: CupertinoColors.white,
                                              ),
                                            )
                                          : Text(
                                              _hasChanges
                                                  ? 'Сохранить'
                                                  : 'Сохранить изменения',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_hasChanges || _isSaving) return;

    if (isReservedEveryoneName(_usernameCtrl.text)) {
      _showToast(kReservedEveryoneUsernameError);
      return;
    }

    String? dateOfBirth;
    try {
      dateOfBirth = BirthDateInput.normalize(_dateOfBirthCtrl.text);
    } on FormatException catch (error) {
      _showToast(error.message);
      return;
    }

    setState(() => _isSaving = true); // 🎯 Блокируем повторные нажатия

    GuildTag? savedServerTag = _selectedGuildTag;
    if (_hasGuildTagChange && sl.isRegistered<GuildTagRepository>()) {
      final equipResult = await sl<GuildTagRepository>().equipUserTag(
        _selectedGuildTagServerId,
      );
      if (!mounted) return;
      final failed = equipResult.fold((failure) {
        setState(() => _isSaving = false);
        _showToast(failure.message);
        return true;
      }, (data) {
        savedServerTag = data.activeTag;
        _initialGuildTagServerId = data.activeServerId;
        _selectedGuildTagServerId = data.activeServerId;
        _selectedGuildTag = data.activeTag;
        return false;
      });
      if (failed) return;
    }

    if (!_hasProfileFieldChanges) {
      final updatedUser = widget.user.copyWith(
        serverTag: savedServerTag,
        clearServerTag: savedServerTag == null,
      );
      if (sl.isRegistered<UserRepository>()) {
        sl<UserRepository>().setCurrentUser(updatedUser);
      }
      context.read<ProfileBloc>().add(UpdateCurrentUser(updatedUser));
      if (mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
      return;
    }

    // 1. Создаем копию пользователя с обновленными текстовыми и цветовыми данными
    final updateUser = widget.user.copyWith(
      displayName: _displayNameCtrl.text,
      username: _usernameCtrl.text,
      aboutMe: _aboutMeCtrl.text,
      dateOfBirth: dateOfBirth,
      clearDateOfBirth: dateOfBirth == null,
      changeDateOfBirth:
          _dateOfBirthCtrl.text !=
          BirthDateInput.display(widget.user.dateOfBirth),
      myThink: _myThinkCtrl.text,
      fontUsername: _selectedFont,
      bageMainColor: _mainProfileColor.toHex(),
      bageAdditionalColor: _additionalProfileColor.toHex(),
      bannerColor: _bannerColor.toHex(),
      fkMainBadge: _currentSelectedBadgeId,
      fkAvatarDecoration: _selectedAvatarDecorationId,
      avatarDecoration: _resolveSelectedDecoration(
        _avatarDecorationsBloc?.state.decorations ?? const [],
      ),
      clearAvatarDecoration: _selectedAvatarDecorationId == null,
      changeAvatarDecoration:
          _selectedAvatarDecorationId != widget.user.fkAvatarDecoration,
      featuredServerId: _selectedFeaturedServerId,
      clearFeaturedServer: _selectedFeaturedServerId == null,
      changeFeaturedServer:
          _selectedFeaturedServerId != widget.user.featuredServerId,
      serverTag: savedServerTag,
      clearServerTag: savedServerTag == null,
      fileAvatar: _newAvatarFile,
      fileBanner: _newBannerFile,
      deleteAvatar: _isAvatarDeleted,
      deleteBanner: _isBannerDeleted,
    );

    // 3. Отправляем событие в Bloc с флагом загрузки 'save_profile'
    context.read<ProfileBloc>().add(
      UpdateProfile(updateUser, loadingField: 'save_profile'),
    );
  }

  Widget _buildGuildTagField() {
    final selectedTag = _selectedGuildTag;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Тег сервера',
          style: AppText.mediumTextStyle.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        CupertinoButton(
          key: const ValueKey('guild_tag_picker'),
          padding: EdgeInsets.zero,
          onPressed: _loadingGuildTags ? null : _showGuildTagPicker,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.actionGrey,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                if (_loadingGuildTags)
                  const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: CupertinoActivityIndicator(radius: 9),
                  )
                else if (selectedTag != null) ...[
                  GuildTagChip(tag: selectedTag, interactive: false),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    selectedTag != null
                        ? (selectedTag.serverName ?? 'Сервер #${selectedTag.serverId}')
                        : 'Без тега',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mediumTextStyle.copyWith(
                      color: selectedTag != null
                          ? AppColors.white
                          : AppColors.greyple,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_right,
                  color: AppColors.greyple,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showGuildTagPicker() async {
    final picked = await GuildTagPickerSheet.show(
      context,
      availableTags: _availableGuildTags,
      selectedServerId: _selectedGuildTagServerId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedGuildTag = picked.tag;
      _selectedGuildTagServerId = picked.tag?.serverId;
    });
  }

  void _showBadgePicker() {
    final badges = widget.user.badges;
    if (badges == null) {
      _showToast("У вас пока нет значков");
      return;
    }

    if (badges.isEmpty) {
      _showToast("У вас пока нет значков");
      return;
    }
    final List<ActionItem> actions = [];

    actions.add(
      ActionItem(
        icon: CupertinoIcons.xmark,
        label: 'Без значка',
        color: AppColors.greyple,
        onTap: () {
          setState(() {
            _selectedBadgeIndex = -1;
          });
        },
      ),
    );

    // 🎯 2. Добавляем все доступные значки пользователя
    if (widget.user.badges != null) {
      for (int i = 0; i < widget.user.badges!.length; i++) {
        final badge = widget.user.badges![i].badge;
        if (badge != null) {
          actions.add(
            ActionItem(
              icon: CupertinoIcons.star_fill,
              label: badge.name ?? 'Без названия',
              color: AppColors.white,
              onTap: () {
                setState(() {
                  _selectedBadgeIndex = i;
                });
              },
            ),
          );
        }
      }
    }

    ActionBottomSheet.show(
      context,
      title: 'Выберите отображаемый значок',
      actions: actions,
    );
  }

  Widget _serverAvatar(Server server, {double size = 32}) {
    final path = server.pathAvatar;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: size,
        height: size,
        child: path == null || path.isEmpty
            ? ColoredBox(
                color: AppColors.actionGrey,
                child: Icon(
                  CupertinoIcons.person_3_fill,
                  size: size * 0.6,
                  color: AppColors.white,
                ),
              )
            : CachedNetworkImage(
                imageUrl: Domain.resolveImageUrl(path),
                fit: BoxFit.cover,
                errorWidget: (_, _, _) =>
                    Icon(CupertinoIcons.person_3_fill, color: AppColors.white),
              ),
      ),
    );
  }

  Widget _buildFeaturedServerField(
    Server? selected,
    FeaturedServerState state,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Сервер в профиле',
        style: AppText.mediumTextStyle.copyWith(
          color: AppColors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      CupertinoButton(
        key: const ValueKey('featured_server_picker'),
        padding: EdgeInsets.zero,
        onPressed: state.loading ? null : _showFeaturedServerPicker,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.divider, width: 0.5),
          ),
          child: Row(
            children: [
              if (selected != null) ...[
                _serverAvatar(selected),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  selected?.name ??
                      (state.loading ? 'Загрузка серверов…' : 'Не выбран'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                  ),
                ),
              ),
              Icon(
                CupertinoIcons.chevron_down,
                color: AppColors.greyple,
                size: 18,
              ),
            ],
          ),
        ),
      ),
      if (state.error != null) ...[
        const SizedBox(height: 6),
        CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => _featuredServerBloc.add(
            LoadFeaturedServerChoices(widget.user.id ?? 0),
          ),
          child: Text(
            'Не удалось загрузить серверы. Повторить',
            style: AppText.lowTextStyle.copyWith(color: AppColors.errorRed),
          ),
        ),
      ],
    ],
  );

  void _showFeaturedServerPicker() {
    final actions = <ActionItem>[
      ActionItem(
        icon: CupertinoIcons.xmark,
        label: 'Не показывать сервер',
        onTap: () => setState(() => _selectedFeaturedServerId = null),
      ),
      for (final server in _featuredServerBloc.state.choices)
        ActionItem(
          icon: CupertinoIcons.person_3_fill,
          leading: _serverAvatar(server),
          label: server.name ?? 'Сервер',
          onTap: () => setState(() => _selectedFeaturedServerId = server.id),
        ),
    ];
    ActionBottomSheet.show(
      context,
      title: 'Сервер в профиле',
      actions: actions,
    );
  }

  void _showFontPicker() {
    // 🎯 Генерируем список действий из наших шрифтов
    final List<ActionItem> actions = _availableFonts.map((font) {
      return ActionItem(
        icon: CupertinoIcons.textformat,
        label: font.label,
        color: AppColors.white,
        onTap: () {
          setState(() {
            _selectedFont = font.value;
          });
        },
      );
    }).toList();

    ActionBottomSheet.show(context, title: 'Выберите шрифт', actions: actions);
  }

  String _getFontLabel(String value) {
    final font = _availableFonts.firstWhere(
      (f) => f.value == value,
      orElse: () => const FontOption('Стандартный', ''),
    );
    return font.label;
  }

  void _showColorPicker(
    BuildContext context,
    Color currentColor,
    ValueChanged<Color> onColorSelected,
  ) {
    Color tempColor = currentColor;
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.mainBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: AppColors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              'Выберите цвет',
              style: AppText.highTextStyle.copyWith(color: AppColors.white),
            ),
            const SizedBox(height: 16),

            // 🎯 ИСПРАВЛЕНИЕ: Добавляем Padding и немного уменьшаем высоту области
            SizedBox(
              height: 300,
              child: ColorPicker(
                pickerColor: tempColor,
                onColorChanged: (color) => tempColor = color,
                pickerAreaHeightPercent: 0.7,
                displayThumbColor: true,
                enableAlpha: false,
                labelTypes: const [],
                pickerAreaBorderRadius: BorderRadius.circular(8),
              ),
            ),

            Row(
              children: [
                Expanded(
                  child: CupertinoButton(
                    color: AppColors.actionGrey,
                    borderRadius: BorderRadius.circular(12),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'Отмена',
                      style: TextStyle(color: AppColors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CupertinoButton.filled(
                    borderRadius: BorderRadius.circular(12),
                    onPressed: () {
                      onColorSelected(tempColor);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Выбрать'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showToast(String message) {
    CustomToast.open(
      context: context,
      icon: CupertinoIcons.clear,
      message: message,
    );
  }

  TextStyle _sectionTitleStyle() => AppText.lowTextStyle.copyWith(
    color: AppColors.greyple,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
  );

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    required String placeholder,
    required int maxLength,
    String? prefix,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              style: AppText.mediumTextStyle.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 8),
            Text(
              "${controller.text.length}/$maxLength",
              style: AppText.lowTextStyle.copyWith(color: AppColors.grey),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CupertinoTextField(
          controller: controller,
          placeholder: placeholder,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          inputFormatters:
              inputFormatters ??
              (maxLines > 1 ? [MaxLinesInputFormatter(maxLines)] : null),
          onChanged: (_) => setState(() {}),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.divider, width: 0.5),
          ),
          prefix: prefix != null
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    prefix,
                    style: TextStyle(color: AppColors.greyple),
                  ),
                )
              : null,
        ),
      ],
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.mediumTextStyle.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.actionGrey,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.divider, width: 0.5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                  ),
                ),
                Icon(
                  CupertinoIcons.chevron_down,
                  color: AppColors.greyple,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildColorPickerField({
    required String label,
    required Color selectedColor,
    required ValueChanged<Color> onColorSelected,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.mediumTextStyle.copyWith(
            color: AppColors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () =>
              _showColorPicker(context, selectedColor, onColorSelected),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.actionGrey,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.divider, width: 0.5),
            ),
            child: Row(
              children: [
                // 🎯 Визуальное отображение текущего цвета
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selectedColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.divider, width: 1),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Выбрать цвет',
                  style: AppText.mediumTextStyle.copyWith(
                    color: AppColors.white,
                  ),
                ),
                const Spacer(),
                Icon(
                  CupertinoIcons.chevron_right,
                  color: AppColors.greyple,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(vertical: 10),
      borderRadius: BorderRadius.circular(8),
      color: color.withValues(alpha: 0.15),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(
            title,
            style: AppText.mediumTextStyle.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  double _calculateAboutMeHeight(BuildContext context) {
    if (_aboutMeCtrl.text.isEmpty) return 0;

    // 🎯 Стиль должен ТОЧНО совпадать с тем, что в LivePreviewDelegate
    final textSpan = TextSpan(
      text: _aboutMeCtrl.text,
      style: AppText.lowTextStyle.copyWith(
        color: AppColors.white.withValues(alpha: 0.95),
        height: 1.4,
        fontWeight: FontWeight.w600,
      ),
    );

    final screenWidth = MediaQuery.of(context).size.width;

    // 🎯 Расчет доступной ширины:
    // 16 (left Positioned) + 16 (right Positioned) + 8 (padding left) + 8 (padding right) = 48
    final availableWidth = screenWidth - 48;

    final textPainter = TextPainter(
      text: textSpan,
      maxLines: 4,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: availableWidth);

    // 🎯 Расчет итоговой высоты:
    // 12 (SizedBox сверху) + 8 (padding top) + 8 (padding bottom) + 2 (небольшой запас на рендеринг шрифтов) = 30
    return textPainter.height + 30;
  }
}
