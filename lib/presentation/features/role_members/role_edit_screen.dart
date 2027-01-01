import 'dart:math' as math;

import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/utils/reserved_names.dart';
import 'package:disalive/presentation/features/members/bloc/members_bloc.dart';
import 'package:disalive/presentation/features/role_members/add_role_members_screen.dart';
import 'package:disalive/presentation/features/role_members/bloc/role_members_bloc.dart';
import 'package:disalive/presentation/features/role_members/role_permission_meta.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_emoji_picker.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_colored_text.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_member_tile.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_permission_tile.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_screen_shell.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_search_field.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/utils/ui/color_hex_extension.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

class RoleEditScreen extends StatefulWidget {
  const RoleEditScreen({
    super.key,
    required this.role,
    required this.entityName,
  });
  final RoleMember role;
  final String entityName;

  static Future<void> open(
    BuildContext context, {
    required RoleMember role,
    required String entityName,
  }) {
    final bloc = context.read<RoleMembersBloc>();
    return SwipeToDismissRoute.push(
      context,
      (_) => BlocProvider.value(
        value: bloc,
        child: RoleEditScreen(role: role, entityName: entityName),
      ),
    );
  }

  @override
  State<RoleEditScreen> createState() => _RoleEditScreenState();
}

class _RoleEditScreenState extends State<RoleEditScreen> {
  late RoleMember _role;
  late TextEditingController _nameController;
  late Map<String, bool> _permissions;
  late Map<String, bool> _initialPermissions;
  late String? _emoji;
  late Color _color;
  late Color _gradientStart;
  late Color _gradientEnd;
  late int _gradientAngle;
  int _colorMode = 0;
  MembersBloc? _membersBloc;
  int _tab = 0;
  String _memberQuery = '';
  bool _saving = false;
  int? _unassigningId;

  bool get _isEveryone => _role.isEveryone;
  RoleMembersBloc get _rolesBloc => context.read<RoleMembersBloc>();
  String get _subtitle =>
      '${widget.entityName} · ${_rolesBloc.entityType == EntityType.server ? 'Сервер' : 'Группа'}';

