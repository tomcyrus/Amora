import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Deterministically rasterize the native vector master. No image-generation API is used.
@main struct RenderAtmoraBranding {
    @MainActor static func main() throws {
        let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
        let catalog = root.appendingPathComponent("MyApp/Assets.xcassets")
        let icon = catalog.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
        let symbol = catalog.appendingPathComponent("BrandMark.imageset", isDirectory: true)
        let background = catalog.appendingPathComponent("LaunchBackground.colorset", isDirectory: true)
        for folder in [icon, symbol, background] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        var images: [[String: Any]] = []
        for appearance in BrandAppearance.allCases {
            let filename = "AppIcon-\(appearance.rawValue).png"
            try render(AtmoraAppIconArtwork(appearance: appearance), size: 1024, opaque: true, to: icon.appendingPathComponent(filename))
            var entry: [String: Any] = ["filename": filename, "idiom": "universal", "platform": "ios", "size": "1024x1024"]
            if appearance != .standard { entry["appearances"] = [["appearance": "luminosity", "value": appearance.rawValue]] }
            images.append(entry)
        }
        try json(["images": images, "info": ["author": "xcode", "version": 1]], to: icon.appendingPathComponent("Contents.json"))
        try render(AtmoraBrandSymbol(), size: 512, opaque: false, to: symbol.appendingPathComponent("BrandMark.png"))
        try json(["images": [["filename": "BrandMark.png", "idiom": "universal"]], "info": ["author": "xcode", "version": 1]], to: symbol.appendingPathComponent("Contents.json"))
        try json(["colors": [["idiom": "universal", "color": ["color-space": "srgb", "components": ["red": "0.047", "green": "0.063", "blue": "0.125", "alpha": "1.000"]]]], "info": ["author": "xcode", "version": 1]], to: background.appendingPathComponent("Contents.json"))
        let previews = root.appendingPathComponent("Design/Previews", isDirectory: true)
        try FileManager.default.createDirectory(at: previews, withIntermediateDirectories: true)
        try render(BrandingIconOverview(), width: 1120, height: 480, opaque: true, to: previews.appendingPathComponent("app-icons.png"))
        print("Rendered three 1024×1024 opaque app icons and the shared transparent launch mark.")
    }
    @MainActor static func render<V: View>(_ view: V, size: Int, opaque: Bool, to url: URL) throws {
        try render(view, width: size, height: size, opaque: opaque, to: url)
    }
    @MainActor static func render<V: View>(_ view: V, width: Int, height: Int, opaque: Bool, to url: URL) throws {
        let renderer = ImageRenderer(content: view.frame(width: CGFloat(width), height: CGFloat(height)))
        renderer.scale = 1
        guard let image = renderer.cgImage else { throw CocoaError(.fileWriteUnknown) }
        let color = CGColorSpace(name: CGColorSpace.sRGB)!
        let alpha = opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: color, bitmapInfo: alpha.rawValue) else { throw CocoaError(.fileWriteUnknown) }
        if opaque { context.setFillColor(CGColor(red: 0.047, green: 0.063, blue: 0.125, alpha: 1)); context.fill(CGRect(x: 0, y: 0, width: width, height: height)) }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let result = context.makeImage(), let writer = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw CocoaError(.fileWriteUnknown) }
        CGImageDestinationAddImage(writer, result, nil)
        guard CGImageDestinationFinalize(writer) else { throw CocoaError(.fileWriteUnknown) }
    }
    static func json(_ data: [String: Any], to url: URL) throws {
        try JSONSerialization.data(withJSONObject: data, options: [.prettyPrinted, .sortedKeys]).write(to: url, options: .atomic)
    }
}

struct BrandingIconOverview: View {
    var body: some View {
        ZStack {
            Color(red: 0.047, green: 0.063, blue: 0.125)
            VStack(alignment: .leading, spacing: 30) {
                Text("atmora / app icons").font(.system(size: 21, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                HStack(spacing: 72) {
                    ForEach(BrandAppearance.allCases, id: \.rawValue) { appearance in
                        VStack(spacing: 18) {
                            AtmoraAppIconArtwork(appearance: appearance)
                                .frame(width: 240, height: 240)
                                .clipShape(RoundedRectangle(cornerRadius: 54, style: .continuous))
                            Text(appearance == .standard ? "Default" : appearance.rawValue.capitalized)
                                .font(.system(size: 15, weight: .medium)).foregroundStyle(.white.opacity(0.65))
                        }
                    }
                }
            }
        }
    }
}
