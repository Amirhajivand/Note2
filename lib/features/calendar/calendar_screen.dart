import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../app/app_state.dart';
import '../../core/utils/calendar_utils.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late Jalali _focused;
  Map<String, List<Map<String, dynamic>>> _holidays = {};

  @override
  void initState() {
    super.initState();
    _focused = Jalali.now();
    _loadHolidays();
  }

  Future<void> _loadHolidays() async {
    try {
      final raw = await rootBundle.loadString('assets/data/iran_holidays.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _holidays = data.map((k, v) => MapEntry(
            k,
            List<Map<String, dynamic>>.from(
              (v as List).map((e) => Map<String, dynamic>.from(e as Map)),
            )));
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isFa = state.locale.languageCode == 'fa';
    final useJalali = state.calendarType == 'jalali';
    final scheme = Theme.of(context).colorScheme;

    final year = _focused.year;
    final month = _focused.month;
    final monthLen = _focused.monthLength;
    final first = Jalali(year, month, 1);
    // shamsi weekDay: 1=Sat ... 7=Fri in some versions; check package
    final startOffset = first.weekDay % 7; // approximate grid start

    final holidaysThisMonth =
        _holidays['$year']?.where((h) => h['month'] == month).toList() ?? [];

    const monthNamesFa = [
      '',
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    const weekDays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

    return Directionality(
      textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isFa ? 'تقویم' : 'Calendar'),
          actions: [
            TextButton(
              onPressed: () {
                state.setSetting(
                  'calendar_type',
                  useJalali ? 'gregorian' : 'jalali',
                );
              },
              child: Text(useJalali
                  ? (isFa ? 'میلادی' : 'Gregorian')
                  : (isFa ? 'شمسی' : 'Jalali')),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () {
                    setState(() {
                      _focused = _focused.month == 1
                          ? Jalali(_focused.year - 1, 12, 1)
                          : Jalali(_focused.year, _focused.month - 1, 1);
                    });
                  },
                ),
                Text(
                  useJalali
                      ? '${monthNamesFa[month]} $year'
                      : CalendarUtils.formatGregorian(_focused.toDateTime()),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () {
                    setState(() {
                      _focused = _focused.month == 12
                          ? Jalali(_focused.year + 1, 1, 1)
                          : Jalali(_focused.year, _focused.month + 1, 1);
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: weekDays
                  .map((d) => Expanded(
                        child: Center(
                          child: Text(d,
                              style: TextStyle(
                                  color: scheme.outline,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemCount: startOffset + monthLen,
              itemBuilder: (_, i) {
                if (i < startOffset) return const SizedBox.shrink();
                final day = i - startOffset + 1;
                final isHoliday = holidaysThisMonth.any((h) => h['day'] == day);
                final isToday = Jalali.now().year == year &&
                    Jalali.now().month == month &&
                    Jalali.now().day == day;
                return Container(
                  decoration: BoxDecoration(
                    color: isToday
                        ? scheme.primaryContainer
                        : isHoliday
                            ? scheme.errorContainer.withValues(alpha: 0.5)
                            : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      '$day',
                      style: TextStyle(
                        fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                        color: isHoliday ? scheme.error : null,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (holidaysThisMonth.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                isFa ? 'تعطیلات این ماه' : 'Holidays',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ...holidaysThisMonth.map(
                (h) => ListTile(
                  dense: true,
                  leading: Icon(Icons.event, color: scheme.error),
                  title: Text(h['title']?.toString() ?? ''),
                  subtitle: Text('${h['day']} ${monthNamesFa[month]}'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              isFa
                  ? 'سال کبیسه: ${CalendarUtils.isJalaliLeap(year) ? "بله" : "خیر"}'
                  : 'Leap year: ${CalendarUtils.isJalaliLeap(year)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
