// SPDX-License-Identifier: Apache-2.0
import Foundation
@preconcurrency import WebKit

public struct ReaderModeInstallation {
  public let cache: any ReaderModeCache
  public let schemeHandler: ReaderModeSchemeHandler
  public let scheme: String
  /// The world the extractor script runs in. Pass it to `ReaderModeController`.
  public let contentWorld: WKContentWorld
}

extension ReaderModeInstallation: @unchecked Sendable {}

extension WKUserScript {
  /// The extractor script alone, for a browser that sets its content
  /// controller's scripts again itself after `installReaderMode`: it runs at
  /// document end, in the main frame, in the given world.
  public static func readerMode(in contentWorld: WKContentWorld = .page) throws -> WKUserScript {
    WKUserScript(
      source: try ReaderModeScriptBuilder.userScriptSource(),
      injectionTime: .atDocumentEnd,
      forMainFrameOnly: true,
      in: contentWorld
    )
  }
}

extension WKWebViewConfiguration {
  /// Installs the extractor script and the reader page's scheme handler.
  ///
  /// - Parameter contentWorld: The world the extractor runs in. In the
  ///   page's own world (the default) the page's scripts can see it and
  ///   change what it returns; a browser should pass a world of its own,
  ///   which they cannot reach, and give the same world to
  ///   `ReaderModeController`.
  @discardableResult
  public func installReaderMode(
    cache: any ReaderModeCache = MemoryReaderModeCache(),
    renderer: ReaderModeRenderer = ReaderModeRenderer(),
    scheme: String = ReaderModeScheme.defaultScheme,
    contentWorld: WKContentWorld = .page
  ) throws -> ReaderModeInstallation {
    userContentController.addUserScript(try WKUserScript.readerMode(in: contentWorld))

    let schemeHandler = ReaderModeSchemeHandler(
      cache: cache,
      renderer: renderer,
      scheme: scheme
    )
    setURLSchemeHandler(schemeHandler, forURLScheme: scheme)

    return ReaderModeInstallation(cache: cache, schemeHandler: schemeHandler, scheme: scheme, contentWorld: contentWorld)
  }
}
