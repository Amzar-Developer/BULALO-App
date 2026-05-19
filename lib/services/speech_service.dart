import 'speech_service_stub.dart'
    if (dart.library.html) 'speech_service_web.dart';

abstract class SpeechService {
  static SpeechService? _instance;
  static SpeechService get instance {
    _instance ??= getSpeechService();
    return _instance!;
  }

  bool get isSupported;
  void init({
    required Function(String transcript) onResult,
    required Function(dynamic error) onError,
  });
  void start();
  void stop();
  void speak(String text);
}
