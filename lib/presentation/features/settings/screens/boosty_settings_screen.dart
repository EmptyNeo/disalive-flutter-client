import 'package:cached_network_image/cached_network_image.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/data/network/domain.dart';
import 'package:disalive/domain/enums/user_response_type.dart';
import 'package:disalive/domain/models/badge.dart';
import 'package:disalive/domain/models/boosty_verification_result.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/build_avatar.dart';
import 'package:disalive/presentation/widgets/buttons/glass_icon_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

class BoostySettingsScreen extends StatefulWidget {
  static const Color boostyColor = Color(0xFFF15F2C);
  static const String boostyUrl = 'https://boosty.to/disalive';
  static const int boostyBadgeId = 4;
  static const String boostyDecorationPath =
      '/resources/avatar-decorations/boosty-supporter.svg';
  static const String boostyBadgeIconPath = '/resources/badges/support_user.png';

  final UserRepository? userRepository;
  final AvatarDecorationRepository? avatarDecorationRepository;
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  const BoostySettingsScreen({
    super.key,
    this.userRepository,
    this.avatarDecorationRepository,
    this.onLaunchUrl,
  });

  static Future<void> open(BuildContext context) {
    return SwipeToDismissRoute.push(
      context,
      (context) => const BoostySettingsScreen(),
    );
  }

  static bool hasBoostyBadge(UserModel? user) {
    if (user == null) return false;
    if (user.fkMainBadge == boostyBadgeId ||
        user.mainBadge?.id == boostyBadgeId) {
      return true;
    }
    final badges = user.badges;
    if (badges == null) return false;
    return badges.any(
      (b) => b.badgeId == boostyBadgeId || b.badge?.id == boostyBadgeId,
    );
  }

  static BadgeModel? findBoostyBadge(UserModel? user) {
    if (user == null) return null;
    if (user.mainBadge?.id == boostyBadgeId) {
      return user.mainBadge;
    }
    final badges = user.badges;
    if (badges == null) return null;
    for (final entry in badges) {
      if (entry.badgeId == boostyBadgeId || entry.badge?.id == boostyBadgeId) {
        return entry.badge;
      }
    }
    return null;
  }

  @override
  State<BoostySettingsScreen> createState() => _BoostySettingsScreenState();
}

class _BoostySettingsScreenState extends State<BoostySettingsScreen> {
  bool _isVerifying = false;
  bool? _verifiedSubscribed;
  String? _statusMessage;
  bool _statusIsSuccess = false;
  String? _maskedEmail;

  UserRepository get _userRepository =>
      widget.userRepository ?? sl<UserRepository>();

  AvatarDecorationRepository get _avatarDecorationRepository =>
      widget.avatarDecorationRepository ?? sl<AvatarDecorationRepository>();

  UserModel? _resolveCurrentUser(BuildContext context) {
    try {
      final state = context.watch<ProfileBloc>().state;
      if (state is ProfileLoaded) {
        return state.user;
      }
    } catch (_) {
      // ProfileBloc may not be provided in isolated tests.
    }
    return _userRepository.getCurrentUser();
  }

