import 'package:dio/dio.dart';
import '../../domain/models/note_model.dart';

class NotesRemoteDataSource {
  final Dio _dio;
  
  // Replace these credentials with your actual Supabase configuration variables
  static const String _supabaseUrl = 'https://your-project-id.supabase.co/rest/v1';
  static const String _anonKey = 'your-anon-public-key';

  NotesRemoteDataSource(this._dio) {
    _dio.options.baseUrl = _supabaseUrl;
    _dio.options.headers = {
      'apikey': _anonKey,
      'Authorization': 'Bearer $_anonKey',
      'Content-Type': 'application/json',
      'Prefer': 'return=representation'
    };
  }

  Future<List<NoteModel>> fetchAllRemoteNotes() async {
    final response = await _dio.get('/notes?is_deleted=eq.false');
    return (response.data as List).map((e) => NoteModel.fromJson(e)).toList();
  }

  Future<NoteModel?> fetchRemoteNoteById(String id) async {
    try {
      final response = await _dio.get('/notes?id=eq.$id');
      final list = response.data as List;
      if (list.isEmpty) return null;
      return NoteModel.fromJson(list.first);
    } catch (_) {
      return null;
    }
  }

  Future<void> upsertRemoteNote(NoteModel note) async {
    final payload = note.toJson()..remove('sync_status')..update('is_deleted', (val) => val == 1);
    await _dio.post('/notes', data: payload, options: Options(headers: {'Prefer': 'resolution=merge-duplicates'}));
  }
}