import 'dart:developer' as dev;

import 'package:dio/dio.dart';
import '../../../../core/database/secret.dart';
import '../../domain/models/note_model.dart';

class NotesRemoteDataSource {
  final Dio _dio;

  // Replace these credentials with your actual Supabase configuration variables
  static const String _supabaseUrl = AppSecrets.supabaseUrl;
  static const String _anonKey = AppSecrets.anonKey;

  NotesRemoteDataSource(this._dio) {
    _dio.options.baseUrl = _supabaseUrl;
    _dio.options.headers = {
      'apikey': _anonKey,
      'Authorization': 'Bearer $_anonKey',
      'Content-Type': 'application/json',
      'Prefer': 'return=representation',
    };
  }

  Future<List<NoteModel>> fetchAllRemoteNotes() async {
  try {
    final response = await _dio.get('/notes?is_deleted=eq.false');
    final list = response.data as List;
    
    return list.map((e) {
      //  Cast the entry to a mutable Map so we can modify the keys
      final map = Map<String, dynamic>.from(e as Map);
      
      //  Safely convert the Supabase boolean into SQLite's integer format (0 or 1)
      if (map['is_deleted'] is bool) {
        map['is_deleted'] = (map['is_deleted'] == true) ? 1 : 0;
      }
      
      // 3. Inject a fallback sync_status if it's missing from the remote database
      map['sync_status'] = 'synced';

      return NoteModel.fromJson(map);
    }).toList();
  } catch (e, stackTrace) {
    dev.log('🚨 Error inside fetchAllRemoteNotes: ',error: e,stackTrace: stackTrace);
    rethrow; // Rethrow so Phase 1 catch block handles the synchronization break safely
  }
}

  Future<NoteModel?> fetchRemoteNoteById(String id) async {
    try {
      final response = await _dio.get('/notes?id=eq.$id');
      final list = response.data as List;
      if (list.isEmpty) return null;

      final Map<String, dynamic> remoteMap = Map<String, dynamic>.from(
        list.first,
      );

      if (remoteMap['is_deleted'] is bool) {
        remoteMap['is_deleted'] = (remoteMap['is_deleted'] == true) ? 1 : 0;
      }

      remoteMap['sync_status'] = 'synced';

      return NoteModel.fromJson(remoteMap);
    } catch (e, stackTrace) {
      dev.log(' Remote Parsing Error for ID $id: ',error: e,stackTrace: stackTrace);
      return null;
    }
  }

  Future<void> upsertRemoteNote(NoteModel note) async {
    final payload = note.toJson()
      ..remove('sync_status')
      ..update('is_deleted', (val) => val == 1);
    await _dio.post(
      '/notes',
      data: payload,
      options: Options(headers: {'Prefer': 'resolution=merge-duplicates'}),
    );
  }
}
