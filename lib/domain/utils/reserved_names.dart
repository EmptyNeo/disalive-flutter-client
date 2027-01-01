const String kReservedEveryoneRoleError =
    'Имя роли "everyone" зарезервировано';
const String kReservedEveryoneUsernameError =
    'Имя пользователя "everyone" зарезервировано';

/// Returns true if [value] matches the reserved `everyone` identifier
/// (case-insensitive, ignoring whitespace and any leading `@` characters).
bool isReservedEveryoneName(String value) =>
    value.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase() == 'everyone';
