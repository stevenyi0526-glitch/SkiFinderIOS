import SwiftUI
import UIKit

/// Resolves an image URL — absolute http(s) URLs are used as-is; relative paths
/// like `/resorts/foo.jpg` are joined to the configured `APIConfig.baseURL` so
/// iOS pulls the same assets the web client serves out of `public/`.
struct AsyncRemoteImage: View {
    let url: String?
    var contentMode: ContentMode = .fill
    /// Icon shown while loading or when the image can't be loaded.
    var placeholderSystemImage: String = "mountain.2.fill"
    var placeholderTint: Color = .white

    @State private var image: UIImage?

    private var resolved: URL? {
        guard let s = url, !s.isEmpty else { return nil }
        if s.hasPrefix("http://") || s.hasPrefix("https://") {
            return URL(string: s)
        }
        let path = s.hasPrefix("/") ? s : "/\(s)"
        return URL(string: APIConfig.baseURL + path)
    }

    var body: some View {
        Color(.systemGray5)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(.opacity)
                        // The image is decorative. `.clipped()` clips DRAWING but
                        // NOT hit-testing, so a scaled-to-fill photo taller/wider
                        // than the frame silently extended the tap target of any
                        // enclosing Button/NavigationLink beyond the visible
                        // bounds — stealing taps from neighboring controls (e.g.
                        // Home's "View All" above the first resort card).
                        .allowsHitTesting(false)
                } else {
                    placeholder
                }
            }
            .clipped()
            // Confine this view's hit geometry to its own frame (the Color base
            // still fills it, so enclosing tappables keep full-frame coverage).
            .contentShape(Rectangle())
            .task(id: resolved) {
                guard let u = resolved else { image = nil; return }
                if let cached = ImageLoader.shared.cached(for: u) {
                    image = cached
                    return
                }
                if let loaded = await ImageLoader.shared.load(u) {
                    await MainActor.run { withAnimation(.easeInOut(duration: 0.2)) { image = loaded } }
                }
            }
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Color(.systemGray5), Color(.systemGray4)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: placeholderSystemImage)
                .font(.system(size: 32))
                .foregroundStyle(placeholderTint.opacity(0.6))
        }
    }
}

actor ImageLoader {
    static let shared = ImageLoader()

    private static let cache: NSCache<NSURL, UIImage> = {
        let c = NSCache<NSURL, UIImage>()
        c.countLimit = 200
        return c
    }()
    private var inflight: [URL: Task<UIImage?, Never>] = [:]

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.httpMaximumConnectionsPerHost = 12
        cfg.requestCachePolicy = .returnCacheDataElseLoad
        cfg.urlCache = URLCache(memoryCapacity: 32 * 1024 * 1024,
                                diskCapacity: 128 * 1024 * 1024,
                                diskPath: "skifinder-images")
        cfg.timeoutIntervalForRequest = 20
        return URLSession(configuration: cfg)
    }()

    nonisolated func cached(for url: URL) -> UIImage? {
        Self.cache.object(forKey: url as NSURL)
    }

    func load(_ url: URL) async -> UIImage? {
        if let img = Self.cache.object(forKey: url as NSURL) { return img }
        if let t = inflight[url] { return await t.value }
        let task = Task<UIImage?, Never> { [session] in
            do {
                let (data, _) = try await session.data(from: url)
                return UIImage(data: data)
            } catch {
                return nil
            }
        }
        inflight[url] = task
        let result = await task.value
        inflight[url] = nil
        if let r = result { Self.cache.setObject(r, forKey: url as NSURL) }
        return result
    }
}
