import 'dart:convert';
import 'dart:developer';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

import '../../constants/constants.dart';
import '../../utils/global_data.dart';
import '../../utils/storage_util.dart';
import '../../utils/token_util.dart';
import 'captcha_v2_manager.dart';
import 'request.dart';

class ApiInterceptor extends Interceptor {
  static const String _captchaV2RetriedKey = '__captcha_v2_retried__';
  static const String _validateStorageKey = 'captchaValidateV1';
  static const Duration _validateCookieTtl = Duration(hours: 24);

  /// validate Cookie 协议下缓存的验证凭证（已 URL 编码）。
  static String? _validateCookie;
  static String? _validateSessionKey;

  String? _token;
  String? _xAppDevice;
  String? _userAgent;
  String? _sdkInt;
  String? _versionName;
  String? _versionCode;
  String? _apiVersion;

  static String get _currentSessionKey {
    final global = GlobalData();
    return sha256
        .convert(utf8.encode(jsonEncode([
          GStorage.xAppDevice,
          global.isLogin,
          global.isLogin ? global.uid : '',
          global.isLogin ? global.token : '',
        ])))
        .toString();
  }

  static String? _readStoredValidateCookie() {
    final record = GStorage.settings.get(_validateStorageKey);
    if (record is! Map) return null;
    final identity = record['identity'];
    final value = record['value'];
    final expiresAt = record['expiresAt'];
    if (identity != _currentSessionKey ||
        value is! String ||
        value.isEmpty ||
        expiresAt is! int ||
        expiresAt <= DateTime.now().millisecondsSinceEpoch) {
      GStorage.settings.delete(_validateStorageKey);
      return null;
    }
    return value;
  }

  /// 当前有效的 validate Cookie；账号/设备变化或过期后自动失效。
  static String? get currentValidateCookie {
    final sessionKey = _currentSessionKey;
    if (_validateCookie != null) {
      if (_validateSessionKey == sessionKey) return _validateCookie;
      clearValidateCookie();
    }
    final stored = _readStoredValidateCookie();
    if (stored == null) return null;
    _validateCookie = stored;
    _validateSessionKey = sessionKey;
    return stored;
  }

  static void setValidateCookie(String proof) {
    _validateCookie = Uri.encodeQueryComponent(proof);
    _validateSessionKey = _currentSessionKey;
  }

  /// 服务端接受重放后持久化凭证，App 重启后可继续复用。
  static void persistValidateCookie() {
    final value = _validateCookie;
    final identity = _validateSessionKey;
    if (value == null || identity == null) return;
    GStorage.settings.put(_validateStorageKey, {
      'identity': identity,
      'value': value,
      'expiresAt':
          DateTime.now().add(_validateCookieTtl).millisecondsSinceEpoch,
    });
  }

  static void clearValidateCookie() {
    _validateCookie = null;
    _validateSessionKey = null;
    GStorage.settings.delete(_validateStorageKey);
  }

  static bool _isApiHost(Uri uri) =>
      uri.host == 'api.coolapk.com' || uri.host == 'api2.coolapk.com';

  String get apiVersion {
    return _apiVersion ??= GStorage.apiVersion;
  }

  String get versionCode {
    return _versionCode ??= GStorage.versionCode;
  }

  String get versionName {
    return _versionName ??= GStorage.versionName;
  }

  String get sdkInt {
    return _sdkInt ??= GStorage.sdkInt;
  }

  String get xAppDevice {
    return _xAppDevice ??= GStorage.xAppDevice;
  }

  String get userAgent {
    return _userAgent ??= GStorage.userAgent;
  }

  String get token {
    return _token ??= TokenUtils.getTokenV2(xAppDevice);
  }

