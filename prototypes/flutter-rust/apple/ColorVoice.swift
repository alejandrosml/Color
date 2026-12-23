// SPDX-License-Identifier: MIT
// The same on the Mac, the iPhone and the iPad: both Xcode projects compile this file.
import AVFoundation
import Foundation
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

/// « Color parle » (Color 1.5): the voice of the device says a few words for a
/// child who does not read yet: the name of a tool, an advice, the card of an
/// animal. The voice is the one the person chose in the settings of the
/// device, and nothing leaves it. The other side is lib/voice.dart. The last
/// sentence is what matters: it cuts the one before.
final class ColorVoice {
  // To find a voice, or to open the one that speaks, can take the system a
  // while: never on the thread of the interface, which draws meanwhile. One
  // thing at a time, in their order.
  private let work = DispatchQueue(label: "org.edupaint.voice", qos: .userInitiated)
  private lazy var synthesizer = AVSpeechSynthesizer()
  // As `ready` found them, when « Color parle » was last switched on or a
  // language chosen.
  private var voices: [String: AVSpeechSynthesisVoice] = [:]

  /// Longer than any text of Color.
  private static let mostCharacters = 4096

  func answer(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let method = call.method
    guard ["ready", "say", "stop"].contains(method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    let values = call.arguments as? [String: Any]
    let language = values?["language"] as? String ?? ""
    let text = values?["text"] as? String ?? ""
    work.async {
      var said: Any?
      switch method {
      case "ready":
        self.voices[language] = AVSpeechSynthesisVoice(language: language)
        said = self.voices[language] != nil
      case "say": said = self.say(text, language)
      default: self.stop()
      }
      let answer = said
      DispatchQueue.main.async { result(answer) }
    }
  }

  private func say(_ text: String, _ language: String) -> Bool {
    guard !text.isEmpty, text.count <= ColorVoice.mostCharacters,
          let voice = voices[language] ?? AVSpeechSynthesisVoice(language: language) else {
      return false
    }
    voices[language] = voice
    stop()
    let sentence = AVSpeechUtterance(string: text)
    sentence.voice = voice
    // A little slower than the voice's own pace.
    sentence.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
    synthesizer.speak(sentence)
    return true
  }

  private func stop() {
    if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
  }
}
