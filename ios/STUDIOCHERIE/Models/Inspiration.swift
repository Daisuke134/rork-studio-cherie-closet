//
//  Inspiration.swift
//

import Foundation
import SwiftData

@Model
final class Inspiration {
    var id: UUID = UUID()
    @Attribute(.externalStorage) var imageData: Data?
    var title: String = ""
    var tagsRaw: [String] = []
    var note: String = ""
    var addedAt: Date = Date()

    init(imageData: Data? = nil, title: String = "", tags: [String] = [], note: String = "") {
        self.id = UUID()
        self.imageData = imageData
        self.title = title
        self.tagsRaw = tags
        self.note = note
        self.addedAt = Date()
    }
}
