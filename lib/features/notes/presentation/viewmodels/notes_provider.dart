import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../../../core/database/local_database.dart';
import '../../domain/models/note_model.dart';
import '../../data/repository/notes_repository.dart';

// Dependency Providers
final databaseProvider = Provider((ref) => LocalDatabase());
final dioProvider = Provider((ref) => Dio());

final repositoryProvider = Provider<NotesRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final dio = ref.watch(dioProvider);
  
  // Asynchronous retrieval done during initialization state bypass safely
  throw UnimplementedError('Initialize via override in main entry point');
});

// ViewState Class
class NotesState {
  final List<NoteModel> notes;
  final bool isLoading;
  final NoteModel? conflictingLocal;
  final NoteModel? conflictingRemote;

  NotesState({required this.notes, this.isLoading = false, this.conflictingLocal, this.conflictingRemote});

  NotesState copyWith({List<NoteModel>? notes, bool? isLoading, NoteModel? conflictingLocal, NoteModel? conflictingRemote}) {
    return NotesState(
      notes: notes ?? this.notes,
      isLoading: isLoading ?? this.isLoading,
      conflictingLocal: conflictingLocal ?? this.conflictingLocal,
      conflictingRemote: conflictingRemote ?? this.conflictingRemote,
    );
  }
}

// State Notifier
class NotesNotifier extends StateNotifier<NotesState> {
  final NotesRepository _repository;

  NotesNotifier(this._repository) : super(NotesState(notes: [])) {
    loadNotes();
    _initConnectivityListener();
  }

  Future<void> loadNotes() async {
    state = state.copyWith(isLoading: true);
    final list = await _repository.getLocalNotes();
    state = state.copyWith(notes: list, isLoading: false);
  }

  Future<void> addNote(String title, String body, String id) async {
    final note = NoteModel(
      id: id,
      title: title,
      body: body,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
      sync_status: 'pending',
      isDeleted: 0,
    );
    await _repository.addNote(note);
    await loadNotes();
    triggerSync();
  }

  Future<void> editNote(NoteModel note) async {
    await _repository.updateNote(note);
    await loadNotes();
    triggerSync();
  }

  Future<void> removeNote(String id) async {
    await _repository.deleteNote(id);
    await loadNotes();
    triggerSync();
  }

  Future<void> triggerSync() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) return;

    await _repository.synchronizeData((local, remote) {
      state = state.copyWith(conflictingLocal: local, conflictingRemote: remote);
    });
    await loadNotes();
  }

  Future<void> chooseVersion(NoteModel chosen) async {
    await _repository.resolveConflict(chosen);
    state = NotesState(notes: state.notes, conflictingLocal: null, conflictingRemote: null);
    await loadNotes();
  }

  void _initConnectivityListener() {
    Connectivity().onConnectivityChanged.listen((results) {
      if (!results.contains(ConnectivityResult.none)) {
        triggerSync();
      }
    });
  }
}

final notesViewModelProvider = StateNotifierProvider<NotesNotifier, NotesState>((ref) {
  return NotesNotifier(ref.watch(repositoryProvider));
});