import 'package:uuid/uuid.dart';
import '../../core/database/database_helper.dart';
import '../models/task_item.dart';

class TaskRepository {
  final DatabaseHelper _dbHelper;
  final _uuid = const Uuid();

  TaskRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<List<TaskItem>> list({bool? done}) async {
    final db = await _dbHelper.database;
    String? where;
    List<Object?>? args;
    if (done != null) {
      where = 'is_done = ?';
      args = [done ? 1 : 0];
    }
    final rows = await db.query(
      'tasks',
      where: where,
      whereArgs: args,
      orderBy: 'is_done ASC, priority DESC, due_at ASC, updated_at DESC',
    );
    return rows.map(TaskItem.fromMap).toList();
  }

  Future<TaskItem> create({
    required String title,
    String description = '',
    int? dueAt,
    int priority = 1,
    String? noteId,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final task = TaskItem(
      id: _uuid.v4(),
      title: title,
      description: description,
      dueAt: dueAt,
      priority: priority,
      noteId: noteId,
      createdAt: now,
      updatedAt: now,
    );
    await db.insert('tasks', task.toMap());
    return task;
  }

  Future<TaskItem> update(TaskItem task) async {
    final db = await _dbHelper.database;
    final updated =
        task.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
    await db.update('tasks', updated.toMap(),
        where: 'id = ?', whereArgs: [task.id]);
    return updated;
  }

  Future<void> delete(String id) async {
    final db = await _dbHelper.database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [id]);
  }

  Future<TaskItem> toggleDone(TaskItem task) async {
    return update(task.copyWith(isDone: !task.isDone));
  }
}
