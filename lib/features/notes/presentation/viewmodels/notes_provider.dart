import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../domain/models/note_model.dart';
import '../../data/repository/notes_repository.dart';

// ==========================================================================
// Dependency Injection Provider
// ==========================================================================

/// The repository dependency provider. This is overridden in main.dart
/// with the fully initialized Sqlite and Dio instances.
final repositoryProvider = Provider<NotesRepository>((ref) {
  throw UnimplementedError('Initialize via override in the main.dart entry point');
});

// ==========================================================================
// View State Representation
// ==========================================================================

class NotesState {
  final List<NoteModel> notes;
  final bool isLoading;
  
  // Holds references to conflicting copies when user intervention is required
  final NoteModel? conflictingLocal;
  final NoteModel? conflictingRemote;

  NotesState({
    required this.notes, 
    this.isLoading = false, 
    this.conflictingLocal, 
    this.conflictingRemote,
  });

  NotesState copyWith({
    List<NoteModel>? notes, 
    bool? isLoading, 
    NoteModel? conflictingLocal, 
    NoteModel? conflictingRemote,
  }) {
    return NotesState(
      notes: notes ?? this.notes,
      isLoading: isLoading ?? this.isLoading,
      conflictingLocal: conflictingLocal ?? this.conflictingLocal,
      conflictingRemote: conflictingRemote ?? this.conflictingRemote,
    );
  }
}

// ==========================================================================
// Riverpod State Notifier (ViewModel Business Logic)
// ==========================================================================

class NotesNotifier extends StateNotifier<NotesState> {
  final NotesRepository _repository;
  bool _isFirstLoad = true;

  NotesNotifier(this._repository) : super(NotesState(notes: [])) {
    _initApp();
  }

  /// System startup configuration pipeline
  Future<void> _initApp() async {
    // Immediately read from local storage so the user sees data instantly
    await loadNotes();
    
    // Open up network observation stream to auto-sync when recovering signal
    _initConnectivityListener();

    // Proactively sync down any new changes made by other devices while this app was closed
    await triggerSync();
  }

  /// Fetches items present inside the local SQLite cache database
  Future<void> loadNotes() async {
    // Only display full screen spinner on absolute cold start app launches
    if (_isFirstLoad) {
      state = state.copyWith(isLoading: true);
    }
    
    final list = await _repository.getLocalNotes();
    
    state = state.copyWith(
      notes: list, 
      isLoading: false,
    );
    
    _isFirstLoad = false;
  }

  /// Interactive command: Add a new note (Works offline out-of-the-box)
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
    await loadNotes(); // Update UI list instantly from SQLite
    triggerSync();     // Fire silent network outbound execution
  }

  /// Interactive command: Edit an existing note local revision
  Future<void> editNote(NoteModel note) async {
    await _repository.updateNote(note);
    await loadNotes();
    triggerSync();
  }

  /// Interactive command: Soft-deletes a note locally
  Future<void> removeNote(String id) async {
    await _repository.deleteNote(id);
    await loadNotes();
    triggerSync();
  }

  /// Core execution loop synchronizing local outbox entries and cloud tables
  Future<void> triggerSync() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) return;

    // Trigger repository sync loop and handle conflict detection callback
    await _repository.synchronizeData((local, remote) {
      state = state.copyWith(
        conflictingLocal: local, 
        conflictingRemote: remote,
      );
    });
    
    // Refresh visual arrays to reflect outbound successes or newly pulled notes
    final freshList = await _repository.getLocalNotes();
    state = state.copyWith(notes: freshList);
  }

  /// Resolves an identified concurrency collision mapping manually
  Future<void> chooseVersion(NoteModel chosen) async {
    await _repository.resolveConflict(chosen);
    
    // Reset state targets to dismiss dialog view references safely
    state = NotesState(
      notes: state.notes, 
      conflictingLocal: null, 
      conflictingRemote: null,
    );
    
    await loadNotes();
  }

  /// Sets up network status listener to auto-trigger syncing when coming online
  void _initConnectivityListener() {
    Connectivity().onConnectivityChanged.listen((results) {
      if (!results.contains(ConnectivityResult.none)) {
        triggerSync();
      }
    });
  }
}

// ==========================================================================
// Global Riverpod Definition Access Point
// ==========================================================================

final notesViewModelProvider = StateNotifierProvider<NotesNotifier, NotesState>((ref) {
  return NotesNotifier(ref.watch(repositoryProvider));
});