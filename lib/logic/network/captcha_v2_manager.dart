import 'dart:async';
import 'dart:convert';

import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import '../../constants/constants.dart';
import '../../pages/webview/captcha_v2_dialog.dart';

class CaptchaV2Extra {
  final String captchaType;
  final String captchaId;
  final String captchaField;

  const CaptchaV2Extra({
    required this.captchaType,
    required this.captchaId,
    this.captchaField = '',
  });

  /// 请求中携带验证结果的参数名，为空时服务端默认使用 _v2_post_token。
  String get tokenField => captchaField.isNotEmpty
      ? captchaField
      : Constants.CAPTCHA_V2_DEFAULT_FIELD;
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
  static Future<String>? _pendingSolve;

  static bool get isVerifying => _pendingSolve != null;

  /// 解析响应体，命中 v2 风控时返回验证参数。
  static CaptchaV2Extra? parseCaptchaV2(dynamic raw) {
    if (raw is! Map) return null;
    final status = raw['messageStatus']?.toString();
    if (status != Constants.MESSAGE_STATUS_CAPTCHA_V2) return null;

    final extraRaw = raw['messageExtra'];
    Map<String, dynamic>? extraMap;
    if (extraRaw is String && extraRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(extraRaw);
        if (decoded is Map) {
          extraMap = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return null;
      }
    } else if (extraRaw is Map) {
      extraMap = Map<String, dynamic>.from(extraRaw);
    }
    if (extraMap == null) return null;

    final captchaId = extraMap['captchaId']?.toString() ?? '';
    if (captchaId.isEmpty) return null;

    return CaptchaV2Extra(
      captchaType: extraMap['captchaType']?.toString() ?? 'NEC',
      captchaId: captchaId,
      captchaField: extraMap['captchaField']?.toString() ?? '',
    );
  }

  /// 拼装服务端要求的令牌格式：NEC:<captchaId前8位>:<validate>
  static String buildToken(CaptchaV2Extra extra, String validate) {
    final prefix = extra.captchaType.isNotEmpty ? extra.captchaType : 'NEC';
    final idPrefix = extra.captchaId.length >= 8
        ? extra.captchaId.substring(0, 8)
        : extra.captchaId;
    return '$prefix:$idPrefix:$validate';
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
