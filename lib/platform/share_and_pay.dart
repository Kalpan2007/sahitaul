import 'package:flutter/services.dart';

/// Platform actions for opening a UPI app and sharing text.
/// Tests pass a fake implementation so no platform channel is required.
abstract class ShareAndPay {
  const ShareAndPay();

  /// Opens an installed UPI app for [uri]. Returns false if no UPI app can
  /// handle the URI.
  Future<bool> launchUpi(String uri);

  /// Opens the system share sheet for [text]. Returns false if unavailable.
  Future<bool> shareText(String text, {String? subject});
}

class PlatformShareAndPay extends ShareAndPay {
  const PlatformShareAndPay();

  static const _channel = MethodChannel('sahitaul/actions');

  @override
  Future<bool> launchUpi(String uri) async {
    try {
      final ok = await _channel.invokeMethod<bool>('launchUpi', {'uri': uri});
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async {
    try {
      final ok = await _channel.invokeMethod<bool>('shareText', {
        'text': text,
        'subject': subject,
      });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
