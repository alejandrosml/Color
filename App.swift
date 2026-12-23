import PhotosUI
import UIKit
import UniformTypeIdentifiers

@main
class Delegate: UIResponder, UIApplicationDelegate {
  var window: UIWindow?
  func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    window = UIWindow(frame: UIScreen.main.bounds)
    window?.rootViewController = Page()
    window?.makeKeyAndVisible()
    return true
  }
}

final class Page: UIViewController, UIDocumentPickerDelegate, PHPickerViewControllerDelegate,
  UIAdaptivePresentationControllerDelegate
{
  let log = UILabel()
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .white
    log.accessibilityIdentifier = "journal"
    log.numberOfLines = 0
    log.text = "-"
    let stack = UIStackView(arrangedSubviews: ["photos", "ouvrir", "copier"].map { name in
      let b = UIButton(type: .system, primaryAction: UIAction(title: name) { _ in self.show(name) })
      b.accessibilityIdentifier = name
      return b
    } + [log])
    stack.axis = .vertical
    stack.spacing = 30
    stack.frame = CGRect(x: 40, y: 200, width: 300, height: 400)
    view.addSubview(stack)
  }
  func say(_ s: String) { log.text = (log.text ?? "") + " " + s }
  func show(_ name: String) {
    log.text = name
    let picker: UIViewController
    if name == "photos" {
      var c = PHPickerConfiguration()
      c.filter = .images
      let p = PHPickerViewController(configuration: c)
      p.delegate = self
      picker = p
    } else if name == "ouvrir" {
      let p = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
      p.delegate = self
      picker = p
    } else {
      let f = FileManager.default.temporaryDirectory.appendingPathComponent("essai.txt")
      try? Data("essai".utf8).write(to: f)
      let p = UIDocumentPickerViewController(forExporting: [f], asCopy: true)
      p.delegate = self
      picker = p
    }
    present(picker, animated: true)
    picker.presentationController?.delegate = self
    watch(picker)
  }
  func watch(_ picker: UIViewController) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self, weak picker] in
      guard let self = self else { return }
      if self.presentedViewController == nil { self.say("PARTI"); return }
      if let picker = picker { self.watch(picker) }
    }
  }
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    say("didFinishPicking(\(results.count))")
    picker.dismiss(animated: true)
  }
  func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { say("wasCancelled") }
  func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { say("didPick") }
  func presentationControllerDidDismiss(_ p: UIPresentationController) { say("didDismiss") }
}
