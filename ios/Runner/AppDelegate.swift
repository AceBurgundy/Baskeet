import Flutter
import Foundation
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let bookmarkDefaultsKey = "baskeet.ios_folder_bookmark"
  private var activeScopedFolderURL: URL?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BaskeetBookmarksPlugin") {
      let channel = FlutterMethodChannel(
        name: "baskeet/bookmarks",
        binaryMessenger: registrar.messenger()
      )
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handleBookmarkCall(call: call, result: result)
      }
    }
  }

  private func handleBookmarkCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "saveFolderBookmark", "saveBookmark":
      let folderPath: String?
      if let str = call.arguments as? String {
        folderPath = str
      } else if let dict = call.arguments as? [String: Any] {
        folderPath = dict["path"] as? String
      } else {
        folderPath = nil
      }

      guard let validPath = folderPath, !validPath.isEmpty else {
        result(
          FlutterError(
            code: "INVALID_ARGS",
            message: "Expected non-empty folder path.",
            details: nil
          ))
        return
      }

      let folderURL = URL(fileURLWithPath: validPath, isDirectory: true)
      if activeScopedFolderURL?.standardizedFileURL != folderURL.standardizedFileURL {
        activeScopedFolderURL?.stopAccessingSecurityScopedResource()
        activeScopedFolderURL = nil
      }
      let accessed = folderURL.startAccessingSecurityScopedResource()
      if accessed {
        activeScopedFolderURL = folderURL
      }

      do {
        let data = try folderURL.bookmarkData(
          options: [],
          includingResourceValuesForKeys: nil,
          relativeTo: nil
        )
        UserDefaults.standard.set(data, forKey: Self.bookmarkDefaultsKey)
        result(folderURL.path)
      } catch {
        // Non-security-scoped sandbox directories may not require a bookmark; keep path usable.
        result(folderURL.path)
      }

    case "resolveFolderBookmark", "resolveBookmark":
      guard let data = UserDefaults.standard.data(forKey: Self.bookmarkDefaultsKey) else {
        result(nil)
        return
      }

      do {
        var isStale = false
        let resolvedURL = try URL(
          resolvingBookmarkData: data,
          options: [],
          relativeTo: nil,
          bookmarkDataIsStale: &isStale
        )

        if activeScopedFolderURL?.standardizedFileURL != resolvedURL.standardizedFileURL {
          activeScopedFolderURL?.stopAccessingSecurityScopedResource()
          activeScopedFolderURL = nil
        }
        if resolvedURL.startAccessingSecurityScopedResource() {
          activeScopedFolderURL = resolvedURL
        }

        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: resolvedURL.path, isDirectory: &isDir),
          isDir.boolValue
        else {
          activeScopedFolderURL?.stopAccessingSecurityScopedResource()
          activeScopedFolderURL = nil
          UserDefaults.standard.removeObject(forKey: Self.bookmarkDefaultsKey)
          result(nil)
          return
        }

        if isStale {
          if let refreshed = try? resolvedURL.bookmarkData(
            options: [],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
          ) {
            UserDefaults.standard.set(refreshed, forKey: Self.bookmarkDefaultsKey)
          }
        }

        result(resolvedURL.path)
      } catch {
        UserDefaults.standard.removeObject(forKey: Self.bookmarkDefaultsKey)
        result(nil)
      }

    case "stopAccessingFolder", "stopAccessing":
      activeScopedFolderURL?.stopAccessingSecurityScopedResource()
      activeScopedFolderURL = nil
      if let dict = call.arguments as? [String: Any], (dict["clear"] as? Bool) == true {
        UserDefaults.standard.removeObject(forKey: Self.bookmarkDefaultsKey)
      }
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
