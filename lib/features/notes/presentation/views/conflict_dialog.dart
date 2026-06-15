import 'package:flutter/material.dart';
import '../../domain/models/note_model.dart';

class ConflictDialog extends StatelessWidget {
  final NoteModel local;
  final NoteModel remote;
  final Function(NoteModel) onResolved;

  const ConflictDialog({super.key, required this.local, required this.remote, required this.onResolved});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('⚠️ Sync Conflict Detected'),
      content: const Text('The same note was updated elsewhere. Choose which version to keep:'),
      actions: [
        ListTile(
          title: Text('Keep Local: ${local.title}'),
          subtitle: Text(local.body),
          trailing: const Icon(Icons.phone_android),
          onTap: () => onResolved(local),
        ),
        const Divider(),
        ListTile(
          title: Text('Keep Cloud: ${remote.title}'),
          subtitle: Text(remote.body),
          trailing: const Icon(Icons.cloud_queue),
          onTap: () => onResolved(remote),
        ),
      ],
    );
  }
}