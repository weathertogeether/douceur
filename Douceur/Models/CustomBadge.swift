import Foundation
import SwiftData

@Model
final class CustomBadge {
    @Attribute(.unique) var id: String = UUID().uuidString
    var title: String = ""
    var systemImage: String = "tag"
    var createdAt: Date = Date.now

    init(title: String, systemImage: String = "tag") {
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.systemImage = systemImage
    }
}
