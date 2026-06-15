import '../../domain/models/note_model.dart';
import '../local/notes_local_datasource.dart';
import '../remote/notes_remote_datasource.dart';

class NotesRepository {
  final NotesLocalDataSource localDS;
  final NotesRemoteDataSource remoteDS;

  NotesRepository({required this.localDS, required this.remoteDS});

  Future<List<NoteModel>> getLocalNotes() => localDS.getActiveNotes();
  Future<void> addNote(NoteModel note) => localDS.userCreateNote(note);
  Future<void> updateNote(NoteModel note) => localDS.userUpdateNote(note);
  Future<void> deleteNote(String id) => localDS.userDeleteNote(id);

  // Core Sync Algorithm
  Future<void> synchronizeData(Function(NoteModel local, NoteModel remote) onConflictDetected) async {
    final logs = await localDS.getPendingLogs();

    for (final log in logs) {
      final String noteId = log['note_id'];
      final int logId = log['id'];

      final localNote = await localDS.getNoteById(noteId);
      final remoteNote = await remoteDS.fetchRemoteNoteById(noteId);

      if (localNote == null) {
        await localDS.deleteLog(logId);
        continue;
      }

      // Conflict detection logic
      if (remoteNote != null) {
        DateTime localTime = DateTime.parse(localNote.updatedAt);
        DateTime remoteTime = DateTime.parse(remoteNote.updatedAt);

        if (remoteTime.isAfter(localTime)) {
          // Flag conflict state locally to prompt user resolution
          await localDS.saveNoteRaw(localNote.copyWith(sync_status: 'conflict'));
          onConflictDetected(localNote, remoteNote);
          return; 
        }
      }

      try {
        await remoteDS.upsertRemoteNote(localNote);
        await localDS.saveNoteRaw(localNote.copyWith(sync_status: 'synced'));
        await localDS.deleteLog(logId);
      } catch (e) {
        // Break sync cycle if remote server network goes down unexpectedly
        break; 
      }
    }

    // Post outbound outbox cleanup, pull remaining updates from cloud down locally
    try {
      final cloudNotes = await remoteDS.fetchAllRemoteNotes();
      for (var remoteNote in cloudNotes) {
        final local = await localDS.getNoteById(remoteNote.id);
        if (local == null || DateTime.parse(remoteNote.updatedAt).isAfter(DateTime.parse(local.updatedAt))) {
          await localDS.saveNoteRaw(remoteNote.copyWith(sync_status: 'synced'));
        }
      }
    } catch (_) {}
  }

  Future<void> resolveConflict(NoteModel resolvedNote) async {
    await localDS.saveNoteRaw(resolvedNote.copyWith(sync_status: 'pending', updatedAt: DateTime.now().toUtc().toIso8601String()));
    await remoteDS.upsertRemoteNote(resolvedNote);
    await localDS.saveNoteRaw(resolvedNote.copyWith(sync_status: 'synced'));
    // Clear out residual outdated log mappings
    final logs = await localDS.getPendingLogs();
    for (var log in logs) {
      if (log['note_id'] == resolvedNote.id) await localDS.deleteLog(log['id']);
    }
  }
}