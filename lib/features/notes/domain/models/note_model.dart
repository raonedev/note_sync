import 'package:freezed_annotation/freezed_annotation.dart';

part 'note_model.freezed.dart';
part 'note_model.g.dart';

@freezed
abstract class NoteModel with _$NoteModel {
  const factory NoteModel({
    required String id,
    required String title,
    required String body,
    @JsonKey(name: 'updated_at') required String updatedAt,
    @JsonKey(name: 'sync_status', defaultValue: 'synced') required String sync_status,
    @JsonKey(name: 'is_deleted', defaultValue: 0) required int isDeleted,
  }) = _NoteModel;

  factory NoteModel.fromJson(Map<String, dynamic> json) => _$NoteModelFromJson(json);
}