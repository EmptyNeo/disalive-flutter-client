import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/entity_key.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/features/role_members/widgets/role_colored_text.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:flutter/cupertino.dart';
import 'package:shimmer/shimmer.dart';

class RoleMentionMembersSheet extends StatefulWidget {
  const RoleMentionMembersSheet({super.key, required this.role});

  final RoleMember role;

  static Future<void> show(BuildContext context, RoleMember role) async {
    final username = await showCupertinoModalPopup<String>(
      context: context,
      builder: (_) => RoleMentionMembersSheet(role: role),
    );
    if (username != null && context.mounted) {
      UserProfileScreen.open(context, username: username);
    }
  }

  @override
  State<RoleMentionMembersSheet> createState() =>
      _RoleMentionMembersSheetState();
}

class _RoleMentionMembersSheetState extends State<RoleMentionMembersSheet> {
  late final Future<List<Member>> _members = _loadMembers();

  Future<List<Member>> _loadMembers() async {
    final roleId = widget.role.id;
    final entityId = widget.role.entityId;
    if (entityId == null || (!widget.role.isEveryone && roleId == null)) {
      return const [];
    }
    final entityType = EntityType.fromString(widget.role.entityType);
    final repository = sl<MembersRepository>();
    final result = await repository.get(entityId, entityType);
    final members = await result.fold(
      (_) => repository.getCached(
        EntityKey(entityId: entityId, entityType: entityType),
      ),
      (loaded) async => loaded,
    );
    if (widget.role.isEveryone) {
      return members;
    }
    return members.where((member) => member.hasRole(roleId)).toList();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.glassPanelTop, AppColors.glassPanelBottom],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.greyple.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: RoleColoredText(
                        text: widget.role.isEveryone
                            ? '@everyone'
                            : 'Участники роли «${widget.role.mentionLabel}»',
                        role: widget.role,
                        style: AppText.mediumTextStyle.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(32, 32),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Icon(
                        CupertinoIcons.xmark,
                        color: AppColors.iconGrey,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.55,
                ),
                child: FutureBuilder<List<Member>>(
                  future: _members,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Не удалось загрузить участников',
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.greyple,
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return Shimmer.fromColors(
                        baseColor: AppColors.lightGrey,
                        highlightColor: AppColors.mainGrey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            3,
                            (_) => Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 9,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    width: 130,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    final members = snapshot.data!;
                    if (members.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Участников с этой ролью нет',
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.greyple,
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final user = members[index].user;
                        if (user == null) return const SizedBox.shrink();
                        return CupertinoButton(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          onPressed: user.username == null
                              ? null
                              : () => Navigator.of(context).pop(user.username),
                          child: Row(
                            children: [
                              BuildAvatar(
                                url: user.urlAvatar,
                                wh: 32,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  user.getDisplayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.mediumTextStyle.copyWith(
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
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
