import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../viewmodels/notes_provider.dart';
import 'conflict_dialog.dart';
import '../../domain/models/note_model.dart';

class NotesListScreen extends ConsumerWidget {
  const NotesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notesViewModelProvider);

    // Prompt user conflict modal choice interactively
    if (state.conflictingLocal != null && state.conflictingRemote != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => ConflictDialog(
            local: state.conflictingLocal!,
            remote: state.conflictingRemote!,
            onResolved: (chosen) {
              ref.read(notesViewModelProvider.notifier).chooseVersion(chosen);
              Navigator.pop(context);
            },
          ),
        );
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline-First Notes'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: () => ref.read(notesViewModelProvider.notifier).triggerSync(),
          )
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: state.notes.length,
              itemBuilder: (context, index) {
                final note = state.notes[index];
                return ListTile(
                  title: Text(note.title),
                  subtitle: Text(note.body),
                  trailing: _buildSyncStatusIcon(note.sync_status),
                  onLongPress: () => ref.read(notesViewModelProvider.notifier).removeNote(note.id),
                  onTap: () => _showFormDialog(context, ref, note),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () => _showFormDialog(context, ref, null),
      ),
    );
  }

  Widget _buildSyncStatusIcon(String status) {
    switch (status) {
      case 'synced':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'conflict':
        return const Icon(Icons.warning, color: Colors.amber);
      default:
        return const Icon(Icons.cloud_upload, color: Colors.grey);
    }
  }

  void _showFormDialog(BuildContext context, WidgetRef ref, NoteModel? note) {
    final titleController = TextEditingController(text: note?.title ?? '');
    final bodyController = TextEditingController(text: note?.body ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(note == null ? 'New Note' : 'Edit Note'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleController, decoration: const InputDecoration(labelText: 'Title')),
            TextField(controller: bodyController, decoration: const InputDecoration(labelText: 'Body')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (note == null) {
                ref.read(notesViewModelProvider.notifier).addNote(titleController.text, bodyController.text, const Uuid().v4());
              } else {
                ref.read(notesViewModelProvider.notifier).editNote(note.copyWith(title: titleController.text, body: bodyController.text));
              }
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}