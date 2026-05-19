import 'dart:html' as html;
import 'speech_service.dart';

SpeechService getSpeechService() => SpeechServiceWeb();

class SpeechServiceWeb implements SpeechService {
  html.SpeechRecognition? _speechRecognition;

  @override
  bool get isSupported {
    try {
      return html.SpeechRecognition.supported;
    } catch (_) {
      return false;
    }
  }

  @override
  void init({
    required Function(String transcript) onResult,
    required Function(dynamic error) onError,
  }) {
    try {
      if (html.SpeechRecognition.supported) {
        _speechRecognition = html.SpeechRecognition();
        _speechRecognition!.continuous = false;
        _speechRecognition!.interimResults = false;
        _speechRecognition!.lang = 'ur-PK'; // Bilingual and native Urdu transcription

        _speechRecognition!.onResult.listen((event) {
          final dynamic results = event.results;
          if (results != null) {
            final String? transcript = results[0][0].transcript;
            if (transcript != null && transcript.trim().isNotEmpty) {
              onResult(transcript);
            }
          }
        });

        _speechRecognition!.onError.listen((error) {
          onError(error);
        });
      }
    } catch (e) {
      onError(e);
    }
  }

  @override
  void start() {
    _speechRecognition?.start();
  }

  @override
  void stop() {
    _speechRecognition?.stop();
  }

  @override
  void speak(String text) {
    try {
      final window = html.window;
      final synth = window.speechSynthesis;
      if (synth != null) {
        // Cancel previous speech
        synth.cancel();

        final cleanText = text
            .replaceAll(RegExp(r'\*\*'), '') // Remove markdown bold
            .replaceAll(RegExp(r'[\u{1F300}-\u{1F6FF}]', unicode: true), '') // Remove emojis
            .replaceAll(RegExp(r'[\u{1F900}-\u{1F9FF}]', unicode: true), '')
            .replaceAll(RegExp(r'[\u{2600}-\u{26FF}]', unicode: true), '');

        final utterance = html.SpeechSynthesisUtterance(cleanText);

        // Detect language context
        bool hasUrduScript = RegExp(r'[\u0600-\u06FF]').hasMatch(cleanText);
        bool isRomanUrdu = cleanText.toLowerCase().contains("mubarak") || 
                           cleanText.toLowerCase().contains("bhai") || 
                           cleanText.toLowerCase().contains("booking") || 
                           cleanText.toLowerCase().contains("gigs") || 
                           cleanText.toLowerCase().contains("karein") || 
                           cleanText.toLowerCase().contains("hoon") ||
                           cleanText.toLowerCase().contains("karo") ||
                           cleanText.toLowerCase().contains("he") ||
                           cleanText.toLowerCase().contains("ni");

        if (hasUrduScript || isRomanUrdu) {
          utterance.lang = 'ur-PK'; 
        } else {
          utterance.lang = 'en-US';
        }

        synth.speak(utterance);
      }
    } catch (_) {}
  }
}