  bool get _hasPermissionChanges {
    if (_permissions.length != _initialPermissions.length) return true;
    for (final entry in _permissions.entries) {
      if (_initialPermissions[entry.key] != entry.value) return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _role = widget.role;
    _nameController = TextEditingController(text: _role.name ?? '')
      ..addListener(() => setState(() {}));
    _emoji = _role.emoji;
    _color = _parseHex(_role.color) ?? AppColors.blurple;
    _gradientStart = _parseHex(_role.gradientStart) ?? AppColors.blurple;
    _gradientEnd = _parseHex(_role.gradientEnd) ?? const Color(0xFF9B6BFF);
    _gradientAngle = _role.gradientAngle;
    _colorMode = _role.gradientStart != null && _role.gradientEnd != null
        ? 2
        : (_role.color != null ? 1 : 0);
    _permissions = normalizeRolePermissions(
      EntityType.fromString(_role.entityType),
      _role.permissions ?? {},
    );
    _initialPermissions = Map<String, bool>.from(_permissions);
    if (_isEveryone) {
      _tab = 1;
    } else {
      _membersBloc = sl<MembersBloc>()
        ..setupListeners()
        ..add(
          GetMembers(
            entityId:
                _role.entityId ?? context.read<RoleMembersBloc>().entityId,
            entityType: EntityType.fromString(_role.entityType),
          ),
        );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _membersBloc?.close();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;

    if (_isEveryone) {
      setState(() => _saving = true);
      final result = await _rolesBloc.updateRole(
        _role,
        name: 'everyone',
        emoji: null,
        color: null,
        gradientStart: null,
        gradientEnd: null,
        permissions: _permissions,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      result.fold(
        (failure) =>
            CustomToast.open(context: context, message: failure.message),
        (role) => setState(() {
          _role = role;
          _permissions = normalizeRolePermissions(
            EntityType.fromString(role.entityType),
            role.permissions ?? _permissions,
          );
          _initialPermissions = Map<String, bool>.from(_permissions);
        }),
      );
      return;
    }

    final name = _nameController.text.trim();
    if (name.isEmpty && (_emoji?.isEmpty ?? true)) {
      CustomToast.open(
        context: context,
        message: 'У роли должно быть имя или эмодзи',
      );
      return;
    }
    if (isReservedEveryoneName(name)) {
      CustomToast.open(context: context, message: kReservedEveryoneRoleError);
      return;
    }
    final color = _colorMode == 1 ? _color.toHex() : null;
    final gradientStart = _colorMode == 2 ? _gradientStart.toHex() : null;
    final gradientEnd = _colorMode == 2 ? _gradientEnd.toHex() : null;
    setState(() => _saving = true);
    final result = await _rolesBloc.updateRole(
      _role,
      name: name,
      emoji: _emoji,
      color: color,
      gradientStart: gradientStart,
      gradientEnd: gradientEnd,
      gradientAngle: _gradientAngle,
      permissions: _permissions,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) => CustomToast.open(context: context, message: failure.message),
      (role) => setState(() {
        _role = role;
        _initialPermissions = Map<String, bool>.from(_permissions);
      }),
    );
  }

  Future<void> _pickEmoji() async {
    final selected = await RoleEmojiPicker.show(context);
    if (selected != null && mounted) setState(() => _emoji = selected);
  }

  Color? _parseHex(String? hex) {
    if (hex == null ||
        !RegExp(r'^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$').hasMatch(hex)) {
      return null;
    }
    final digits = hex.substring(1);
    final rgb = digits.length == 3
        ? digits.split('').map((digit) => '$digit$digit').join()
        : digits;
    return Color(int.parse('FF$rgb', radix: 16));
  }

  Future<void> _unassign(Member member) async {
    final userId = member.fkUser;
    final roleId = _role.id;
    if (userId == null || roleId == null || _unassigningId != null) return;
    final roleName = _role.name?.trim().isNotEmpty == true
        ? _role.name!.trim()
        : (_role.emoji?.trim().isNotEmpty == true
              ? _role.emoji!.trim()
              : 'Роль');
    final confirmed = await showConfirmationDialog(
      context,
      title: 'Снять роль?',
      description:
          'Вы уверены, что хотите снять роль «$roleName» с участника ${member.user?.getDisplayName ?? 'Участник'}?',
      confirmText: 'Снять роль',
      isDestructive: true,
      icon: CupertinoIcons.minus_circle,
    );
    if (confirmed != true || !mounted || _unassigningId != null) return;
    setState(() => _unassigningId = userId);
    final result = await _rolesBloc.unassignRole(roleId, userId);
    if (!mounted) return;
    setState(() => _unassigningId = null);
    result.fold(
      (failure) => CustomToast.open(context: context, message: failure.message),
      (success) {
        if (success) {
          _membersBloc?.add(
            MemberUpdatedEvent(
              entityId: _rolesBloc.entityId,
              entityType: _rolesBloc.entityType,
              updatedMembers: [member.withoutRole(roleId)],
            ),
          );
        }
      },
    );
  }

  void _openAddMembers() {
    final membersBloc = _membersBloc;
    if (membersBloc == null) return;
    AddRoleMembersScreen.open(
      context,
      role: _role,
      entityName: widget.entityName,
      membersBloc: membersBloc,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isEveryone) {
      return RoleScreenShell(
        title: '@everyone · Права по умолчанию',
        subtitle: _subtitle,
        actionTitle: 'Сохранить',
        onAction: _save,
        actionEnabled: !_saving && _hasPermissionChanges,
        actionLoading: _saving,
        child: _permissionList(),
      );
    }

    final roleName = _nameController.text.trim();
    return RoleScreenShell(
      title: roleName,
      titleSuffix: _emoji?.isNotEmpty == true
          ? RoleEmoji(_emoji, size: 21)
          : null,
      subtitle: _subtitle,
      actionTitle: _tab == 2 ? 'Назначить роль' : 'Сохранить',
      onAction: _tab == 2 ? _openAddMembers : _save,
      actionEnabled: !_saving,
      actionLoading: _saving,
      child: Column(
        children: [
          _tabs(),
          const SizedBox(height: 14),
          Expanded(
            child: switch (_tab) {
              0 => _appearance(),
              1 => _permissionList(),
              _ => _members(),
            },
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    const tabs = ['Внешний вид', 'Права доступа', 'Управлять участниками'];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: tabs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) => CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          color: _tab == index ? AppColors.blurple : AppColors.actionGrey,
          borderRadius: BorderRadius.circular(12),
          onPressed: () => setState(() => _tab = index),
          child: Text(
            tabs[index],
            style: TextStyle(
              color: _tab == index ? AppColors.onBlurple : AppColors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _appearance() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    children: [
      Text(
        'Название роли',
        style: TextStyle(color: AppColors.greyple, fontSize: 13),
      ),
      const SizedBox(height: 8),
      CupertinoTextField(
        controller: _nameController,
        maxLength: 25,
        placeholder: 'Название роли',
        style: TextStyle(color: AppColors.white),
        decoration: BoxDecoration(
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(13),
        ),
        padding: const EdgeInsets.all(14),
      ),
      const SizedBox(height: 22),
      Text(
        'Цвет ника',
        style: TextStyle(color: AppColors.greyple, fontSize: 13),
      ),
      const SizedBox(height: 8),
      CupertinoSlidingSegmentedControl<int>(
        groupValue: _colorMode,
        children: const {0: Text('Нет'), 1: Text('Цвет'), 2: Text('Градиент')},
        onValueChanged: (value) => setState(() => _colorMode = value ?? 0),
      ),
      if (_colorMode == 1) ...[
        const SizedBox(height: 10),
        _colorField(
          label: 'Цвет роли',
          color: _color,
          onSelected: (color) => setState(() => _color = color),
        ),
      ],
      if (_colorMode == 2) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _colorField(
                label: 'Начало',
                color: _gradientStart,
                onSelected: (color) => setState(() => _gradientStart = color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _colorField(
                label: 'Конец',
                color: _gradientEnd,
                onSelected: (color) => setState(() => _gradientEnd = color),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: AppColors.actionGrey,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Transform.rotate(
                angle: (_gradientAngle - 90) * math.pi / 180,
                child: Icon(
                  CupertinoIcons.arrow_right,
                  color: AppColors.white,
                  size: 23,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'Угол: $_gradientAngle°',
              style: TextStyle(color: AppColors.greyple),
            ),
            Expanded(
              child: CupertinoSlider(
                min: 0,
                max: 360,
                divisions: 36,
                value: _gradientAngle.toDouble(),
                onChanged: (value) =>
                    setState(() => _gradientAngle = value.round()),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 22),
      Text('Эмодзи', style: TextStyle(color: AppColors.greyple, fontSize: 13)),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: CupertinoButton(
                padding: const EdgeInsets.all(14),
                onPressed: _pickEmoji,
                child: Row(
                  children: [
                    if (_emoji?.isNotEmpty == true) ...[
                      IgnorePointer(child: RoleEmoji(_emoji)),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      _emoji?.isNotEmpty == true
                          ? 'Изменить эмодзи'
                          : 'Выбрать эмодзи',
                      style: TextStyle(color: AppColors.greyple),
                    ),
                  ],
                ),
              ),
            ),
            if (_emoji?.isNotEmpty == true)
              CupertinoButton(
                onPressed: () => setState(() => _emoji = null),
                child: Icon(
                  CupertinoIcons.xmark_circle_fill,
                  color: AppColors.iconGrey,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 28),
      Text(
        'Предпросмотр',
        style: TextStyle(color: AppColors.greyple, fontSize: 13),
      ),
      const SizedBox(height: 9),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.lightGrey,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              CupertinoIcons.shield_lefthalf_fill,
              color: AppColors.iconGrey,
              size: 21,
            ),
            const SizedBox(width: 11),
            if (_nameController.text.trim().isNotEmpty)
              Flexible(
                child: RoleColoredText(
                  text: _nameController.text.trim(),
                  role: _previewRole(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.white, fontSize: 15),
                ),
              ),
            if (_emoji?.isNotEmpty == true) ...[
              if (_nameController.text.trim().isNotEmpty)
                const SizedBox(width: 7),
              RoleEmoji(_emoji),
            ],
          ],
        ),
      ),
    ],
  );

  RoleMember _previewRole() => RoleMember(
    color: _colorMode == 1 ? _color.toHex() : null,
    gradientStart: _colorMode == 2 ? _gradientStart.toHex() : null,
    gradientEnd: _colorMode == 2 ? _gradientEnd.toHex() : null,
    gradientAngle: _gradientAngle,
  );

  Widget _colorField({
    required String label,
    required Color color,
    required ValueChanged<Color> onSelected,
  }) => CupertinoButton(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    color: AppColors.actionGrey,
    borderRadius: BorderRadius.circular(12),
    onPressed: () => _showColorPicker(color, onSelected),
    child: Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.divider),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: AppColors.white, fontSize: 14),
          ),
        ),
        Icon(CupertinoIcons.chevron_right, color: AppColors.greyple, size: 16),
      ],
    ),
  );

  Future<void> _showColorPicker(
    Color currentColor,
    ValueChanged<Color> onSelected,
  ) async {
    var selectedColor = currentColor;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (modalContext) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.mainBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: AppColors.white.withValues(alpha: 0.12)),
        ),
        child: SafeArea(
          top: false,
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
              SizedBox(
                height: 300,
                child: ColorPicker(
                  pickerColor: selectedColor,
                  onColorChanged: (color) => selectedColor = color,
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
                      onPressed: () => Navigator.pop(modalContext),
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
                        onSelected(selectedColor);
                        Navigator.pop(modalContext);
                      },
                      child: const Text('Выбрать'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permissionList() => ListView(
    children: [
      for (final meta in rolePermissionsFor(_rolesBloc.entityType))
        RolePermissionTile(
          meta: meta,
          value: _permissions[meta.key] ?? false,
          onChanged: (value) => setState(
            () => _permissions = changeRolePermission(
              _rolesBloc.entityType,
              _permissions,
              meta.key,
              value,
            ),
          ),
        ),
    ],
  );

  Widget _members() => Column(
    children: [
      RoleSearchField(
        placeholder: 'Поиск участников',
        onChanged: (value) =>
            setState(() => _memberQuery = value.trim().toLowerCase()),
      ),
      Expanded(
        child: BlocBuilder<MembersBloc, MembersState>(
          bloc: _membersBloc,
          builder: (context, state) {
            if (state is MembersLoading || state is MembersInitial) {
              return const Center(child: CupertinoActivityIndicator());
            }
            if (state is MembersFailure) {
              return Center(
                child: CupertinoButton(
                  onPressed: () => _membersBloc?.add(
                    GetMembers(
                      entityId: _rolesBloc.entityId,
                      entityType: _rolesBloc.entityType,
                    ),
                  ),
                  child: Text(
                    state.message,
                    style: TextStyle(color: AppColors.greyple),
                  ),
                ),
              );
            }
            final members = (state as MembersLoaded).members
                .where((member) => member.hasRole(_role.id))
                .where((member) {
                  final user = member.user;
                  return (user?.getDisplayName ?? '').toLowerCase().contains(
                        _memberQuery,
                      ) ||
                      (user?.username ?? '').toLowerCase().contains(
                        _memberQuery,
                      );
                })
                .toList();
            if (members.isEmpty) {
              return Center(
                child: Text(
                  _memberQuery.isEmpty
                      ? 'У роли пока нет участников'
                      : 'Участники не найдены',
                  style: TextStyle(color: AppColors.greyple),
                ),
              );
            }
            return ListView.builder(
              itemCount: members.length,
              itemBuilder: (context, index) {
                final member = members[index];
                return Opacity(
                  opacity: _unassigningId == member.fkUser ? 0.5 : 1,
                  child: RoleMemberTile(
                    member: member,
                    onRemove: () => _unassign(member),
                  ),
                );
              },
            );
          },
        ),
      ),
    ],
  );
}
