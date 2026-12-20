// SPDX-License-Identifier: Apache-2.0
import Foundation
import Testing
import WebKit

@testable @_spi(Benchmarking) import WebKitReaderMode

/// The extractor runs in the world it was installed in: the controller
/// finds the article there, and the page's own scripts cannot see it.
@MainActor
@Test func theExtractorRunsInItsOwnWorld() async throws {
  let configuration = WKWebViewConfiguration()
  let world = WKContentWorld.world(name: "ReaderModeTests")
  let installation = try configuration.installReaderMode(contentWorld: world)
  #expect(installation.contentWorld == world)
  let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
  let paragraph = String(
    repeating: "The reader shows the words of an article without the rest of the page around them. ",
    count: 12)
  let html = """
    <!doctype html><html lang="en"><head><title>An Article</title></head><body>
    <nav>Home · About</nav>
    <article><h1>An Article</h1>\((0..<8).map { _ in "<p>\(paragraph)</p>" }.joined())</article>
    <script>window.pageSaw = typeof window.__WebKitReaderMode;</script>
    </body></html>
    """
  webView.loadHTMLString(html, baseURL: URL(string: "https://example.com/an-article"))
  let end = Date().addingTimeInterval(10)
  while webView.isLoading || webView.url == nil {
    guard Date() < end else {
      Issue.record("the page did not load")
      return
    }
    try await Task.sleep(for: .milliseconds(20))
  }

  // The page's world, after the extractor was added at document end.
  let seen = try await webView.evaluateJavaScript("typeof window.__WebKitReaderMode") as? String
  #expect(seen == "undefined", "the page's scripts see the extractor")

  let controller = ReaderModeController(webView: webView, cache: installation.cache, contentWorld: world)
  #expect(await controller.checkReadability() == .available)
  let article = try await controller.extractArticle()
  #expect(article.title == "An Article")
  #expect(article.contentHTML.contains("The reader shows the words"))

  // Installed in the page's world, as before, the page sees it.
  let pageConfiguration = WKWebViewConfiguration()
  try pageConfiguration.installReaderMode()
  let pageView = WKWebView(frame: .zero, configuration: pageConfiguration)
  pageView.loadHTMLString(html, baseURL: URL(string: "https://example.com/an-article"))
  while pageView.isLoading || pageView.url == nil { try await Task.sleep(for: .milliseconds(20)) }
  #expect(try await pageView.evaluateJavaScript("typeof window.__WebKitReaderMode") as? String == "object")
}

@MainActor
@Test func theScriptAloneIsTheOneInstalled() throws {
  let world = WKContentWorld.world(name: "ReaderModeTests")
  let script = try WKUserScript.readerMode(in: world)
  #expect(script.injectionTime == .atDocumentEnd)
  #expect(script.isForMainFrameOnly)
  #expect(script.source == (try ReaderModeScriptBuilder.userScriptSource()))
  let configuration = WKWebViewConfiguration()
  try configuration.installReaderMode(contentWorld: world)
  #expect(configuration.userContentController.userScripts.map(\.source) == [script.source])
}