  @override
  void onRequest(options, handler) async {
    if (TokenUtils.isPreGetLoginParam) {
      options.headers.clear();
      TokenUtils.isPreGetLoginParam = false;

      options.headers['sec-ch-ua'] =
          '"Android WebView";v="117", "Not;A=Brand";v="8", "Chromium";v="117"';
      options.headers['sec-ch-ua-mobile'] = '?1';
      options.headers['sec-ch-ua-platform'] = 'Android';
      options.headers['Upgrade-Insecure-Requests'] = '1';
      options.headers['User-Agent'] = userAgent;
      options.headers['Accept'] =
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7';
      options.headers['X-Requested-With'] = Constants.APP_ID;
    } else if (TokenUtils.isGetLoginParam) {
      options.headers.clear();
      TokenUtils.isGetLoginParam = false;

      options.headers['sec-ch-ua'] =
          '"Android WebView";v="117", "Not;A=Brand";v="8", "Chromium";v="117"';
      options.headers['sec-ch-ua-mobile'] = '?1';
      options.headers['sec-ch-ua-platform'] = 'Android';
      options.headers['Upgrade-Insecure-Requests'] = '1';
      options.headers['User-Agent'] = userAgent;
      options.headers['Accept'] =
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7';
      options.headers['X-Requested-With'] = Constants.APP_ID;
      options.headers['Cookie'] = GlobalData().SESSID;
    } else if (TokenUtils.isGetCaptcha) {
      options.headers.clear();
      TokenUtils.isGetCaptcha = false;

      options.headers['User-Agent'] = userAgent;
      options.headers['sec-ch-ua'] =
          '"Android WebView";v="117", "Not;A=Brand";v="8", "Chromium";v="117"';
      options.headers['sec-ch-ua-mobile'] = '?1';
      options.headers['sec-ch-ua-platform'] = 'Android';
      options.headers['Accept'] =
          'image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8';
      options.headers['X-Requested-With'] = Constants.APP_ID;
      options.headers['Sec-Fetch-Site'] = 'same-origin';
      options.headers['Sec-Fetch-Site'] = 'same-origin';
      options.headers['Sec-Fetch-Mode'] = 'no-cors';
      options.headers['Sec-Fetch-Dest'] = 'image';
      options.headers['Referer'] =
          'https://account.coolapk.com/auth/loginByCoolapk';
      options.headers['Cookie'] =
          '${GlobalData().SESSID}; forward=https://www.coolapk.com';
    } else if (TokenUtils.isOnLogin) {
      options.headers.clear();
      TokenUtils.isOnLogin = false;

      options.headers['User-Agent'] = userAgent;
      options.headers['Cookie'] =
          '${GlobalData().SESSID}; forward=https://www.coolapk.com';
      options.headers['X-Requested-With'] = Constants.REQUEST_WITH;
      options.headers['Content-Type'] = Constants.REQUEST_WITH;
    } else {
      options.headers['User-Agent'] = userAgent;
      options.headers['X-Requested-With'] = Constants.REQUEST_WITH;
      options.headers['X-Sdk-Int'] = sdkInt;
      options.headers['X-Sdk-Locale'] = Constants.LOCALE;
      options.headers['X-App-Id'] = Constants.APP_ID;
      options.headers['X-App-Token'] = token;
      options.headers['X-App-Version'] = versionName;
      options.headers['X-App-Code'] = versionCode;
      options.headers['X-Api-Version'] = apiVersion;
      options.headers['X-App-Device'] = xAppDevice;
      options.headers['X-Dark-Mode'] = '0';
      options.headers['X-App-Channel'] = Constants.CHANNEL;
      options.headers['X-App-Mode'] = Constants.MODE;
      options.headers['X-App-Supported'] = versionCode;
      var cookie = GlobalData().isLogin
          ? 'uid=${GlobalData().uid}; username=${GlobalData().username}; token=${GlobalData().token}'
          : GlobalData().SESSID;
      final validation = currentValidateCookie;
      if (validation != null && _isApiHost(options.uri)) {
        cookie = cookie.isEmpty
            ? 'validate=$validation'
            : '$cookie; validate=$validation';
      }
      options.headers['Cookie'] = cookie;
    }

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) async {
    final captchaExtra = CaptchaV2Manager.parseCaptchaV2(response.data);
    if (captchaExtra != null) {
      if (response.requestOptions.extra[_captchaV2RetriedKey] == true) {
        // 重放后仍要求验证：清掉可能已失效的 validate Cookie，不再循环
        clearValidateCookie();
        handler.next(response);
        return;
      }
      if (captchaExtra.useCookie) {
        clearValidateCookie();
      }
      await _handleCaptchaV2(
        requestOptions: response.requestOptions,
        extra: captchaExtra,
        originalResponse: response,
        resolve: handler.resolve,
        reject: handler.reject,
      );
      return;
    }
    handler.next(response);
  }

