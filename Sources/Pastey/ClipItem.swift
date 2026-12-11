import Foundation

struct ClipItem: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case text, image, file }

    let id: UUID
    let kind: Kind
    /// Plain text for `.text`, newline-joined paths for `.file`.
    let text: String?
    /// Filename inside the store's images directory.
    let imageFile: String?
    let sourceBundleID: String?
    let sourceName: String?
    var copiedAt: Date
}
