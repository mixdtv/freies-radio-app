import UIKit
import Flutter

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// Owned by the app rather than by the scene: iOS may disconnect the scene of
  /// an app that keeps playing in the background, and the Dart side, with the
  /// audio player in it, has to survive that.
  private lazy var flutterEngine = FlutterEngine(name: "main")

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    flutterEngine.run()
    GeneratedPluginRegistrant.register(with: flutterEngine)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func connect(to windowScene: UIWindowScene) -> UIWindow {
    // An engine shows in one view controller at a time; drop one left over from
    // a scene that was disconnected.
    flutterEngine.viewController = nil
    let window = UIWindow(windowScene: windowScene)
    window.rootViewController = FlutterViewController(
      engine: flutterEngine, nibName: nil, bundle: nil)
    // FlutterAppDelegate looks here for the view controller to send links to.
    self.window = window
    window.makeKeyAndVisible()
    return window
  }
}

/// Scenes are mandatory for apps built with the iOS 27 SDK. Flutter 3.24 has no
/// support for them, so this creates the window and passes links on to
/// FlutterAppDelegate, which iOS no longer calls for them itself.
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  private var appDelegate: AppDelegate? {
    UIApplication.shared.delegate as? AppDelegate
  }

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else { return }
    window = appDelegate?.connect(to: windowScene)

    // Links that launched the app.
    self.scene(scene, openURLContexts: connectionOptions.urlContexts)
    connectionOptions.userActivities.forEach { self.scene(scene, continue: $0) }
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts {
      _ = appDelegate?.application(.shared, open: context.url, options: [:])
    }
  }

  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    _ = appDelegate?.application(
      .shared, continue: userActivity, restorationHandler: { _ in })
  }
}
