import 'dart:io';
import 'package:geolocator/geolocator.dart';

LocationSettings roadProLocationSettings({required bool background, required bool navigation}) {
  final accuracy = navigation ? LocationAccuracy.bestForNavigation : LocationAccuracy.high;
  if (Platform.isAndroid) {
    return AndroidSettings(accuracy: accuracy, distanceFilter: 0,
      intervalDuration: Duration(seconds: navigation ? 1 : 5),
      foregroundNotificationConfig: background ? const ForegroundNotificationConfig(
        notificationTitle: 'ROAD PRO sürüş bağlantısı',
        notificationText: 'Konum paylaşımı veya navigasyon açık. Uygulamadan durdurabilirsiniz.',
        notificationChannelName: 'ROAD PRO sürüş',
        enableWakeLock: true, setOngoing: true,
      ) : null);
  }
  return LocationSettings(accuracy: accuracy, distanceFilter: 0);
}