  @override
  void onError(err, handler) async {
    final Response<dynamic>? errorResponse = err.response;
    final captchaExtra = errorResponse != null
        ? CaptchaV2Manager.parseCaptchaV2(errorResponse.data)
        : null;
    final bool retried = err.requestOptions.extra[_captchaV2RetriedKey] == true;

    if (captchaExtra != null) {
      if (retried) {
        clearValidateCookie();
      } else {
        if (captchaExtra.useCookie) {
          clearValidateCookie();
        }
        await _handleCaptchaV2(
          requestOptions: err.requestOptions,
          extra: captchaExtra,
          originalResponse: errorResponse,
          resolve: handler.resolve,
          reject: handler.reject,
        );
        return;
      }
    }

    String url = err.requestOptions.uri.toString();
    if (captchaExtra == null &&
        !url.contains('/v6/apk/download') &&
        !url.contains('/v6/message/showImage')) {
      SmartDialog.showToast(
        await dioError(err),
        displayType: SmartToastType.onlyRefresh,
      );
    }
    super.onError(err, handler);
  }

  /// 识别到 err_request_captcha_v2 后：弹出一次滑块验证，携带凭证重放原请求。
  Future<void> _handleCaptchaV2({
    required RequestOptions requestOptions,
    required CaptchaV2Extra extra,
    required Response<dynamic>? originalResponse,
    required void Function(Response<dynamic>) resolve,
    required void Function(DioException) reject,
  }) async {
    final String proof;
    try {
      final validate = await CaptchaV2Manager.solve(captchaId: extra.captchaId);
      proof = CaptchaV2Manager.buildToken(extra, validate);
    } on CaptchaV2CanceledException catch (e) {
      SmartDialog.showToast(e.message);
      _resolveOriginal(e, originalResponse, requestOptions, resolve, reject);
      return;
    } catch (e) {
      log('captcha v2 solve failed: $e');
      SmartDialog.showToast('验证码加载失败，请重试');
      _resolveOriginal(e, originalResponse, requestOptions, resolve, reject);
      return;
    }

    try {
      // captchaField 为空白时使用 validate Cookie 协议，重放前先写入 Cookie
      if (extra.useCookie) {
        setValidateCookie(proof);
      }
      final retryOptions = _buildRetryOptions(requestOptions, extra, proof);
      final retryResponse = await Request.dio.fetch(retryOptions);
      if (extra.useCookie) {
        if (CaptchaV2Manager.parseCaptchaV2(retryResponse.data) != null) {
          clearValidateCookie();
        } else {
          // 服务端接受重放后才持久化，App 重启后无需重新滑块
          persistValidateCookie();
        }
      }
      resolve(retryResponse);
    } on DioException catch (e) {
      final retryChallenge = e.response != null
          ? CaptchaV2Manager.parseCaptchaV2(e.response!.data)
          : null;
      if (extra.useCookie && retryChallenge != null) {
        clearValidateCookie();
      }
      if (retryChallenge != null && e.response != null) {
        // 交还服务端响应，让上层继续显示「当前访问需要验证码」
        resolve(e.response!);
      } else {
        reject(e);
      }
    } catch (e) {
      log('captcha v2 retry failed: $e');
      SmartDialog.showToast('验证码验证失败，请重试');
      _resolveOriginal(e, originalResponse, requestOptions, resolve, reject);
    }
  }

