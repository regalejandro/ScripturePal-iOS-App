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
    /// Language of the book names ("en" or "es"). Absent in older data, which
    /// is all English.
    let language: String?
    let books: [Book]

    var languageCode: String { language ?? "en" }
}

struct Book: Codable, Identifiable, Hashable {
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
        case "OT", "OLD", "OLD TESTAMENT": return String(localized: "Old Testament")
        case "NT", "NEW", "NEW TESTAMENT": return String(localized: "New Testament")
        default: return section
        }
    }
}
