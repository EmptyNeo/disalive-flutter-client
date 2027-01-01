import 'package:disalive/presentation/widgets/upload_file_image.dart';
import 'package:disalive/domain/models/upload_file.dart';

import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/server_type.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/repositories/role_member_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_screen_shell.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/features/server/widgets/server_main_role_sheet.dart';
import 'package:disalive/presentation/features/server/widgets/server_tags_field.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/app_selection_sheet.dart';
import 'package:disalive/presentation/widgets/media_picker_bottom_sheet.dart';
import 'package:disalive/presentation/widgets/screens/avatar_crop_screen.dart';
import 'package:disalive/presentation/widgets/screens/banner_crop_screen.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ServerFormScreen extends StatefulWidget {
  const ServerFormScreen({super.key, this.server});

  final Server? server;

  static Future<Server?> open(BuildContext context, {Server? server}) {
    final serversBloc = context.read<ServersBloc>();
    return SwipeToDismissRoute.push<Server>(
      context,
      (_) => BlocProvider.value(
        value: serversBloc,
        child: ServerFormScreen(server: server),
      ),
    );
  }

  @override
  State<ServerFormScreen> createState() => _ServerFormScreenState();
}

class _ServerFormScreenState extends State<ServerFormScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late List<String> _tags;
  late ServerType _category;
  late bool _canInvite;
  late bool _isPrivate;
  late bool _isAdult;
  UploadFile? _avatar;
  UploadFile? _banner;
  bool _deleteBanner = false;
  int? _mainRoleId;
  RoleMember? _mainRole;
  bool _choosingRole = false;
  bool _submitting = false;

  bool get _isEditing => widget.server != null;

  String? get _currentAvatarUrl {
    final path = widget.server?.pathAvatar;
    if (path == null || path.isEmpty) return null;
    final transformed = Domain.transformUrl(path);
    final uri = Uri.tryParse(transformed);
    if (uri == null) return null;
    return uri.hasScheme
        ? transformed
        : Uri.parse(Domain.imageDomain).resolve(transformed).toString();
  }

  String? get _currentBannerUrl {
    if (_deleteBanner || _banner != null) return null;
    final path = widget.server?.pathBanner;
    if (path == null || path.isEmpty) return null;
    final transformed = Domain.transformUrl(path);
    final uri = Uri.tryParse(transformed);
    return uri == null
        ? null
        : uri.hasScheme
        ? transformed
        : Uri.parse(Domain.imageDomain).resolve(transformed).toString();
  }

  bool get _hasBanner => _banner != null || _currentBannerUrl != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.server?.name ?? '')
      ..addListener(() => setState(() {}));
    _descriptionController = TextEditingController(
      text: widget.server?.description ?? '',
    );
    _tags = widget.server?.tags.map((tag) => tag.name).toList() ?? [];
    _category = widget.server?.category ?? ServerType.none;
    _canInvite = (widget.server?.canInvite ?? 1) == 1;
    _isPrivate = widget.server?.isPrivate ?? false;
    _isAdult = widget.server?.isAdult ?? false;
    _mainRoleId = widget.server?.fkMainRole;
    _mainRole = widget.server?.mainRole;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final files = await MediaPickerBottomSheet.open(
      context: context,
      onlyInitialType: true,
      convertToJpg: false,
    );
    if (!mounted || files == null || files.isEmpty) return;
    final cropped = await AvatarCropScreen.open(context, file: files.first);
    if (!mounted || cropped == null) return;
    setState(() => _avatar = cropped);
  }

  Future<void> _pickBanner() async {
    final files = await MediaPickerBottomSheet.open(
      context: context,
      onlyInitialType: true,
      convertToJpg: false,
    );
    if (!mounted || files == null || files.isEmpty) return;
    final file = files.first;
    final inputSize = await file.length();
    if (!mounted) return;
    if (inputSize > 10 * 1024 * 1024) {
      CustomToast.open(
        context: context,
        message: 'Баннер должен быть не больше 10 мб',
      );
      return;
    }
    final cropped = await BannerCropModal.open(context, file: file);
    if (!mounted || cropped == null) return;
    final outputSize = await cropped.length();
    if (!mounted) return;
    if (outputSize > 10 * 1024 * 1024) {
      CustomToast.open(
        context: context,
        message: 'Баннер должен быть не больше 10 мб',
      );
      return;
    }
    setState(() {
      _banner = cropped;
      _deleteBanner = false;
    });
  }

  Widget _bannerImage() {
    final local = _banner;
    if (local != null) {
      return UploadFileImage(
        local,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    final url = _currentBannerUrl;
    if (url != null) {
      return Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => Container(color: AppColors.actionGrey),
      );
    }
    return Container(
      color: AppColors.actionGrey,
      alignment: Alignment.center,
      child: Icon(
        CupertinoIcons.photo_on_rectangle,
        color: AppColors.greyple,
        size: 28,
      ),
    );
  }

  Widget _identityPreview() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle('Предпросмотр'),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: AppColors.mainBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.10)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            AspectRatio(
              aspectRatio: BannerCropModal.aspectRatio,
              child: CupertinoButton(
                key: const ValueKey('server_banner_picker'),
                padding: EdgeInsets.zero,
                onPressed: _pickBanner,
                child: _bannerImage(),
              ),
            ),
            SizedBox(
              height: 58,
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Transform.translate(
                    offset: const Offset(0, -20),
                    child: CupertinoButton(
                      key: const ValueKey('server_avatar_picker'),
                      padding: EdgeInsets.zero,
                      onPressed: _pickAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          BuildAvatar(
                            file: _avatar,
                            url: _avatar == null ? _currentAvatarUrl : null,
                            isGroup: true,
                            wh: 62,
                            size: 30,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: AppColors.actionGrey,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                CupertinoIcons.pencil,
                                size: 13,
                                color: AppColors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _nameController.text.trim().isEmpty
                          ? 'Название сервера'
                          : _nameController.text.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
              ),
            ),
            if (_hasBanner)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    key: const ValueKey('server_banner_remove'),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    color: CupertinoColors.destructiveRed.withValues(
                      alpha: 0.12,
                    ),
                    onPressed: () => setState(() {
                      _banner = null;
                      _deleteBanner = true;
                    }),
                    child: const Text(
                      'Удалить баннер',
                      style: TextStyle(color: CupertinoColors.destructiveRed),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Баннер до 10 мб',
        style: TextStyle(color: AppColors.greyple, fontSize: 12),
      ),
    ],
  );

  Future<void> _chooseCategory() async {
    final selected = await AppSelectionSheet.show<ServerType>(
      context,
      title: 'Категория сервера',
      selectedValue: _category,
      options: [
        for (final type in ServerType.values)
          AppSelectionOption(
            value: type,
            label: type.label,
            icon: _categoryIcon(type),
          ),
      ],
    );
    if (mounted && selected != null) setState(() => _category = selected);
  }

  IconData _categoryIcon(ServerType type) => switch (type) {
    ServerType.none => CupertinoIcons.square_grid_2x2,
    ServerType.games => CupertinoIcons.game_controller,
    ServerType.music => CupertinoIcons.music_note_2,
    ServerType.entertainment => CupertinoIcons.film,
    ServerType.scienceAndTechnology => CupertinoIcons.gear,
    ServerType.education => CupertinoIcons.book,
    ServerType.sports => CupertinoIcons.sportscourt,
  };

  Future<void> _chooseMainRole() async {
    final serverId = widget.server?.id;
    if (serverId == null || _choosingRole) return;
    setState(() => _choosingRole = true);
    final result = await sl<RoleMemberRepository>().get(
      serverId,
      EntityType.server,
    );
    if (!mounted) return;
    setState(() => _choosingRole = false);
    await result.fold(
      (failure) async =>
          CustomToast.open(context: context, message: failure.message),
      (roles) async {
        final selectableRoles = roles.where((r) => !r.isEveryone).toList();
        final selectedId = await ServerMainRoleSheet.show(
          context,
          roles: selectableRoles,
          selectedRoleId: _mainRoleId,
        );
        if (!mounted || selectedId == null) return;
        setState(() {
          _mainRoleId = selectedId == 0 ? null : selectedId;
          _mainRole = selectableRoles
              .where((role) => role.id == _mainRoleId)
              .firstOrNull;
        });
      },
    );
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final repository = sl<ServerRepository>();
    final result = _isEditing
        ? await repository.update(
            widget.server!.id!,
            name,
            description: _descriptionController.text.trim(),
            canInvite: _canInvite ? 1 : 0,
            isPrivate: _isPrivate ? 1 : 0,
            isAdult: _isAdult,
            category: _category,
            fkMainRole: _mainRoleId,
            isSetNullMainRole: _mainRoleId == null,
            avatar: _avatar,
            banner: _banner,
            deleteBanner: _deleteBanner,
            tags: _tags,
          )
        : await repository.create(
            name,
            description: _descriptionController.text.trim(),
            canInvite: _canInvite ? 1 : 0,
            isPrivate: _isPrivate ? 1 : 0,
            isAdult: _isAdult,
            category: _category,
            avatar: _avatar,
            banner: _banner,
            tags: _tags,
          );
    if (!mounted) return;
    setState(() => _submitting = false);
    result.fold(
      (failure) => CustomToast.open(context: context, message: failure.message),
      (server) {
        context.read<ServersBloc>().add(ServerUpserted(server.toMap()));
        Navigator.of(context).pop(server);
      },
    );
  }

  Widget _sectionTitle(String title) => Text(
    title,
    style: TextStyle(
      color: AppColors.greyple,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _setting({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Key key,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(color: AppColors.white, fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(color: AppColors.greyple, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        CupertinoSwitch(key: key, value: value, onChanged: onChanged),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => RoleScreenShell(
    title: _isEditing ? 'Редактировать сервер' : 'Создать сервер',
    subtitle: _isEditing ? (widget.server?.name ?? 'Сервер') : 'Новый сервер',
    actionTitle: _isEditing ? 'Сохранить' : 'Создать сервер',
    onAction: _submit,
    actionEnabled: _nameController.text.trim().isNotEmpty && !_submitting,
    actionLoading: _submitting,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        _identityPreview(),
        const SizedBox(height: 24),
        _sectionTitle('Название сервера'),
        const SizedBox(height: 8),
        CupertinoTextField(
          key: const ValueKey('server_name_field'),
          controller: _nameController,
          maxLength: 30,
          placeholder: 'Название сервера',
          padding: const EdgeInsets.all(14),
          style: TextStyle(color: AppColors.white),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        const SizedBox(height: 22),
        _sectionTitle('Описание сервера'),
        const SizedBox(height: 8),
        CupertinoTextField(
          key: const ValueKey('server_description_field'),
          controller: _descriptionController,
          maxLength: 1000,
          minLines: 3,
          maxLines: 5,
          placeholder: 'Расскажите о сервере',
          padding: const EdgeInsets.all(14),
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(color: AppColors.white),
          decoration: BoxDecoration(
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        const SizedBox(height: 22),
        _sectionTitle('Теги сервера'),
        const SizedBox(height: 8),
        ServerTagsField(
          initialTags: widget.server?.tags ?? const [],
          onChanged: (tags) => _tags = tags,
        ),
        const SizedBox(height: 22),
        _sectionTitle('Категория сервера'),
        const SizedBox(height: 8),
        CupertinoButton(
          key: const ValueKey('server_category_picker'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(13),
          onPressed: _chooseCategory,
          child: Row(
            children: [
              Icon(_categoryIcon(_category), color: AppColors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _category.label,
                  style: TextStyle(color: AppColors.white),
                ),
              ),
              Icon(
                CupertinoIcons.chevron_down,
                color: AppColors.greyple,
                size: 17,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (_isEditing) ...[
          _sectionTitle('Основная роль'),
          const SizedBox(height: 8),
          CupertinoButton(
            key: const ValueKey('server_main_role_picker'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            color: AppColors.actionGrey,
            borderRadius: BorderRadius.circular(13),
            onPressed: _choosingRole ? null : _chooseMainRole,
            child: Row(
              children: [
                Icon(
                  CupertinoIcons.shield_lefthalf_fill,
                  color: AppColors.iconGrey,
                  size: 21,
                ),
                const SizedBox(width: 11),
                if (_mainRoleId == null)
                  Expanded(
                    child: Text(
                      'Без основной роли',
                      style: TextStyle(color: AppColors.white),
                    ),
                  )
                else
                  Expanded(
                    child: Row(
                      children: [
                        if (_mainRole?.name?.trim().isNotEmpty == true)
                          Flexible(
                            child: Text(
                              _mainRole!.name!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: AppColors.white),
                            ),
                          )
                        else if (_mainRole?.emoji?.isNotEmpty != true)
                          Flexible(
                            child: Text(
                              'Роль #$_mainRoleId',
                              style: TextStyle(color: AppColors.white),
                            ),
                          ),
                        if (_mainRole?.emoji?.isNotEmpty == true) ...[
                          if (_mainRole?.name?.trim().isNotEmpty == true)
                            const SizedBox(width: 7),
                          RoleEmoji(_mainRole!.emoji),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(width: 8),
                if (_choosingRole)
                  const CupertinoActivityIndicator()
                else
                  Icon(
                    CupertinoIcons.chevron_down,
                    color: AppColors.greyple,
                    size: 17,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
        ],
        _setting(
          key: const ValueKey('server_can_invite_switch'),
          title: 'Разрешить приглашения пользователей на сервер',
          subtitle:
              'Разрешите участникам приглашать других пользователей на этот сервер',
          value: _canInvite,
          onChanged: (value) => setState(() => _canInvite = value),
        ),
        _setting(
          key: const ValueKey('server_private_switch'),
          title: 'Приватный сервер',
          subtitle: 'В ваш сервер можно будет зайти только по приглашению',
          value: _isPrivate,
          onChanged: (value) => setState(() => _isPrivate = value),
        ),
        _setting(
          key: const ValueKey('server_adult_switch'),
          title: 'Контент для взрослых',
          subtitle: 'Доступ к каналам будет ограничен для несовершеннолетних',
          value: _isAdult,
          onChanged: (value) => setState(() => _isAdult = value),
        ),
      ],
    ),
  );
}
