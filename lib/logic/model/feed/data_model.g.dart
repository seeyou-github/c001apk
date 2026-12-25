// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'data_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DataModel _$DataModelFromJson(Map<String, dynamic> json) => DataModel(
      message: json['message'] as String?,
      messageStatus: json['messageStatus'] as String?,
      messageExtra: json['messageExtra'] as String?,
      code: (json['code'] as num?)?.toInt(),
      data: json['data'] == null
          ? null
          : Datum.fromJson(json['data'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$DataModelToJson(DataModel instance) => <String, dynamic>{
      'message': instance.message,
      'messageStatus': instance.messageStatus,
      'messageExtra': instance.messageExtra,
      'code': instance.code,
      'data': instance.data,
    };
