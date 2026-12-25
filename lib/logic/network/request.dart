import 'dart:async';
import 'package:dio/dio.dart';

import '../../logic/network/interceptor.dart';

class Request {
  static final Request _instance = Request._internal();
  static late final Dio dio;

  /// FormData 首次发送后会被 finalize，无法直接重放；
  /// 发起请求前先克隆一份存入 extra，供验证码重试时使用。
  static const String captchaRetryFormDataKey =
      '__captcha_v2_retry_form_data__';

  factory Request() => _instance;

  Request._internal() {
    dio = Dio()
      ..options.connectTimeout = const Duration(milliseconds: 5000)
      ..options.receiveTimeout = const Duration(milliseconds: 5000)
      ..interceptors.add(ApiInterceptor());
  }

  Future<Response<dynamic>> get(
    String url, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    extra,
  }) async {
    return await dio.get(
      url,
      queryParameters: queryParameters,
      options: options,
      cancelToken: cancelToken,
    );
  }

  Future<Response<dynamic>> post(
    String url, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    extra,
  }) async {
    final mergedOptions = (options ?? Options()).copyWith(
      extra: {
        ...?options?.extra,
        if (data is FormData) captchaRetryFormDataKey: data.clone(),
      },
    );
    return await dio.post(
      url,
      data: data,
      queryParameters: queryParameters,
      options: mergedOptions,
      cancelToken: cancelToken,
    );
  }
}
