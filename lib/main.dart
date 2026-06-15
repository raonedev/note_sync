import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/database/local_database.dart';
import 'features/notes/data/local/notes_local_datasource.dart';
import 'features/notes/data/remote/notes_remote_datasource.dart';
import 'features/notes/data/repository/notes_repository.dart';
import 'features/notes/presentation/viewmodels/notes_provider.dart';
import 'features/notes/presentation/views/notes_list_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Sqflite Database
  final localDbInstance = LocalDatabase();
  final database = await localDbInstance.database;

  // Build out architectural structural elements dependencies cleanly
  final localDataSource = NotesLocalDataSource(database);
  final remoteDataSource = NotesRemoteDataSource(Dio());
  final notesRepository = NotesRepository(localDS: localDataSource, remoteDS: remoteDataSource);

  runApp(
    ProviderScope(
      overrides: [
        // Inject repository configuration safely bypassing fallback triggers runtime exceptions
        repositoryProvider.overrideWithValue(notesRepository),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline Notes App',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const NotesListScreen(),
    );
  }
}