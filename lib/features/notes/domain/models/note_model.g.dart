// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'note_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_NoteModel _$NoteModelFromJson(Map<String, dynamic> json) => _NoteModel(
  id: json['id'] as String,
  title: json['title'] as String,
  body: json['body'] as String,
  updatedAt: json['updated_at'] as String,
  sync_status: json['sync_status'] as String? ?? 'synced',
  isDeleted: (json['is_deleted'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$NoteModelToJson(_NoteModel instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'body': instance.body,
      'updated_at': instance.updatedAt,
      'sync_status': instance.sync_status,
      'is_deleted': instance.isDeleted,
    };
