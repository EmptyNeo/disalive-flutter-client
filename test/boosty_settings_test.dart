import 'package:dartz/dartz.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/avatar_decoration.dart';
import 'package:disalive/domain/models/badge.dart';
import 'package:disalive/domain/models/badge_user.dart';
import 'package:disalive/domain/models/boosty_verification_result.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/avatar_decoration_repository.dart';
import 'package:disalive/domain/repositories/user_repository.dart';
import 'package:disalive/presentation/features/settings/screens/boosty_settings_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserRepository implements UserRepository {
  UserModel? currentUser;
  UserModel? refreshedUser;
  Either<Failure, BoostyVerificationResult> verifyResponse;
  int verifyCalls = 0;
  int getCalls = 0;

  _FakeUserRepository({
    this.currentUser,
    this.refreshedUser,
    required this.verifyResponse,
  });

  @override
  Future<Either<Failure, BoostyVerificationResult>> verifyBoosty() async {
    verifyCalls++;
    return verifyResponse;
  }

  @override
  Future<Either<Failure, UserModel>> get(
    String userType,
    String? username, {
    VoidCallback? onUnauthorized,
  }) async {
    getCalls++;
    if (refreshedUser != null) {
      return Right(refreshedUser!);
    }
    if (currentUser != null) {
      return Right(currentUser!);
    }
    return Left(ClientFailure('No user'));
  }

  @override
  UserModel? getCurrentUser() => currentUser;

  @override
  void setCurrentUser(UserModel user) {
    currentUser = user;
  }

  @override
  void clearCurrentUser() {
    currentUser = null;
  }

  @override
  Future<Either<Failure, bool>> create(
    String email,
    String? displayName,
    String? username,
    String? password,
    String inputCode,
    String? dateOfBirth,
  ) async => const Right(true);

  @override
  Future<Either<Failure, bool>> hasExistingData(
    String? username,
    String? email,
  ) async => const Right(false);

  @override
  Future<Either<Failure, bool>> resetPassword(
    String email,
    String inputCode,
    String newPassword,
    String verifyPassword,
  ) async => const Right(true);

  @override
  Future<Either<Failure, UserModel>> update(UserModel user) async =>
      Right(user);
}

class _FakeAvatarDecorationRepository implements AvatarDecorationRepository {
  int getAvailableCalls = 0;
  bool? lastForceRefresh;

  @override
  Future<Either<Failure, List<AvatarDecoration>>> getAvailable({
    bool forceRefresh = false,
  }) async {
    getAvailableCalls++;
    lastForceRefresh = forceRefresh;
    return const Right([]);
  }

  @override
  List<AvatarDecoration> getCached() => const [];

  @override
  AvatarDecoration? getByIdCached(int? id) => null;

  @override
  void cacheDecorations(Iterable<AvatarDecoration> decorations) {}

  @override
  void clear() {}
}

void main() {
  group('BoostyVerificationResult', () {
    test('parses API payload with top-level message', () {
      final result = BoostyVerificationResult.fromMap({
        'subscribed': true,
        'badgeGranted': true,
        'decorationGranted': true,
        'alreadyHad': false,
        'decorationId': 12,
        'maskedEmail': 'n***@example.com',
        'message': 'Подписка подтверждена! Награды выданы.',
      });

      expect(result.subscribed, isTrue);
      expect(result.badgeGranted, isTrue);
      expect(result.decorationGranted, isTrue);
      expect(result.alreadyHad, isFalse);
      expect(result.decorationId, 12);
      expect(result.maskedEmail, 'n***@example.com');
      expect(result.message, 'Подписка подтверждена! Награды выданы.');
    });
  });

  group('BoostySettingsScreen', () {
    test('hasBoostyBadge detects badge id == 4', () {
      final withoutBadge = UserModel(id: 1, username: 'neo', badges: const []);
      final withListBadge = UserModel(
        id: 1,
        username: 'neo',
        badges: const [
          BadgeUserModel(
            badgeId: 4,
            badge: BadgeModel(id: 4, name: 'Boosty'),
          ),
        ],
      );
      final withMainBadge = UserModel(
        id: 1,
        username: 'neo',
        fkMainBadge: 4,
      );

      expect(BoostySettingsScreen.hasBoostyBadge(withoutBadge), isFalse);
      expect(BoostySettingsScreen.hasBoostyBadge(withListBadge), isTrue);
      expect(BoostySettingsScreen.hasBoostyBadge(withMainBadge), isTrue);
    });

    testWidgets(
      'verifies subscription, updates status, reloads profile and decorations',
      (tester) async {
        final userWithoutBadge = UserModel(
          id: 7,
          username: 'neo',
          displayName: 'Neo',
          badges: const [],
        );
        final userWithBadge = UserModel(
          id: 7,
          username: 'neo',
          displayName: 'Neo',
          badges: const [
            BadgeUserModel(
              badgeId: 4,
              badge: BadgeModel(id: 4, name: 'Подписчик Boosty'),
            ),
          ],
        );

        final userRepo = _FakeUserRepository(
          currentUser: userWithoutBadge,
          refreshedUser: userWithBadge,
          verifyResponse: const Right(
            BoostyVerificationResult(
              subscribed: true,
              badgeGranted: true,
              decorationGranted: true,
              alreadyHad: false,
              decorationId: 9,
              maskedEmail: 'n***@mail.ru',
              message: 'Подписка найдена и подтверждена!',
            ),
          ),
        );
        final decorationRepo = _FakeAvatarDecorationRepository();
        Uri? launchedUri;

        await tester.pumpWidget(
          CupertinoApp(
            home: BoostySettingsScreen(
              userRepository: userRepo,
              avatarDecorationRepository: decorationRepo,
              onLaunchUrl: (uri) async {
                launchedUri = uri;
                return true;
              },
            ),
          ),
        );

        expect(find.text('Поддержка Disalive на Boosty'), findsOneWidget);
        expect(find.text('Не подтверждено'), findsOneWidget);
        expect(find.text('Крылья пламени Boosty'), findsOneWidget);
        expect(find.text('Как работает проверка'), findsOneWidget);

        await tester.tap(find.text('Проверить подписку'));
        await tester.pumpAndSettle();

        expect(userRepo.verifyCalls, 1);
        expect(userRepo.getCalls, 1);
        expect(decorationRepo.getAvailableCalls, 1);
        expect(decorationRepo.lastForceRefresh, isTrue);
        expect(find.text('Подписка активна'), findsOneWidget);
        expect(find.text('Подписка найдена и подтверждена!'), findsOneWidget);
        expect(find.text('Проверенный email: n***@mail.ru'), findsOneWidget);

        await tester.tap(find.text('Поддержать на Boosty'));
        await tester.pump();
        expect(launchedUri, Uri.parse('https://boosty.to/disalive'));
      },
    );

    testWidgets('shows active status initially when user has badge id == 4', (
      tester,
    ) async {
      final userRepo = _FakeUserRepository(
        currentUser: UserModel(
          id: 7,
          username: 'neo',
          badges: const [
            BadgeUserModel(
              badgeId: 4,
              badge: BadgeModel(id: 4, name: 'Подписчик Boosty'),
            ),
          ],
        ),
        verifyResponse: const Right(
          BoostyVerificationResult(subscribed: true),
        ),
      );
      final decorationRepo = _FakeAvatarDecorationRepository();

      await tester.pumpWidget(
        CupertinoApp(
          home: BoostySettingsScreen(
            userRepository: userRepo,
            avatarDecorationRepository: decorationRepo,
          ),
        ),
      );

      expect(find.text('Подписка активна'), findsOneWidget);
    });
  });
}
