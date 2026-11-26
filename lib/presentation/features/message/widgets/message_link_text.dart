import 'package:disalive/app/theme/app_theme.dart';
import 'package:disalive/domain/services/message_formatting.dart';
import 'package:disalive/presentation/widgets/message_editing_controller.dart';
import 'package:disalive/presentation/features/chat/channel_mention.dart';
import 'package:disalive/presentation/features/chat/user_mention.dart';
import 'package:disalive/presentation/features/profile/user_profile_screen.dart';
import 'package:disalive/presentation/utils/ui/emoji_text_parser.dart';
import 'package:disalive/presentation/widgets/link_opener.dart';
import 'package:disalive/presentation/widgets/modals/confirmation_modal.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';

/// Текст сообщения с пользовательскими эмодзи и нажимаемыми ссылками.
class MessageLinkText extends StatefulWidget {
  const MessageLinkText({
    super.key,
    required this.text,
    required this.style,
    this.reserveWidth,
    this.onChannelTap,
    this.maxLines,
    this.overflow,
    this.emojiSize = 20,
    this.preview = false,
  });

  final String text;
  final TextStyle style;
  final double? reserveWidth;
  final ValueChanged<int>? onChannelTap;
  final int? maxLines;
  final TextOverflow? overflow;
  final double emojiSize;
  final bool preview;

  @override
  State<MessageLinkText> createState() => _MessageLinkTextState();
}

class _MessageLinkTextState extends State<MessageLinkText> {
  static final RegExp _urlPattern = RegExp(
    r'(?:https?://|www\.)[^\s<>"\x27]+|(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,}(?:[/?#][^\s<>"\x27]*)?',
    caseSensitive: false,
  );
  static final RegExp _trailingPunctuation = RegExp(r'[.,!?;:)\]]+$');

  final List<TapGestureRecognizer> _recognizers = [];
  late List<InlineSpan> _spans;

  @override
  void initState() {
    super.initState();
    _rebuildSpans();
  }

