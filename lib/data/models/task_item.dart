class TaskItem {
  final String id;
  final String title;
  final String description;
  final int? dueAt;
  final int priority; // 0 low, 1 normal, 2 high
  final bool isDone;
  final String? noteId;
  final int createdAt;
  final int updatedAt;

  const TaskItem({
    required this.id,
    required this.title,
    this.description = '',
    this.dueAt,
    this.priority = 1,
    this.isDone = false,
    this.noteId,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskItem.fromMap(Map<String, dynamic> map) => TaskItem(
        id: map['id'] as String,
        title: map['title'] as String,
        description: map['description'] as String? ?? '',
        dueAt: map['due_at'] as int?,
        priority: map['priority'] as int? ?? 1,
        isDone: (map['is_done'] as int? ?? 0) == 1,
        noteId: map['note_id'] as String?,
        createdAt: map['created_at'] as int,
        updatedAt: map['updated_at'] as int,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'due_at': dueAt,
        'priority': priority,
        'is_done': isDone ? 1 : 0,
        'note_id': noteId,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  TaskItem copyWith({
    String? title,
    String? description,
    int? dueAt,
    bool clearDue = false,
    int? priority,
    bool? isDone,
    String? noteId,
    int? updatedAt,
  }) =>
      TaskItem(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        dueAt: clearDue ? null : (dueAt ?? this.dueAt),
        priority: priority ?? this.priority,
        isDone: isDone ?? this.isDone,
        noteId: noteId ?? this.noteId,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
