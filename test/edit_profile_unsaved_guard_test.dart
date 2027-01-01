import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:disalive/app/di/di.dart';
import 'package:disalive/domain/enums/entity_type.dart';
import 'package:disalive/domain/enums/server_type.dart';
import 'package:disalive/domain/failures/failures.dart';
import 'package:disalive/domain/models/member.dart';
import 'package:disalive/domain/models/server.dart';
import 'package:disalive/domain/models/user.dart';
import 'package:disalive/domain/repositories/members_repository.dart';
import 'package:disalive/domain/repositories/server_repository.dart';
import 'package:disalive/presentation/features/profile/bloc/profile_bloc.dart';
import 'package:disalive/presentation/features/profile/edit_profile_screen.dart';
import 'package:disalive/presentation/navigation/swipe_to_dismiss_route.dart';
import 'package:disalive/presentation/widgets/custom_back_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeServerRepository implements ServerRepository {
  @override
  Future<Either<Failure, List<Server>>> getFeaturedServerChoices(
    int ownerId,
  ) async => const Right([]);

  @override
  Future<Either<Failure, List<Server>>> get({
    bool isPublic = false,
    ServerType? category,
    String? query,
  }) async => const Right([]);

  @override
  List<Server> getCached() => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMembersRepository implements MembersRepository {
  @override
  Future<Either<Failure, List<Member>>> get(
    int entityId,
    EntityType entityType,
  ) async => const Right([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileBloc extends Cubit<ProfileState> implements ProfileBloc {
  final StreamController<Failure> _errors =
      StreamController<Failure>.broadcast();

  _FakeProfileBloc(UserModel user) : super(ProfileLoaded(user));

  @override
  Stream<Failure> get errorStream => _errors.stream;

  @override
  void add(ProfileEvent event) {}

  @override
  Future<void> close() async {
    await _errors.close();
    return super.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'EditProfileScreen blocks back button & swipe when dirty, highlights save, and allows exit after reset',
    (tester) async {
      await sl.reset();
      sl.registerSingleton<ServerRepository>(_FakeServerRepository());
      sl.registerSingleton<MembersRepository>(_FakeMembersRepository());

      const user = UserModel(
        id: 1,
        displayName: 'Исходное имя',
        username: 'neo',
        aboutMe: '',
        myThink: '',
      );
      final profileBloc = _FakeProfileBloc(user);

      await tester.pumpWidget(
        BlocProvider<ProfileBloc>.value(
          value: profileBloc,
          child: CupertinoApp(
            home: CupertinoPageScaffold(
              child: Builder(
                builder: (context) => Center(
                  child: CupertinoButton(
                    onPressed: () {
                      SwipeToDismissRoute.push<void>(
                        context,
                        (_) => BlocProvider<ProfileBloc>.value(
                          value: profileBloc,
                          child: const EditProfileScreen(user: user),
                        ),
                      );
                    },
                    child: const Text('Открыть редактирование'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // 1. Открываем экран редактирования профиля.
      await tester.tap(find.text('Открыть редактирование'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);
      expect(
        find.byKey(const ValueKey('edit_profile_reset_button')),
        findsNothing,
      );

      // 2. Без изменений кнопка назад спокойно закрывает экран.
      await tester.tap(find.byType(CustomBackButton));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsNothing);

      // 3. Открываем снова и вносим изменение в поле «Отображаемое имя».
      await tester.tap(find.text('Открыть редактирование'));
      await tester.pumpAndSettle();
      final displayNameField = find.byType(CupertinoTextField).first;
      await tester.enterText(displayNameField, 'Новое имя');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('edit_profile_reset_button')),
        findsOneWidget,
      );

      // 4. Попытка выйти по кнопке «Назад» заблокирована, кнопка «Сохранить» выделяется.
      await tester.tap(find.byType(CustomBackButton));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(EditProfileScreen), findsOneWidget);

      final highlightBox = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('edit_profile_save_highlight')),
      );
      final decoration = highlightBox.decoration! as BoxDecoration;
      expect(decoration.boxShadow, isNotNull);
      expect(decoration.boxShadow!.first.blurRadius, greaterThanOrEqualTo(20));

      // Ждём завершения таймера подсветки.
      await tester.pump(const Duration(milliseconds: 1000));

      // 5. Попытка выйти свайпом вправо тоже заблокирована и снова выделяет кнопку.
      await tester.fling(
        find.byType(EditProfileScreen),
        const Offset(300, 0),
        900,
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(EditProfileScreen), findsOneWidget);

      final highlightAfterSwipe = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('edit_profile_save_highlight')),
      );
      final swipeDecoration = highlightAfterSwipe.decoration! as BoxDecoration;
      expect(
        swipeDecoration.boxShadow!.first.blurRadius,
        greaterThanOrEqualTo(20),
      );
      await tester.pump(const Duration(milliseconds: 1000));

      // 6. Нажатие «Сбросить» откатывает изменения и снова разрешает выход.
      await tester.tap(find.byKey(const ValueKey('edit_profile_reset_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('edit_profile_reset_button')),
        findsNothing,
      );
      expect(find.text('Исходное имя'), findsWidgets);

      await tester.tap(find.byType(CustomBackButton));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsNothing);

      await profileBloc.close();
    },
  );
}
