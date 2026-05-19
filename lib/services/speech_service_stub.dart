import 'speech_service.dart';

SpeechService getSpeechService() => SpeechServiceStub();

class SpeechServiceStub implements SpeechService {
  @override
  bool get isSupported => false;

  @override
  void init({
    required Function(String transcript) onResult,
    required Function(dynamic error) onError,
  }) {}

  @override
  void start() {}

  @override
  void stop() {}

  @override
  void speak(String text) {}
}