  @override
  void didUpdateWidget(covariant MessageLinkText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.style != widget.style ||
        oldWidget.onChannelTap != widget.onChannelTap ||
        oldWidget.emojiSize != widget.emojiSize ||
        oldWidget.preview != widget.preview) {
      _rebuildSpans();
    }
  }

  void _rebuildSpans() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
    final parsed = MessageFormatting.parse(widget.text);
    final points = <int>{
      0,
      parsed.text.length,
      for (final r in parsed.ranges) ...[r.start, r.end],
    };
    final sorted = points.toList()..sort();
    _spans = [];
    for (var i = 0; i < sorted.length - 1; i++) {
      final start = sorted[i];
      final end = sorted[i + 1];
      final active = parsed.ranges
          .where((r) => r.start <= start && r.end >= end)
          .toList();
      final quote = parsed.ranges
          .where((r) => r.format == MessageFormat.quote && r.start == start)
          .firstOrNull;
      if (!widget.preview && quote != null) {
        final inside = <MessageTextRange>[
          for (final r in parsed.ranges)
            if (r.format != MessageFormat.quote &&
                r.start < quote.end &&
                r.end > quote.start)
              MessageTextRange(
                (r.start - quote.start).clamp(0, quote.end - quote.start),
                (r.end - quote.start).clamp(0, quote.end - quote.start),
                r.format,
                r.data,
              ),
        ];
        final source = MessageFormatting.serializeMarkdown(
          parsed.text.substring(quote.start, quote.end),
          inside,
        );
        _spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _MessageQuote(
              text: source,
              style: widget.style,
              emojiSize: widget.emojiSize,
              onChannelTap: widget.onChannelTap,
            ),
          ),
        );
        while (i + 1 < sorted.length && sorted[i + 1] < quote.end) {
          i++;
        }
        continue;
      }
      var style = widget.style;
      for (final r in active) {
        style = messageFormatStyle(style, r.format);
      }
      final text = parsed.text.substring(start, end);
      if (active.any((r) => r.format == MessageFormat.spoiler)) {
        if (widget.preview) {
          _spans.add(TextSpan(text: '[Скрытый текст]', style: widget.style));
        } else {
          _spans.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: _MessageSpoiler(
                text: MessageFormatting.serializeMarkdown(text, [
                  for (final r in active)
                    if (r.format != MessageFormat.spoiler)
                      MessageTextRange(0, text.length, r.format, r.data),
                ]),
                style: style,
                emojiSize: widget.emojiSize,
              ),
            ),
          );
        }
        continue;
      }
      if (widget.preview) {
        _spans.addAll(
          EmojiTextParser.parse(
            text,
            baseTextStyle: style,
            emojiSize: widget.emojiSize,
            animateEmoji: false,
          ),
        );
        continue;
      }
      final link = active
          .where((r) => r.format == MessageFormat.link)
          .firstOrNull;
      final date = active
          .where((r) => r.format == MessageFormat.date)
          .firstOrNull;
      if (link != null && _safeUrl(link.data)) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => LinkOpener.confirmAndOpen(context, link.data!);
        _recognizers.add(recognizer);
        final linkStyle = style.copyWith(color: AppColors.linkBlue);
        for (final part in EmojiTextParser.parse(
          text,
          baseTextStyle: linkStyle,
          emojiSize: widget.emojiSize,
        )) {
          if (part is WidgetSpan) {
            _spans.add(
              WidgetSpan(
                alignment: part.alignment,
                child: GestureDetector(
                  onTap: recognizer.onTap,
                  child: part.child,
                ),
              ),
            );
          } else if (part is TextSpan) {
            _spans.add(
              TextSpan(
                text: part.text,
                style: linkStyle,
                recognizer: recognizer,
              ),
            );
          }
        }
      } else if (date != null && DateTime.tryParse(date.data ?? '') != null) {
        final recognizer = TapGestureRecognizer()
          ..onTap = () => showConfirmationDialog(
            context,
            title: 'Дата',
            description: DateTime.parse(
              date.data!,
            ).toLocal().toString().substring(0, 16),
            confirmText: 'Закрыть',
            cancelText: null,
            icon: CupertinoIcons.calendar,
          );
        _recognizers.add(recognizer);
        _spans.add(TextSpan(text: text, style: style, recognizer: recognizer));
      } else if (active.any((r) => r.format == MessageFormat.code)) {
        _spans.add(TextSpan(text: text, style: style));
      } else {
        _spans.addAll(_plainSpans(text, style));
      }
    }
  }

  bool _safeUrl(String? url) {
    final uri = Uri.tryParse(url ?? '');
    return uri != null &&
        ['https', 'http'].contains(uri.scheme) &&
        uri.host.isNotEmpty;
  }

  List<InlineSpan> _plainSpans(String text, TextStyle style) {
    final spans = <InlineSpan>[];
    final matches =
        <
          ({
            int start,
            int end,
            String text,
            String? url,
            int? channelId,
            String? username,
          })
        >[];
    if (widget.onChannelTap != null) {
      for (final mention in ChannelMention.findAll(text)) {
        matches.add((
          start: mention.start,
          end: mention.end,
          text: '#${mention.name}',
          url: null,
          channelId: mention.chatId,
          username: null,
        ));
      }
    }
    for (final mention in UserMention.findAll(text)) {
      matches.add((
        start: mention.start,
        end: mention.end,
        text: '@${mention.username}',
        url: null,
        channelId: null,
        username: mention.username,
      ));
    }
    for (final match in _urlPattern.allMatches(text)) {
      if (match.start > 0 &&
          RegExp(r'[a-zA-Z0-9_@/.-]').hasMatch(text[match.start - 1])) {
        continue;
      }
      final candidate = match.group(0)!;
      final urlText = candidate.replaceFirst(_trailingPunctuation, '');
      if (urlText.isEmpty) continue;
      final target =
          urlText.startsWith(RegExp(r'https?://', caseSensitive: false))
          ? urlText
          : 'https://$urlText';
      final uri = Uri.tryParse(target);
      if (uri == null || uri.host.isEmpty) continue;
      matches.add((
        start: match.start,
        end: match.start + urlText.length,
        text: urlText,
        url: target,
        channelId: null,
        username: null,
      ));
    }
    matches.sort((a, b) => a.start.compareTo(b.start));
    var cursor = 0;
    for (final match in matches) {
      if (match.start < cursor) continue;
      if (match.start > cursor) {
        spans.addAll(
          EmojiTextParser.parse(
            text.substring(cursor, match.start),
            baseTextStyle: style,
            emojiSize: widget.emojiSize,
          ),
        );
      }
      if (match.username != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: GestureDetector(
              key: ValueKey('user_mention_${match.username}_${match.start}'),
              onTap: () =>
                  UserProfileScreen.open(context, username: match.username!),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.blurple,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: AppColors.onBlurple.withValues(alpha: 0.4),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  match.text,
                  style: style.copyWith(color: AppColors.onBlurple),
                ),
              ),
            ),
          ),
        );
      } else {
        final recognizer = TapGestureRecognizer()
          ..onTap = match.channelId != null
              ? () => widget.onChannelTap?.call(match.channelId!)
              : () => LinkOpener.confirmAndOpen(context, match.url!);
        _recognizers.add(recognizer);
        final linkStyle = style.copyWith(
          color: AppColors.linkBlue,
          decoration: TextDecoration.underline,
        );
        if (match.channelId != null) {
          for (final part in EmojiTextParser.parse(
            match.text,
            baseTextStyle: linkStyle,
            emojiSize: widget.emojiSize,
          )) {
            if (part is WidgetSpan) {
              spans.add(
                WidgetSpan(
                  alignment: part.alignment,
                  child: GestureDetector(
                    onTap: () => widget.onChannelTap?.call(match.channelId!),
                    child: part.child,
                  ),
                ),
              );
            } else if (part is TextSpan) {
              spans.add(
                TextSpan(
                  text: part.text,
                  style: linkStyle,
                  recognizer: recognizer,
                ),
              );
            }
          }
        } else {
          spans.add(
            TextSpan(
              text: match.text,
              style: linkStyle,
              recognizer: recognizer,
            ),
          );
        }
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.addAll(
        EmojiTextParser.parse(
          text.substring(cursor),
          baseTextStyle: style,
          emojiSize: widget.emojiSize,
        ),
      );
    }
    return spans;
  }

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        ..._spans,
        if (widget.reserveWidth != null)
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: SizedBox(width: widget.reserveWidth),
          ),
      ],
    ),
    textWidthBasis: TextWidthBasis.longestLine,
    maxLines: widget.maxLines,
    overflow: widget.overflow,
  );
}

