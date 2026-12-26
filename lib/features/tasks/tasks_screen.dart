import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../app/app_state.dart';
import '../../core/utils/calendar_utils.dart';

class TasksScreen extends StatelessWidget {
  const TasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isFa = state.locale.languageCode == 'fa';
    return Directionality(
      textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(isFa ? 'وظایف' : 'Tasks')),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _addTask(context, state, isFa),
          child: const Icon(Icons.add),
        ),
        body: state.tasks.isEmpty
            ? Center(child: Text(isFa ? 'وظیفه‌ای ثبت نشده' : 'No tasks'))
            : ListView.builder(
                itemCount: state.tasks.length,
                itemBuilder: (_, i) {
                  final t = state.tasks[i];
                  return CheckboxListTile(
                    value: t.isDone,
                    onChanged: (_) => state.toggleTask(t),
                    title: Text(
                      t.title,
                      style: TextStyle(
                        decoration:
                            t.isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: t.dueAt != null
                        ? Text(
                            state.calendarType == 'jalali'
                                ? CalendarUtils.formatJalali(
                                    DateTime.fromMillisecondsSinceEpoch(
                                        t.dueAt!),
                                    withWeekday: true,
                                  )
                                : CalendarUtils.formatGregorian(
                                    DateTime.fromMillisecondsSinceEpoch(
                                        t.dueAt!),
                                  ),
                          )
                        : null,
                    secondary: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => state.deleteTask(t.id),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _addTask(BuildContext context, AppState state, bool isFa) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isFa ? 'وظیفه جدید' : 'New task'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: isFa ? 'عنوان' : 'Title'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isFa ? 'لغو' : 'Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isFa ? 'افزودن' : 'Add')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await state.addTask(ctrl.text.trim());
    }
  }
}
