import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/models/guild_tag.dart';
import 'package:disalive/domain/repositories/guild_tag_repository.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/features/server/bloc/servers_bloc.dart';
import 'package:disalive/presentation/widgets/guild_tag_chip.dart';
import 'package:disalive/presentation/widgets/link_opener.dart';
import 'package:disalive/presentation/widgets/toasts/custom_toast.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class GuildTagServerCardSheet extends StatefulWidget {
  const GuildTagServerCardSheet({
    super.key,
    required this.serverId,
    this.initialTag,
    this.guildTagRepository,
    this.membersRepository,
  });

  final int serverId;
  final GuildTag? initialTag;
  final GuildTagRepository? guildTagRepository;
  final MembersRepository? membersRepository;

  static Future<void> show(
    BuildContext context, {
    required int serverId,
    GuildTag? initialTag,
  }) {
    if (serverId <= 0) return Future.value();
    return showCupertinoModalPopup<void>(
      context: context,
      builder: (modalContext) => GuildTagServerCardSheet(
        serverId: serverId,
        initialTag: initialTag,
      ),
    );
  }

  static String pluralMembers(int count) {
    final mod100 = count % 100;
    final mod10 = count % 10;
    if (mod100 >= 11 && mod100 <= 14) {
      return '$count участников';
    }
    if (mod10 == 1) {
      return '$count участник';
    }
    if (mod10 >= 2 && mod10 <= 4) {
      return '$count участника';
    }
    return '$count участников';
  }

  @override
  State<GuildTagServerCardSheet> createState() =>
      _GuildTagServerCardSheetState();
}