  Future<void> _openBoosty() async {
    final uri = Uri.parse(BoostySettingsScreen.boostyUrl);
    if (widget.onLaunchUrl != null) {
      await widget.onLaunchUrl!(uri);
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _verifySubscription() async {
    if (_isVerifying) return;

    setState(() {
      _isVerifying = true;
      _statusMessage = null;
      _statusIsSuccess = false;
    });

    final result = await _userRepository.verifyBoosty();
    if (!mounted) return;

    await result.fold(
      (failure) async {
        setState(() {
          _isVerifying = false;
          _statusIsSuccess = false;
          _statusMessage = failure.message.isNotEmpty
              ? failure.message
              : 'Не удалось проверить подписку. Попробуйте позже.';
        });
      },
      (BoostyVerificationResult verification) async {
        final fallbackMessage = verification.subscribed
            ? 'Подписка Boosty подтверждена! Награды доступны в вашем профиле.'
            : 'Активная подписка Boosty для вашего email не найдена.';

        setState(() {
          _verifiedSubscribed = verification.subscribed;
          _maskedEmail = verification.maskedEmail;
          _statusIsSuccess = verification.subscribed;
          _statusMessage = verification.message ?? fallbackMessage;
        });

        if (verification.subscribed) {
          await _reloadUserAndDecorations();
        }

        if (mounted) {
          setState(() {
            _isVerifying = false;
          });
        }
      },
    );
  }

  Future<void> _reloadUserAndDecorations() async {
    final freshUserResult = await _userRepository.get(
      UserResponseType.user,
      null,
    );
    freshUserResult.fold((_) {}, (freshUser) {
      _userRepository.setCurrentUser(freshUser);
      if (!mounted) return;
      try {
        context.read<ProfileBloc>().add(UpdateCurrentUser(freshUser));
      } catch (_) {
        // ProfileBloc may not be provided in isolated tests.
      }
    });

    await _avatarDecorationRepository.getAvailable(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    final user = _resolveCurrentUser(context);
    final isSubscribed =
        _verifiedSubscribed ?? BoostySettingsScreen.hasBoostyBadge(user);
    final boostyBadge = BoostySettingsScreen.findBoostyBadge(user);

    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.transparent,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.mainBackground,
              gradient: AppColors.backgroundGradient,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        GlassIconButton(
                          icon: CupertinoIcons.back,
                          size: 36,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Boosty',
                            style: AppText.mediumTextStyle.copyWith(
                              color: AppColors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeroCard(isSubscribed: isSubscribed),
                          const SizedBox(height: 22),
                          _buildSectionTitle('Награды подписчиков'),
                          const SizedBox(height: 10),
                          _buildRewardsSection(
                            user: user,
                            boostyBadge: boostyBadge,
                          ),
                          const SizedBox(height: 22),
                          _buildHowItWorksCard(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppText.lowTextStyle.copyWith(
          color: AppColors.greyple,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _buildHeroCard({required bool isSubscribed}) {
    final statusColor = isSubscribed
        ? AppColors.green
        : AppColors.greyple;
    final statusText = isSubscribed ? 'Подписка активна' : 'Не подтверждено';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.actionGrey,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: BoostySettingsScreen.boostyColor.withValues(alpha: 0.35),
          width: 1,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BoostySettingsScreen.boostyColor.withValues(alpha: 0.14),
            AppColors.actionGrey,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: BoostySettingsScreen.boostyColor.withValues(
                    alpha: 0.18,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: BoostySettingsScreen.boostyColor.withValues(
                      alpha: 0.35,
                    ),
                  ),
                ),
                child: SvgPicture.asset(
                  'assets/icons/boosty.svg',
                  width: 26,
                  height: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Поддержка Disalive на Boosty',
                      style: AppText.mediumTextStyle.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isSubscribed
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.clock,
                            size: 13,
                            color: statusColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusText,
                            style: AppText.lowTextStyle.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Поддержите развитие проекта на Boosty — подписчики получают эксклюзивное украшение аватара и особый значок в профиль.',
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: (_statusIsSuccess
                        ? AppColors.green
                        : BoostySettingsScreen.boostyColor)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (_statusIsSuccess
                          ? AppColors.green
                          : BoostySettingsScreen.boostyColor)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _statusMessage!,
                    style: AppText.lowTextStyle.copyWith(
                      color: AppColors.white,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  if (_maskedEmail != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Проверенный email: $_maskedEmail',
                      style: AppText.lowTextStyle.copyWith(
                        color: AppColors.greyple,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 13),
              color: BoostySettingsScreen.boostyColor,
              borderRadius: BorderRadius.circular(12),
              onPressed: _isVerifying ? null : _verifySubscription,
              child: _isVerifying
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CupertinoActivityIndicator(
                          color: Colors.white,
                          radius: 9,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Проверяем...',
                          style: AppText.mediumTextStyle.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      'Проверить подписку',
                      style: AppText.mediumTextStyle.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: AppColors.mainBackground,
              borderRadius: BorderRadius.circular(12),
              onPressed: _openBoosty,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset(
                    'assets/icons/boosty.svg',
                    width: 16,
                    height: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Поддержать на Boosty',
                    style: AppText.mediumTextStyle.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    CupertinoIcons.arrow_up_right,
                    size: 14,
                    color: AppColors.greyple,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRewardsSection({
    required UserModel? user,
    required BadgeModel? boostyBadge,
  }) {
    final decorationUrl = Domain.resolveImageUrl(
      BoostySettingsScreen.boostyDecorationPath,
    );

    final decorationCard = _buildRewardCard(
      preview: BuildAvatar(
        url: user?.pathImage,
        decorationUrl: decorationUrl,
        wh: 64,
        size: 32,
      ),
      title: 'Крылья пламени Boosty',
      subtitle: 'Украшение аватара',
    );

    final badgeCard = _buildRewardCard(
      preview: _buildBadgePreview(boostyBadge),
      title: boostyBadge?.name?.isNotEmpty == true
          ? boostyBadge!.name!
          : 'Подписчик Boosty',
      subtitle: 'Значок в профиле',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 320) {
          return Column(
            children: [
              decorationCard,
              const SizedBox(height: 10),
              badgeCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: decorationCard),
              const SizedBox(width: 10),
              Expanded(child: badgeCard),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRewardCard({
    required Widget preview,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.actionGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider, width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            height: 76,
            child: Center(child: preview),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.mediumTextStyle.copyWith(
              color: AppColors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadgePreview(BadgeModel? badge) {
    final badgeIconPath = badge?.iconPath?.trim();
    final effectivePath =
        (badgeIconPath != null && badgeIconPath.isNotEmpty)
        ? badgeIconPath
        : BoostySettingsScreen.boostyBadgeIconPath;
    final resolvedUrl = Domain.resolveImageUrl(effectivePath);

    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            BoostySettingsScreen.boostyColor.withValues(alpha: 0.28),
            BoostySettingsScreen.boostyColor.withValues(alpha: 0.1),
          ],
        ),
        border: Border.all(
          color: BoostySettingsScreen.boostyColor.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Center(
        child: resolvedUrl.isNotEmpty
            ? (resolvedUrl.toLowerCase().endsWith('.svg')
                  ? SvgPicture.network(
                      resolvedUrl,
                      width: 40,
                      height: 40,
                      placeholderBuilder: (_) => _buildFallbackBadgeIcon(),
                    )
                  : CachedNetworkImage(
                      imageUrl: resolvedUrl,
                      width: 40,
                      height: 40,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => _buildFallbackBadgeIcon(),
                    ))
            : _buildFallbackBadgeIcon(),
      ),
    );
  }

  Widget _buildFallbackBadgeIcon() {
    return SvgPicture.asset(
      'assets/icons/boosty.svg',
      width: 28,
      height: 28,
    );
  }

  Widget _buildHowItWorksCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.actionGrey,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.info_circle_fill,
                size: 18,
                color: BoostySettingsScreen.boostyColor,
              ),
              const SizedBox(width: 8),
              Text(
                'Как работает проверка',
                style: AppText.mediumTextStyle.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildInfoBullet(
            'Проверка выполняется по email, привязанному к вашему аккаунту Disalive.',
          ),
          const SizedBox(height: 6),
          _buildInfoBullet(
            'Для получения наград нужна активная платная подписка на Disalive на Boosty с тем же email.',
          ),
          const SizedBox(height: 6),
          _buildInfoBullet(
            'После подтверждения значок и украшение аватара сразу появятся в вашем профиле.',
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBullet(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: BoostySettingsScreen.boostyColor,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: AppText.lowTextStyle.copyWith(
              color: AppColors.greyple,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
