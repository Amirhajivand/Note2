import 'package:flutter/material.dart';
import '../data/models/category.dart';
import '../data/models/note.dart';
import '../data/models/task_item.dart';
import '../data/repositories/category_repository.dart';
import '../data/repositories/note_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/task_repository.dart';

class AppState extends ChangeNotifier {
  final NoteRepository notesRepo;
  final CategoryRepository categoriesRepo;
  final TaskRepository tasksRepo;
  final SettingsRepository settingsRepo;

  AppState({
    NoteRepository? notesRepo,
    CategoryRepository? categoriesRepo,
    TaskRepository? tasksRepo,
    SettingsRepository? settingsRepo,
  })  : notesRepo = notesRepo ?? NoteRepository(),
        categoriesRepo = categoriesRepo ?? CategoryRepository(),
        tasksRepo = tasksRepo ?? TaskRepository(),
        settingsRepo = settingsRepo ?? SettingsRepository();

  List<Note> notes = [];
  List<Note> pinnedNotes = [];
  List<Note> archivedNotes = [];
  List<Note> trashNotes = [];
  List<Category> categories = [];
  List<TaskItem> tasks = [];
  Map<String, String> settings = {};

  bool loading = true;
  String? error;
  String searchQuery = '';
  List<Note> searchResults = [];
  String? selectedCategoryId; // null = all notes (virtual filter)
  bool selectionMode = false;
  final Set<String> selectedIds = {};

  ThemeMode get themeMode {
    switch (settings['theme_mode']) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Locale get locale {
    final code = settings['locale'] ?? 'fa';
    return Locale(code);
  }

  Color get primaryColor {
    final raw = settings['primary_color'] ?? '0xFFE91E63';
    return Color(int.tryParse(raw) ?? 0xFFE91E63);
  }

  String get noteView => settings['note_view'] ?? 'grid';
  String get noteSort => settings['note_sort'] ?? 'updated_desc';
  String get calendarType => settings['calendar_type'] ?? 'jalali';
  double get fontScale =>
      double.tryParse(settings['font_scale'] ?? '1.0') ?? 1.0;

  Future<void> init() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      settings = await settingsRepo.getAll();
      await refreshAll();
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshAll() async {
    categories = await categoriesRepo.list();
    notes =
        await notesRepo.list(sort: noteSort, categoryId: selectedCategoryId);
    pinnedNotes = notes.where((n) => n.isPinned).toList();
    archivedNotes = await notesRepo.list(archived: true, sort: noteSort);
    trashNotes = await notesRepo.list(deleted: true, sort: noteSort);
    tasks = await tasksRepo.list();
    notifyListeners();
  }

  Future<void> setSetting(String key, String value) async {
    await settingsRepo.set(key, value);
    settings[key] = value;
    notifyListeners();
    if (key == 'note_sort' || key == 'note_view') {
      await refreshAll();
    }
  }

  void selectCategory(String? id) {
    selectedCategoryId = id;
    refreshAll();
  }

  Future<Note> createNote() async {
    final note = await notesRepo.create(categoryId: selectedCategoryId);
    await refreshAll();
    return note;
  }

  Future<void> updateNote(Note note) async {
    await notesRepo.update(note);
    await refreshAll();
  }

  Future<void> autosaveNote(Note note,
      {String? title, dynamic content, int? color}) async {
    await notesRepo.autosave(note,
        title: title, content: content, color: color);
    // Soft refresh without full reload for snappy typing
    final idx = notes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      final updated = await notesRepo.getById(note.id);
      if (updated != null) {
        notes[idx] = updated;
        notifyListeners();
      }
    }
  }

  Future<void> softDeleteNote(String id) async {
    await notesRepo.softDelete(id);
    selectedIds.remove(id);
    await refreshAll();
  }

  Future<void> restoreNote(String id) async {
    await notesRepo.restore(id);
    await refreshAll();
  }

  Future<void> permanentDeleteNote(String id) async {
    await notesRepo.permanentDelete(id);
    await refreshAll();
  }

  Future<void> emptyTrash() async {
    await notesRepo.emptyTrash();
    await refreshAll();
  }

  Future<void> togglePin(Note note) async {
    await notesRepo.setPinned(note.id, !note.isPinned);
    await refreshAll();
  }

  Future<void> toggleArchive(Note note) async {
    await notesRepo.setArchived(note.id, !note.isArchived);
    await refreshAll();
  }

  Future<void> setNoteColor(String id, int color) async {
    await notesRepo.setColor(id, color);
    await refreshAll();
  }

  Future<void> setNoteCategory(String id, String? categoryId) async {
    await notesRepo.setCategory(id, categoryId);
    await refreshAll();
  }

  Future<void> search(String q) async {
    searchQuery = q;
    if (q.trim().isEmpty) {
      searchResults = [];
      notifyListeners();
      return;
    }
    searchResults = await notesRepo.search(q);
    notifyListeners();
  }

  void toggleSelectionMode([bool? enabled]) {
    selectionMode = enabled ?? !selectionMode;
    if (!selectionMode) selectedIds.clear();
    notifyListeners();
  }

  void toggleSelected(String id) {
    if (selectedIds.contains(id)) {
      selectedIds.remove(id);
    } else {
      selectedIds.add(id);
    }
    notifyListeners();
  }

  Future<void> bulkDelete() async {
    await notesRepo.bulkSoftDelete(selectedIds.toList());
    selectedIds.clear();
    selectionMode = false;
    await refreshAll();
  }

  Future<void> bulkArchive() async {
    await notesRepo.bulkArchive(selectedIds.toList(), true);
    selectedIds.clear();
    selectionMode = false;
    await refreshAll();
  }

  Future<Category> addCategory(String name, {String color = '#E91E63'}) async {
    final c = await categoriesRepo.create(name, color: color);
    await refreshAll();
    return c;
  }

  Future<void> updateCategory(Category c) async {
    await categoriesRepo.update(c);
    await refreshAll();
  }

  Future<void> deleteCategory(String id) async {
    await categoriesRepo.delete(id);
    if (selectedCategoryId == id) selectedCategoryId = null;
    await refreshAll();
  }

  Future<void> addTask(String title, {int? dueAt, int priority = 1}) async {
    await tasksRepo.create(title: title, dueAt: dueAt, priority: priority);
    await refreshAll();
  }

  Future<void> toggleTask(TaskItem task) async {
    await tasksRepo.toggleDone(task);
    await refreshAll();
  }

  Future<void> deleteTask(String id) async {
    await tasksRepo.delete(id);
    await refreshAll();
  }
}
