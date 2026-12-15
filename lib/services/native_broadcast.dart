import 'package:flutter/services.dart';

/// Android tarafındaki yayın ekranlarını açar.
/// - Ana telefon (yönetmen): kameralar arası geçiş + YouTube'a RTMP yayın
/// - Kamera telefonu: görüntüyü yerel ağda ana telefona gönderir
class NativeBroadcast {
  static const _channel = MethodChannel('hakkari_lig/broadcast');

  static Future<void> openDirector({
    required String rtmpUrl,
    required String streamKey,
    int? matchId,
  }) =>
      _channel.invokeMethod('openDirector', {
        'rtmpUrl': rtmpUrl,
        'streamKey': streamKey,
        'matchId': matchId,
      });

  static Future<void> openCamera({required String cameraName}) =>
      _channel.invokeMethod('openCamera', {'cameraName': cameraName});
}
