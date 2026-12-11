import AppKit
import SwiftUI

struct ClipCard: View {
    let item: ClipItem
    let image: NSImage?
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(10)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.9))
        }
        .frame(width: 220)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(isSelected ? Color.accentColor : .white.opacity(0.1), lineWidth: isSelected ? 3 : 1)
        )
        .contentShape(Rectangle())
    }

    private var header: some View {
        let icon = AppIcon.icon(for: item.sourceBundleID)
        return HStack(spacing: 6) {
            if let icon {
                Image(nsImage: icon).resizable().frame(width: 18, height: 18)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(item.sourceName ?? "Unknown").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(item.kind.rawValue.capitalized).font(.system(size: 10)).opacity(0.8)
            }
            Spacer(minLength: 4)
            TimelineView(.everyMinute) { _ in
                Text(Self.age(of: item.copiedAt)).font(.system(size: 10)).opacity(0.8)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: AppIcon.tint(for: item.sourceBundleID)))
    }

    @ViewBuilder private var preview: some View {
        switch item.kind {
        case .text:
            Text(item.text ?? "")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .lineLimit(12)
                .truncationMode(.tail)
        case .image:
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Image unavailable").foregroundStyle(.secondary)
            }
        case .file:
            let paths = (item.text ?? "").split(separator: "\n").map(String.init)
            VStack(alignment: .leading, spacing: 6) {
                if let first = paths.first {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: first)).resizable().frame(width: 48, height: 48)
                }
                ForEach(paths.prefix(5), id: \.self) { path in
                    Text((path as NSString).lastPathComponent).font(.system(size: 11)).lineLimit(1)
                }
                if paths.count > 5 {
                    Text("+\(paths.count - 5) more").font(.system(size: 10)).foregroundStyle(.secondary)
                }
            }
        }
    }

    private static func age(of date: Date) -> String {
        let s = Int(Date().timeIntervalSince(date))
        switch s {
        case ..<60: return "now"
        case ..<3600: return "\(s / 60)m ago"
        case ..<86400: return "\(s / 3600)h ago"
        default: return "\(s / 86400)d ago"
        }
    }
}

@MainActor
enum AppIcon {
    private static var icons: [String: NSImage] = [:]
    private static var tints: [String: NSColor] = [:]

    static func icon(for bundleID: String?) -> NSImage? {
        guard let bundleID else { return nil }
        if let cached = icons[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icons[bundleID] = icon
        return icon
    }

    static func tint(for bundleID: String?) -> NSColor {
        guard let bundleID, let icon = icon(for: bundleID) else { return .systemGray }
        if let cached = tints[bundleID] { return cached }
        let color = averageColor(of: icon) ?? .systemGray
        tints[bundleID] = color
        return color
    }

    /// Downsampling into one pixel lets Core Graphics do the averaging.
    private static func averageColor(of image: NSImage) -> NSColor? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 4, bitsPerPixel: 32),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: 1, height: 1))
        NSGraphicsContext.restoreGraphicsState()
        guard let p = rep.bitmapData, p[3] > 0 else { return nil }
        // Pixels are premultiplied; un-premultiply, then darken so white header text stays legible.
        let a = CGFloat(p[3])
        func channel(_ i: Int) -> CGFloat { CGFloat(p[i]) / a * 0.75 }
        return NSColor(deviceRed: channel(0), green: channel(1), blue: channel(2), alpha: 1)
    }
}
