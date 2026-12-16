//
//  DataModel.swift
//  ScripturePal
//
//  Created by Alejandro Regalado on 11/18/25.
//

import Foundation

struct BibleData: Codable {
    let translations: [String: Translation]
}

struct Translation: Codable {
    let tradition: String
    let books: [Book]
}

struct Book: Codable, Identifiable {
    let id: Int
    let name: String
    let chapters: Int
    let groups: [String]
    let section: String
    let canonicalKey: String
}

struct ChapterPointer: Codable {
    let bookID: Int
    let bookName: String
    let chapter: Int
    let canonicalKey: String
}

extension Book {
    /// Full testament name, expanded from the stored abbreviation (e.g. "OT").
    var testamentLabel: String {
        switch section.trimmingCharacters(in: .whitespaces).uppercased() {
        case "OT", "OLD", "OLD TESTAMENT": return "Old Testament"
        case "NT", "NEW", "NEW TESTAMENT": return "New Testament"
        default: return section
        }
    }
}