  void _resolveOriginal(
    Object error,
    Response<dynamic>? originalResponse,
    RequestOptions requestOptions,
    void Function(Response<dynamic>) resolve,
    void Function(DioException) reject,
  ) {
    if (originalResponse != null) {
      // 交还原始响应，让上层继续显示「当前访问需要验证码」等原始提示
      resolve(originalResponse);
    } else {
      reject(DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.unknown,
        error: error,
        message: error.toString(),
      ));
    }
  }

  RequestOptions _buildRetryOptions(
    RequestOptions options,
    CaptchaV2Extra extra,
    String proof,
  ) {
    final retryOptions = options.copyWith(
      extra: {...options.extra, _captchaV2RetriedKey: true},
    );

    if (retryOptions.method.toUpperCase() == 'GET') {
      if (!extra.useCookie) {
        retryOptions.queryParameters = {
          ...retryOptions.queryParameters,
          extra.tokenField: proof,
        };
      }
      return retryOptions;
    }

    // 请求体可能因追加字段而变化，交由 Dio 重新计算长度
    retryOptions.headers.removeWhere(
      (key, value) => key.toLowerCase() == Headers.contentLengthHeader,
    );

    final data = retryOptions.data;
    if (data is FormData) {
      final stored = retryOptions.extra[Request.captchaRetryFormDataKey];
      final FormData retryData;
      if (stored is FormData) {
        retryData = stored;
      } else if (!data.isFinalized) {
        retryData = data.clone();
      } else {
        retryData = data;
      }
      if (!extra.useCookie) {
        retryData.fields.removeWhere((entry) => entry.key == extra.tokenField);
        retryData.fields.add(MapEntry(extra.tokenField, proof));
      }
      retryOptions.data = retryData;
    } else if (data is Map) {
      if (!extra.useCookie) {
        retryOptions.data = Map<dynamic, dynamic>.from(data)
          ..[extra.tokenField] = proof;
      }
    } else if (data is String) {
      if (!extra.useCookie) {
        final encoded =
            '${Uri.encodeQueryComponent(extra.tokenField)}=${Uri.encodeQueryComponent(proof)}';
        retryOptions.data = data.isEmpty ? encoded : '$data&$encoded';
        final hasContentType = retryOptions.headers.keys.any(
          (key) => key.toLowerCase() == Headers.contentTypeHeader,
        );
        if (!hasContentType) {
          retryOptions.contentType = Headers.formUrlEncodedContentType;
        }
      }
    } else if (!extra.useCookie) {
      retryOptions.data = {extra.tokenField: proof};
    }
    return retryOptions;
  }

  static Future<String> dioError(DioException error) async {
    switch (error.type) {
      case DioExceptionType.badCertificate:
        return '证书有误！';
      case DioExceptionType.badResponse:
        return '服务器异常，请稍后重试！';
      case DioExceptionType.cancel:
        return '请求已被取消，请重新请求';
      case DioExceptionType.connectionError:
        return '连接错误，请检查网络设置';
      case DioExceptionType.connectionTimeout:
        return '网络连接超时，请检查网络设置';
      case DioExceptionType.receiveTimeout:
        return '响应超时，请稍后重试！';
      case DioExceptionType.sendTimeout:
        return '发送请求超时，请检查网络设置';
      case DioExceptionType.unknown:
        final String res = await checkConnect();
        return '$res，网络异常！';
    }
  }

  static Future<String> checkConnect() async {
    final List<ConnectivityResult> connectivityResult =
        await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.mobile)) {
      return '正在使用移动流量';
    } else if (connectivityResult.contains(ConnectivityResult.wifi)) {
      return '正在使用wifi';
    } else if (connectivityResult.contains(ConnectivityResult.ethernet)) {
      return '正在使用局域网';
    } else if (connectivityResult.contains(ConnectivityResult.vpn)) {
      return '正在使用代理网络';
    } else if (connectivityResult.contains(ConnectivityResult.bluetooth)) {
      return '正在使用蓝牙网络';
    } else if (connectivityResult.contains(ConnectivityResult.other)) {
      return '正在使用其他网络';
    } else if (connectivityResult.contains(ConnectivityResult.none)) {
      return '未连接到任何网络';
    } else {
      return '';
    }
  }
}
