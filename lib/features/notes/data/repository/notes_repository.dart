import 'dart:developer' as dev;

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

  // Core Sync Algorithm: Pull down cloud updates first, then push local changes
  Future<void> synchronizeData(
    Function(NoteModel local, NoteModel remote) onConflictDetected,
  ) async {
    // ==========================================================================
    // PHASE 1: PULL REMAINING UPDATES FROM CLOUD DOWN LOCALLY FIRST
    // ==========================================================================
    try {
      final cloudNotes = await remoteDS.fetchAllRemoteNotes();
      for (var remoteNote in cloudNotes) {
        final local = await localDS.getNoteById(remoteNote.id);

        if (local == null) {
          // Note doesn't exist locally at all, save it safely
          await localDS.saveNoteRaw(remoteNote.copyWith(sync_status: 'synced'));
        } else {
          // If the note exists locally, check its sync status before overwriting it
          DateTime localTime = DateTime.parse(local.updatedAt);
          DateTime remoteTime = DateTime.parse(remoteNote.updatedAt);

          if (remoteTime.isAfter(localTime)) {
            if (local.sync_status == 'pending') {
              // ⚠️ CONFLICT: Server has a newer update, but local also has un-synced changes!
              await localDS.saveNoteRaw(
                local.copyWith(sync_status: 'conflict'),
              );
              onConflictDetected(local, remoteNote);
              return; // Halt synchronization until the user resolves this specific note collision
            } else {
              // Safe to overwrite: Local data was already synced, so cloud has the newer absolute truth
              await localDS.saveNoteRaw(
                remoteNote.copyWith(sync_status: 'synced'),
              );
            }
          }
        }
      }
    } catch (e) {
      dev.log('🚨 Failed pulling from cloud during Phase 1: ',error: e);
      // If the network drops here, we return early since we cannot verify data state safety
      return;
    }

    // ==========================================================================
    // PHASE 2: PUSH OUTBOUND PENDING LOCAL CHANGES TO THE SERVER
    // ==========================================================================
    final logs = await localDS.getPendingLogs();

    for (final log in logs) {
      final String noteId = log['note_id'];
      final int logId = log['id'];

      final localNote = await localDS.getNoteById(noteId);

      if (localNote == null) {
        await localDS.deleteLog(logId);
        continue;
      }

      // Skip processing if a note was flagged as a conflict during the pulling stage
      if (localNote.sync_status == 'conflict') {
        continue;
      }

      try {
        // Safe to upload since Phase 1 cleared out any potential timeline anomalies
        await remoteDS.upsertRemoteNote(localNote);
        await localDS.saveNoteRaw(localNote.copyWith(sync_status: 'synced'));
        await localDS.deleteLog(logId);
      } catch (e) {
        // Break the loop if the server connection drops mid-upload execution
        break;
      }
    }
  }

  Future<void> resolveConflict(NoteModel resolvedNote) async {
    await localDS.saveNoteRaw(
      resolvedNote.copyWith(
        sync_status: 'pending',
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    await remoteDS.upsertRemoteNote(resolvedNote);
    await localDS.saveNoteRaw(resolvedNote.copyWith(sync_status: 'synced'));
    // Clear out residual outdated log mappings
    final logs = await localDS.getPendingLogs();
    for (var log in logs) {
      if (log['note_id'] == resolvedNote.id) await localDS.deleteLog(log['id']);
    }
  }
}
