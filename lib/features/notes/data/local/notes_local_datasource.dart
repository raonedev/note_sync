import 'package:sqflite/sqflite.dart';
import '../../domain/models/note_model.dart';

class NotesLocalDataSource {
  final Database _db;
  NotesLocalDataSource(this._db);

  Future<List<NoteModel>> getActiveNotes() async {
    final maps = await _db.query('notes', where: 'is_deleted = 0');
    return maps.map((e) => NoteModel.fromJson(e)).toList();
  }

  Future<NoteModel?> getNoteById(String id) async {
    final maps = await _db.query('notes', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return NoteModel.fromJson(maps.first);
  }

  Future<void> saveNoteRaw(NoteModel note) async {
    await _db.insert('notes', note.toJson(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> userCreateNote(NoteModel note) async {
    await _db.transaction((txn) async {
      await txn.insert('notes', note.copyWith(sync_status: 'pending').toJson());
      await txn.insert('sync_logs', {
        'note_id': note.id,
        'action': 'CREATE',
        'timestamp': DateTime.now().toUtc().toIso8601String()
      });
    });
  }

  Future<void> userUpdateNote(NoteModel note) async {
    await _db.transaction((txn) async {
      await txn.update(
        'notes', 
        note.copyWith(sync_status: 'pending', updatedAt: DateTime.now().toUtc().toIso8601String()).toJson(),
        where: 'id = ?', 
        whereArgs: [note.id]
      );
      await txn.insert('sync_logs', {
        'note_id': note.id,
        'action': 'UPDATE',
        'timestamp': DateTime.now().toUtc().toIso8601String()
      });
    });
  }

  Future<void> userDeleteNote(String id) async {
    await _db.transaction((txn) async {
      await txn.update('notes', {'is_deleted': 1, 'sync_status': 'pending'}, where: 'id = ?', whereArgs: [id]);
      await txn.insert('sync_logs', {
        'note_id': id,
        'action': 'DELETE',
        'timestamp': DateTime.now().toUtc().toIso8601String()
      });
    });
  }

  Future<List<Map<String, dynamic>>> getPendingLogs() async {
    return await _db.query('sync_logs', orderBy: 'id ASC');
  }

  Future<void> deleteLog(int logId) async {
    await _db.delete('sync_logs', where: 'id = ?', whereArgs: [logId]);
  }
}