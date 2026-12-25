import 'package:json_annotation/json_annotation.dart';

import 'datum.dart';

part 'data_list_model.g.dart';

@JsonSerializable()
class DataListModel {
  String? message;
  String? messageStatus;
  String? messageExtra;
  int? code;
  List<Datum>? data;

  DataListModel({
    this.message,
    this.messageStatus,
    this.messageExtra,
    this.code,
    this.data,
  });

  factory DataListModel.fromJson(Map<String, dynamic> json) =>
      _$DataListModelFromJson(json);

  Map<String, dynamic> toJson() => _$DataListModelToJson(this);
}