class _MessageQuote extends StatelessWidget {
  const _MessageQuote({
    required this.text,
    required this.style,
    required this.emojiSize,
    this.onChannelTap,
  });
  final String text;
  final TextStyle style;
  final double emojiSize;
  final ValueChanged<int>? onChannelTap;
  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * 0.62,
    ),
    margin: const EdgeInsets.symmetric(vertical: 4),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: AppColors.white.withValues(alpha: 0.08),
      border: Border(left: BorderSide(color: AppColors.linkBlue, width: 3)),
      borderRadius: BorderRadius.circular(4),
    ),
    child: MessageLinkText(
      text: text,
      style: style,
      emojiSize: emojiSize,
      onChannelTap: onChannelTap,
    ),
  );
}

class _MessageSpoiler extends StatefulWidget {
  const _MessageSpoiler({
    required this.text,
    required this.style,
    required this.emojiSize,
  });
  final String text;
  final TextStyle style;
  final double emojiSize;
  @override
  State<_MessageSpoiler> createState() => _MessageSpoilerState();
}

class _MessageSpoilerState extends State<_MessageSpoiler> {
  bool revealed = false;
  @override
  void didUpdateWidget(covariant _MessageSpoiler oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) revealed = false;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => revealed = !revealed),
    child: revealed
        ? MessageLinkText(
            text: widget.text,
            style: widget.style.copyWith(
              backgroundColor: AppColors.transparent,
            ),
            emojiSize: widget.emojiSize,
          )
        : Semantics(
            label: 'Скрытый текст. Нажмите, чтобы показать',
            button: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.greyple.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '••••••',
                style: widget.style.copyWith(color: AppColors.greyple),
              ),
            ),
          ),
  );
}
