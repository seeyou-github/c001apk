import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:get/get.dart';

import '../../constants/constants.dart';

/// 网易易盾 v2 滑块验证码弹窗。
/// 验证成功时通过 Get.back(result: validate) 返回 validate token。
class CaptchaV2Dialog extends StatefulWidget {
  const CaptchaV2Dialog({super.key, required this.captchaId});

  final String captchaId;

  @override
  State<CaptchaV2Dialog> createState() => _CaptchaV2DialogState();
}

class _CaptchaV2DialogState extends State<CaptchaV2Dialog> {
  InAppWebViewController? _controller;
  bool _isLoading = true;
  String? _error;
  bool _completed = false;

  static const String _html = '''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
  <style>
    html, body { margin: 0; padding: 0; background: #ffffff; }
    #captcha { width: 100%; padding: 8px 12px; box-sizing: border-box; }
  </style>
</head>
<body>
  <div id="captcha"></div>
</body>
</html>
''';

  static const String _verifyScript = '''
if (!window.initNECaptcha) {
  await new Promise(function(resolve, reject) {
    var existing = document.querySelector('script[data-necaptcha-loader]');
    if (existing) {
      existing.addEventListener('load', resolve);
      existing.addEventListener('error', function() {
        reject(new Error('load captcha js failed'));
      });
      return;
    }
    var s = document.createElement('script');
    s.src = jsUrl;
    s.async = true;
    s.setAttribute('data-necaptcha-loader', '1');
    s.onload = resolve;
    s.onerror = function() { reject(new Error('load captcha js failed')); };
    document.head.appendChild(s);
  });
}
var container = document.getElementById('captcha');
if (container) { container.innerHTML = ''; }
return await new Promise(function(resolve, reject) {
  window.initNECaptcha({
    captchaId: captchaId,
    element: '#captcha',
    mode: 'embed',
    width: '100%',
    onVerify: function(err, data) {
      if (!err && data && data.validate) {
        resolve(data.validate);
      }
    },
    onError: function(err) {
      reject(new Error('captcha error: ' + String(err)));
    }
  }, function(instance) {
    window.__necaptchaInstance = instance;
  }, function(err) {
    reject(new Error('initNECaptcha failed: ' + String(err)));
  });
});
''';

  void _finish([String? result]) {
    if (_completed) return;
    _completed = true;
    Get.back(result: result);
  }

  Future<void> _startVerify(InAppWebViewController controller) async {
    if (_completed) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await controller.callAsyncJavaScript(
        functionBody: _verifyScript,
        arguments: {
          'captchaId': widget.captchaId,
          'jsUrl': Constants.CAPTCHA_V2_JS_URL,
        },
      );
      if (result?.error != null && result!.error!.isNotEmpty) {
        throw result.error!;
      }
      final validate = result?.value?.toString();
      if (validate == null || validate.isEmpty) {
        throw '未获取到验证码';
      }
      _finish(validate);
    } catch (e) {
      if (mounted && !_completed) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseUri = WebUri.uri(Uri.parse(Constants.CAPTCHA_V2_BASE_URL));
    return AlertDialog(
      title: const Text('安全验证'),
      contentPadding: const EdgeInsets.only(top: 8, bottom: 8),
      content: SizedBox(
        width: 320,
        height: 240,
        child: Stack(
          alignment: Alignment.center,
          children: [
            InAppWebView(
              initialData: InAppWebViewInitialData(
                data: _html,
                baseUrl: baseUri,
                historyUrl: baseUri,
              ),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                javaScriptCanOpenWindowsAutomatically: true,
                mediaPlaybackRequiresUserGesture: false,
                useHybridComposition: false,
                mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
                supportZoom: false,
                displayZoomControls: false,
              ),
              onWebViewCreated: (controller) => _controller = controller,
              onLoadStop: (controller, url) => _startVerify(controller),
            ),
            if (_isLoading) const CircularProgressIndicator(),
            if (_error != null && !_isLoading)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '验证加载失败，请重试',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _error!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        final controller = _controller;
                        if (controller != null) {
                          _startVerify(controller);
                        }
                      },
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _finish(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}
