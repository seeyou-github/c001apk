import 'dart:async';
import 'dart:convert';

import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import '../../constants/constants.dart';
import '../../pages/webview/captcha_v2_dialog.dart';

class CaptchaV2Extra {
  /// 规范化后的令牌携带字段名：
  /// - 空字符串：服务端明确下发了空白 captchaField，使用 validate Cookie 协议
  /// - 非空：GET 放 query / POST 放表单字段
  final String tokenField;
  final String captchaType;
  final String captchaId;
  final String rawCaptchaField;

  const CaptchaV2Extra({
    required this.captchaType,
    required this.captchaId,
    required this.tokenField,
    this.rawCaptchaField = '',
  });

  /// 是否使用 validate Cookie 协议（captchaField 显式为空白字符串）。
  bool get useCookie => tokenField.isEmpty;
}

class CaptchaV2CanceledException implements Exception {
  const CaptchaV2CanceledException([this.message = '已取消验证码验证']);

  final String message;

  @override
  String toString() => message;
}

/// 网易易盾 v2 滑块验证统一调度：
/// - 从 v6 响应中识别 err_request_captcha_v2 及 messageExtra
/// - 多个并发请求共享同一次滑块验证（single-flight）
/// - 生成 NEC:<captchaId前8位>:<validate> 令牌
class CaptchaV2Manager {
  static final RegExp _captchaIdPattern = RegExp(r'^[a-zA-Z0-9]{16,64}$');
  static final RegExp _fieldPattern = RegExp(r'^_[a-zA-Z0-9_]{1,63}$');
  static final RegExp _invalidProofPattern = RegExp(r'[\s\x00-\x1f]');

  static Future<String>? _pendingSolve;

  static bool get isVerifying => _pendingSolve != null;

  /// 解析响应体，命中 v2 风控时返回验证参数。
  static CaptchaV2Extra? parseCaptchaV2(dynamic raw) {
    dynamic body = raw;
    if (body is String) {
      try {
        body = jsonDecode(body);
      } catch (_) {
        return null;
      }
    }
    if (body is! Map) return null;
    if (body['messageStatus']?.toString() !=
        Constants.MESSAGE_STATUS_CAPTCHA_V2) {
      return null;
    }

    dynamic extraRaw = body['messageExtra'] ?? body['extra'];
    Map<String, dynamic>? extraMap;
    if (extraRaw is String && extraRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(extraRaw);
        if (decoded is Map) {
          extraMap = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        extraMap = null;
      }
    } else if (extraRaw is Map) {
      extraMap = Map<String, dynamic>.from(extraRaw);
    }
    extraMap ??= Map<String, dynamic>.from(body);

    final rawId = extraMap['captchaId']?.toString() ?? '';
    final captchaId = _captchaIdPattern.hasMatch(rawId)
        ? rawId
        : Constants.CAPTCHA_V2_DEFAULT_ID;

    final rawField = extraMap['captchaField'];
    final String tokenField;
    if (rawField is String) {
      final trimmed = rawField.trim();
      if (trimmed.isEmpty) {
        // 服务端明确下发空白 captchaField：使用 validate Cookie 协议
        tokenField = '';
      } else if (_fieldPattern.hasMatch(trimmed)) {
        tokenField = trimmed;
      } else {
        tokenField = Constants.CAPTCHA_V2_DEFAULT_FIELD;
      }
    } else {
      // 字段缺省时保持旧的表单字段默认值
      tokenField = Constants.CAPTCHA_V2_DEFAULT_FIELD;
    }

    return CaptchaV2Extra(
      captchaType: extraMap['captchaType']?.toString() ?? 'NEC',
      captchaId: captchaId,
      tokenField: tokenField,
      rawCaptchaField: rawField is String ? rawField : '',
    );
  }

  /// 拼装服务端要求的令牌格式：NEC:<captchaId前8位>:<validate>
  static String buildToken(CaptchaV2Extra extra, String validate) {
    final proof = validate.trim();
    if (proof.isEmpty || _invalidProofPattern.hasMatch(proof)) {
      throw const FormatException('验证码凭证无效');
    }
    final prefix = extra.captchaType.isNotEmpty ? extra.captchaType : 'NEC';
    final idPrefix = extra.captchaId.length >= 8
        ? extra.captchaId.substring(0, 8)
        : extra.captchaId;
    return '$prefix:$idPrefix:$proof';
  }

  /// 弹出滑块验证页；并发调用会复用同一个 Future。
  static Future<String> solve({required String captchaId}) {
    final pending = _pendingSolve;
    if (pending != null) return pending;

    final completer = Completer<String>();
    _pendingSolve = completer.future;
    _showDialog(captchaId).then(
      completer.complete,
      onError: completer.completeError,
    );
    completer.future.then(
      (_) => _pendingSolve = null,
      onError: (_) => _pendingSolve = null,
    );
    return completer.future;
  }

  static Future<String> _showDialog(String captchaId) async {
    if (Get.context == null) {
      throw const CaptchaV2CanceledException('当前无法弹出验证码页面');
    }
    // 发评论等接口可能仍在显示 SmartDialog 加载遮罩，先收起以免挡住验证码弹窗
    SmartDialog.dismiss();
    final validate = await Get.dialog<String>(
      CaptchaV2Dialog(captchaId: captchaId),
      barrierDismissible: false,
    );
    if (validate == null || validate.isEmpty) {
      throw const CaptchaV2CanceledException();
    }
    return validate;
  }
}
