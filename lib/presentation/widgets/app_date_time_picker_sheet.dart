import 'package:disalive/app/theme/app_theme.dart';
import 'package:flutter/cupertino.dart';

/// Календарь и время для вставки даты в сообщение.
class AppDateTimePickerSheet extends StatefulWidget {
  const AppDateTimePickerSheet({
    super.key,
    required this.initialDate,
    this.title = 'Дата и время',
    this.confirmLabel = 'Добавить дату',
  });

  final DateTime initialDate;
  final String title;
  final String confirmLabel;

  static Future<DateTime?> show(
    BuildContext context, {
    DateTime? initialDate,
    String title = 'Дата и время',
    String confirmLabel = 'Добавить дату',
  }) {
    return showGeneralDialog<DateTime>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Выбор даты',
      barrierColor: CupertinoColors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => Align(
        alignment: Alignment.bottomCenter,
        child: AppDateTimePickerSheet(
          initialDate: initialDate ?? DateTime.now(),
          title: title,
          confirmLabel: confirmLabel,
        ),
      ),
      transitionBuilder: (context, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    );
  }

  @override
  State<AppDateTimePickerSheet> createState() => _AppDateTimePickerSheetState();
}

class _AppDateTimePickerSheetState extends State<AppDateTimePickerSheet> {
  static const _months = [
    'Январь',
    'Февраль',
    'Март',
    'Апрель',
    'Май',
    'Июнь',
    'Июль',
    'Август',
    'Сентябрь',
    'Октябрь',
    'Ноябрь',
    'Декабрь',
  ];
  static const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
  late DateTime _selected;
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialDate;
    _visibleMonth = DateTime(_selected.year, _selected.month);
  }

  void _changeMonth(int offset) {
    setState(
      () => _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + offset,
      ),
    );
  }

  void _changeTime({int hours = 0, int minutes = 0}) {
    setState(
      () => _selected = _selected.add(Duration(hours: hours, minutes: minutes)),
    );
  }

  String _pad(int value) => value.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final days = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leading = _visibleMonth.weekday - 1;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.glassPanelTop, AppColors.glassPanelBottom],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.divider),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.greyple.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: AppText.highTextStyle.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ),
                      _iconButton(
                        CupertinoIcons.xmark,
                        () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _textButton('«', () => _changeMonth(-12)),
                      _iconButton(
                        CupertinoIcons.chevron_left,
                        () => _changeMonth(-1),
                      ),
                      Expanded(
                        child: Text(
                          '${_months[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                          textAlign: TextAlign.center,
                          style: AppText.mediumTextStyle.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ),
                      _iconButton(
                        CupertinoIcons.chevron_right,
                        () => _changeMonth(1),
                      ),
                      _textButton('»', () => _changeMonth(12)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                          childAspectRatio: 1.15,
                        ),
                    itemCount: 7 + leading + days,
                    itemBuilder: (context, index) {
                      if (index < 7) {
                        return Center(
                          child: Text(
                            _weekdays[index],
                            style: AppText.lowTextStyle.copyWith(
                              color: AppColors.greyple,
                            ),
                          ),
                        );
                      }
                      final day = index - 7 - leading + 1;
                      if (day < 1 || day > days) return const SizedBox.shrink();
                      final selected =
                          _selected.year == _visibleMonth.year &&
                          _selected.month == _visibleMonth.month &&
                          _selected.day == day;
                      return GestureDetector(
                        key: ValueKey('date_day_$day'),
                        onTap: () => setState(
                          () => _selected = DateTime(
                            _visibleMonth.year,
                            _visibleMonth.month,
                            day,
                            _selected.hour,
                            _selected.minute,
                          ),
                        ),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.blurple
                                : AppColors.actionGrey,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$day',
                            style: TextStyle(
                              color: selected
                                  ? AppColors.onBlurple
                                  : AppColors.white,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _timeControl(
                        'Часы',
                        _pad(_selected.hour),
                        () => _changeTime(hours: -1),
                        () => _changeTime(hours: 1),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          ':',
                          style: AppText.highTextStyle.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                      ),
                      _timeControl(
                        'Минуты',
                        _pad(_selected.minute),
                        () => _changeTime(minutes: -1),
                        () => _changeTime(minutes: 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton.filled(
                      key: const ValueKey('app_date_time_picker_save'),
                      onPressed: () => Navigator.of(context).pop(_selected),
                      child: Text(widget.confirmLabel),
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

  Widget _iconButton(IconData icon, VoidCallback onTap) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(36, 36),
    onPressed: onTap,
    child: Icon(icon, size: 18, color: AppColors.white),
  );

  Widget _textButton(String label, VoidCallback onTap) => CupertinoButton(
    padding: EdgeInsets.zero,
    minimumSize: const Size(36, 36),
    onPressed: onTap,
    child: Text(label, style: TextStyle(color: AppColors.white, fontSize: 22)),
  );

  Widget _timeControl(
    String label,
    String value,
    VoidCallback decrement,
    VoidCallback increment,
  ) => Column(
    children: [
      Text(
        label,
        style: AppText.lowTextStyle.copyWith(color: AppColors.greyple),
      ),
      const SizedBox(height: 6),
      Row(
        children: [
          _iconButton(CupertinoIcons.minus, decrement),
          Container(
            width: 42,
            alignment: Alignment.center,
            child: Text(
              value,
              style: AppText.highTextStyle.copyWith(color: AppColors.white),
            ),
          ),
          _iconButton(CupertinoIcons.plus, increment),
        ],
      ),
    ],
  );
}