class _GuildTagServerCardSheetState extends State<GuildTagServerCardSheet> {
  static final RegExp _urlRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>]+)',
    caseSensitive: false,
  );

  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  GuildTagServerCard? _card;
  final List<TapGestureRecognizer> _linkRecognizers = [];

  GuildTagRepository get _guildTagRepository =>
      widget.guildTagRepository ?? sl<GuildTagRepository>();

  MembersRepository get _membersRepository =>
      widget.membersRepository ?? sl<MembersRepository>();

  @override
  void initState() {
    super.initState();
    _loadCard();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _linkRecognizers) {
      r.dispose();
    }
    _linkRecognizers.clear();
  }

  Future<void> _loadCard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final result = await _guildTagRepository.getServerCard(widget.serverId);
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() {
          _isLoading = false;
          _errorMessage = failure.message.isNotEmpty
              ? failure.message
              : 'Не удалось загрузить карточку сервера';
        });
      },
      (card) {
        setState(() {
          _isLoading = false;
          _card = card;
        });
      },
    );
  }

  void _syncProfileServerTag(GuildTag? nextTag) {
    if (sl.isRegistered<UserRepository>()) {
      final userRepo = sl<UserRepository>();
      final current = userRepo.getCurrentUser();
      if (current != null) {
        final updated = current.copyWith(
          serverTag: nextTag,
          clearServerTag: nextTag == null,
        );
        userRepo.setCurrentUser(updated);
        try {
          context.read<ProfileBloc>().add(UpdateCurrentUser(updated));
        } catch (_) {}
      }
    }
  }

  Future<void> _equipOrUnequip(GuildTagServerCard card) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final equipping = !card.isEquipped;
    final result = await _guildTagRepository.equipUserTag(
      equipping ? card.id : null,
    );

    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _isSubmitting = false);
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: AppColors.errorRed,
          message: failure.message,
        );
      },
      (tagsResult) {
        _syncProfileServerTag(tagsResult.activeTag);
        setState(() {
          _isSubmitting = false;
          _card = card.copyWith(isEquipped: equipping);
        });
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.checkmark_alt_circle_fill,
          color: AppColors.green,
          message: equipping
              ? 'Тег сервера установлен в профиль'
              : 'Тег сервера снят с профиля',
        );
      },
    );
  }

  Future<void> _joinServer(GuildTagServerCard card) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final result = await _membersRepository.create(card.id, EntityType.server);
    if (!mounted) return;

    result.fold(
      (failure) {
        setState(() => _isSubmitting = false);
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.exclamationmark_circle_fill,
          color: AppColors.errorRed,
          message: failure.message,
        );
      },
      (_) {
        try {
          context.read<ServersBloc>().add(const GetServers());
        } catch (_) {}
        _guildTagRepository.clearCache();
        setState(() {
          _isSubmitting = false;
          _card = card.copyWith(
            isMember: true,
            memberCount: card.memberCount + 1,
          );
        });
        CustomToast.open(
          context: context,
          icon: CupertinoIcons.checkmark_alt_circle_fill,
          color: AppColors.green,
          message: 'Вы присоединились к серверу ${card.name}',
        );
      },
    );
  }

  List<InlineSpan> _buildDescriptionSpans(String text, TextStyle baseStyle) {
    _disposeRecognizers();
    final spans = <InlineSpan>[];
    var start = 0;

    for (final match in _urlRegex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start), style: baseStyle));
      }
      final rawUrl = match.group(0)!;
      final normalizedUrl = rawUrl.toLowerCase().startsWith('http')
          ? rawUrl
          : 'https://$rawUrl';
      final recognizer = TapGestureRecognizer()
        ..onTap = () => LinkOpener.confirmAndOpen(context, normalizedUrl);
      _linkRecognizers.add(recognizer);

      spans.add(
        TextSpan(
          text: rawUrl,
          style: baseStyle.copyWith(
            color: AppColors.linkBlue,
            decoration: TextDecoration.underline,
            decorationColor: AppColors.linkBlue,
          ),
          recognizer: recognizer,
        ),
      );
      start = match.end;
    }

    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start), style: baseStyle));
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.78;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: BoxDecoration(
          color: AppColors.mainBackground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: AppColors.white.withValues(alpha: 0.12),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: _isLoading
              ? const SizedBox(
                  height: 220,
                  child: Center(child: CupertinoActivityIndicator()),
                )
              : (_errorMessage != null || _card == null)
              ? _buildErrorState()
              : _buildCardContent(_card!),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            CupertinoIcons.exclamationmark_circle,
            color: AppColors.errorRed,
            size: 32,
          ),
          const SizedBox(height: 10),
          Text(
            _errorMessage ?? 'Не удалось загрузить карточку сервера',
            textAlign: TextAlign.center,
            style: AppText.mediumTextStyle.copyWith(
              color: AppColors.white,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 14),
          CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            color: AppColors.blurple,
            borderRadius: BorderRadius.circular(12),
            onPressed: _loadCard,
            child: Text(
              'Повторить',
              style: AppText.mediumTextStyle.copyWith(
                color: CupertinoColors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardContent(GuildTagServerCard card) {
    final effectiveTag = card.serverTag ?? widget.initialTag;
    final accentColor = GuildTagChip.parseTagColor(
      effectiveTag?.color ?? '#0e6ee2',
    );
    final bannerUrl = card.bannerUrl;
    final avatarUrl = card.avatarUrl;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: bannerUrl != null
                    ? CachedNetworkImage(
                        imageUrl: bannerUrl,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) =>
                            _buildFallbackBanner(accentColor),
                      )
                    : _buildFallbackBanner(accentColor),
              ),
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CupertinoColors.white.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 82,
                left: 16,
                child: Container(
                  width: 62,
                  height: 62,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppColors.mainBackground,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: avatarUrl != null
                        ? CachedNetworkImage(
                            imageUrl: avatarUrl,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorWidget: (_, _, _) =>
                                _buildFallbackAvatar(card.name, accentColor),
                          )
                        : _buildFallbackAvatar(card.name, accentColor),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 42, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        card.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.highTextStyle.copyWith(
                          color: AppColors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (effectiveTag != null &&
                        effectiveTag.tag.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      GuildTagChip(tag: effectiveTag, interactive: false),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF3BA55D),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${card.onlineMemberCount} в сети',
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.greyple.withValues(alpha: 0.7),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      GuildTagServerCardSheet.pluralMembers(card.memberCount),
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                if (card.description != null &&
                    card.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  RichText(
                    text: TextSpan(
                      children: _buildDescriptionSpans(
                        card.description!.trim(),
                        AppText.lowTextStyle.copyWith(
                          color: AppColors.white.withValues(alpha: 0.88),
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
                if (card.tags.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: card.tags.map((t) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.actionGrey,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Text(
                          '#$t',
                          style: AppText.lowTextStyle.copyWith(
                            color: AppColors.greyple,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 18),
                _buildFooterAction(card),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackBanner(Color accentColor) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.55),
            accentColor.withValues(alpha: 0.16),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackAvatar(String name, Color accentColor) {
    final letter = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'S';
    return Container(
      width: 56,
      height: 56,
      color: accentColor.withValues(alpha: 0.25),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: AppColors.white,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }

  Widget _buildFooterAction(GuildTagServerCard card) {
    if (!card.isMember && card.isPrivate) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.actionGrey,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              CupertinoIcons.lock_fill,
              size: 15,
              color: AppColors.greyple,
            ),
            const SizedBox(width: 8),
            Text(
              'Приватный сервер — вход по приглашению',
              style: AppText.lowTextStyle.copyWith(
                color: AppColors.greyple,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    final String label;
    final Color bgColor;
    final Color textColor;
    final VoidCallback onPressed;

    if (card.isMember && !card.isEquipped) {
      label = 'Использовать тег';
      bgColor = AppColors.blurple;
      textColor = CupertinoColors.white;
      onPressed = () => _equipOrUnequip(card);
    } else if (card.isMember && card.isEquipped) {
      label = 'Снять тег';
      bgColor = AppColors.actionGrey;
      textColor = AppColors.white;
      onPressed = () => _equipOrUnequip(card);
    } else {
      label = 'Присоединиться к серверу';
      bgColor = AppColors.green;
      textColor = CupertinoColors.white;
      onPressed = () => _joinServer(card);
    }

    return SizedBox(
      width: double.infinity,
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(vertical: 13),
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        onPressed: _isSubmitting ? null : onPressed,
        child: _isSubmitting
            ? CupertinoActivityIndicator(color: textColor, radius: 9)
            : Text(
                label,
                style: AppText.mediumTextStyle.copyWith(
                  color: textColor,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}
