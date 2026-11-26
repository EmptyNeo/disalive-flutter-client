import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/services/emojis_handler.dart';
import 'package:disalive/presentation/widgets/emoji_widget.dart';
import 'package:disalive/presentation/widgets/emoji_token.dart';
import 'package:flutter/cupertino.dart';

class RoleEmoji extends StatelessWidget {
  const RoleEmoji(this.value, {super.key, this.size = 22});

  final String? value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final token = value?.trim() ?? '';
    if (token.isEmpty) return const SizedBox.shrink();
    final handler = EmojisHandler.instance;
    if (!handler.isInitialized &&
        (token.startsWith(':') ||
            token.startsWith('[') ||
            RegExp(r'^[a-zA-Z0-9_]+:\d+$').hasMatch(token))) {
      return FutureBuilder<void>(
        future: handler.initialize(),
        builder: (context, snapshot) =>
            snapshot.connectionState == ConnectionState.done
            ? _buildResolved(token)
            : SizedBox(width: size, height: size),
      );
    }
    return _buildResolved(token);
  }

  Widget _buildResolved(String token) {
    final serverMatch = RegExp(
      r'^\[(server_[a-z]+):(\d+)\]$',
    ).firstMatch(token) ?? RegExp(r'^(server_[a-z]+):(\d+)$').firstMatch(token);
    final serverNamedMatch = RegExp(
      r'^:(server_[a-z]+)/([a-zA-Z0-9_-]+):$',
    ).firstMatch(token);
    final category = serverMatch?.group(1) ?? serverNamedMatch?.group(1);
    final id = serverMatch?.group(2) ?? serverNamedMatch?.group(2);
    if (category != null && id != null) {
      return EmojiToken(
        category: category,
        id: id,
        token: token,
        size: size,
        style: TextStyle(color: AppColors.white, fontSize: size),
        animate: false,
      );
    }
    final emoji = EmojisHandler.instance.getEmojiByName(token);
    final sheet = emoji?.categoryName == null
        ? null
        : EmojisHandler.instance.getSheetDataByCategory(emoji!.categoryName!);
    if (emoji != null && sheet != null) {
      return EmojiWidget(
        emoji: emoji,
        sheetData: sheet,
        size: size,
        animate: false,
      );
    }
    return Text(
      token,
      style: TextStyle(color: AppColors.white, fontSize: size),
    );
  }
}
