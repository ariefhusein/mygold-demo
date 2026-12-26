import UniformTypeIdentifiers
import WebKit

/// Melayani halaman aplikasi dari dalam HP, tanpa internet.
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "mygold-app"
    static let home = URL(string: "\(scheme)://app/index.html")!

    private let root = Bundle.main.bundleURL.appending(path: "Web", directoryHint: .isDirectory).standardizedFileURL

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let file = root.appending(path: url.path).standardizedFileURL
        guard file.path.hasPrefix(root.path + "/"), let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let mime = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        let type = mime.hasPrefix("text/") ? mime + "; charset=utf-8" : mime
        let headers = ["Content-Type": type, "Content-Length": String(data.count)]
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}
