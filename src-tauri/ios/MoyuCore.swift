//
//  MoyuCore.swift
//  墨屿写作 · 独立数据层
//  完全脱离网页：数据是本地 JSON 文件，Swift 自己读写
//

import Foundation

// MARK: - 字数

extension String {
    /// 与旧版一致：中文字符逐个计数，西文按词计数
    var moyuWordCount: Int {
        if isEmpty { return 0 }
        var cn = 0
        var latinRuns = 0
        var inLatin = false
        for ch in self {
            if ch.isCJK { cn += 1; inLatin = false }
            else if ch.isLetter || ch.isNumber { if !inLatin { latinRuns += 1; inLatin = true } }
            else { inLatin = false }
        }
        return cn + latinRuns
    }
}

extension Character {
    var isCJK: Bool {
        guard let v = unicodeScalars.first?.value else { return false }
        return (0x3400...0x4DBF).contains(v) || (0x4E00...0x9FFF).contains(v)
            || (0xF900...0xFAFF).contains(v) || (0x3040...0x30FF).contains(v)
    }
}

// MARK: - 模型

struct MoyuChapter: Codable {
    var id: String = MoyuID.make()
    var title: String = ""
    var content: String = ""
    var updatedAt: Double = Date().timeIntervalSince1970 * 1000

    var words: Int { content.moyuWordCount }

    enum CodingKeys: String, CodingKey { case id, title, content, updatedAt }

    init(id: String = MoyuID.make(), title: String, content: String, updatedAt: Double) {
        self.id = id; self.title = title; self.content = content; self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? MoyuID.make()
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        content = (try? c.decode(String.self, forKey: .content)) ?? ""
        updatedAt = (try? c.decode(Double.self, forKey: .updatedAt)) ?? 0
    }
}

struct MoyuBook: Codable {
    var id: String
    var title: String
    var author: String
    var desc: String
    var guide: Bool
    var cover: Int
    var chapters: [MoyuChapter]
    var createdAt: Double
    var updatedAt: Double

    var words: Int { chapters.reduce(0) { $0 + $1.words } }

    enum CodingKeys: String, CodingKey {
        case id, title, author, desc, guide, cover, chapters, createdAt, updatedAt
    }

    init(id: String, title: String, author: String = "", desc: String = "",
         guide: Bool = false, cover: Int = 0, chapters: [MoyuChapter] = []) {
        self.id = id; self.title = title; self.author = author; self.desc = desc
        self.guide = guide; self.cover = cover; self.chapters = chapters
        let now = Date().timeIntervalSince1970 * 1000
        self.createdAt = now; self.updatedAt = now
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? MoyuID.make()
        title = (try? c.decode(String.self, forKey: .title)) ?? "未命名"
        author = (try? c.decode(String.self, forKey: .author)) ?? ""
        desc = (try? c.decode(String.self, forKey: .desc)) ?? ""
        guide = (try? c.decode(Bool.self, forKey: .guide)) ?? false
        cover = (try? c.decode(Int.self, forKey: .cover)) ?? 0
        chapters = (try? c.decode([MoyuChapter].self, forKey: .chapters)) ?? []
        createdAt = (try? c.decode(Double.self, forKey: .createdAt)) ?? 0
        updatedAt = (try? c.decode(Double.self, forKey: .updatedAt)) ?? 0
    }
}

struct MoyuIdea: Codable {
    var id: String
    var text: String
    var tag: String
    var createdAt: Double

    enum CodingKeys: String, CodingKey { case id, text, tag, createdAt }

    init(text: String, tag: String = "") {
        id = MoyuID.make(); self.text = text; self.tag = tag
        createdAt = Date().timeIntervalSince1970 * 1000
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? MoyuID.make()
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
        tag = (try? c.decode(String.self, forKey: .tag)) ?? ""
        createdAt = (try? c.decode(Double.self, forKey: .createdAt)) ?? 0
    }
}

/// 世界观条目：人物 / 地点 / 势力 / 物件 / 时间线
struct MoyuWorldItem: Codable {
    var id: String
    var kind: String
    var name: String
    var note: String
    var createdAt: Double

    enum CodingKeys: String, CodingKey { case id, kind, name, note, createdAt }

    init(kind: String, name: String, note: String = "") {
        id = MoyuID.make(); self.kind = kind; self.name = name; self.note = note
        createdAt = Date().timeIntervalSince1970 * 1000
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(String.self, forKey: .id)) ?? MoyuID.make()
        kind = (try? c.decode(String.self, forKey: .kind)) ?? "chars"
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        note = (try? c.decode(String.self, forKey: .note)) ?? ""
        createdAt = (try? c.decode(Double.self, forKey: .createdAt)) ?? 0
    }
}

enum MoyuID {
    static func make() -> String {
        let a = String(UUID().uuidString.prefix(8)).lowercased()
        let b = String(Int(Date().timeIntervalSince1970 * 1000) % 100000, radix: 36)
        return a + b
    }
}

// MARK: - 存储

final class MoyuStore {
    static let shared = MoyuStore()

    private(set) var books: [MoyuBook] = []
    private(set) var ideas: [MoyuIdea] = []
    private(set) var world: [MoyuWorldItem] = []
    private(set) var stats: [String: Int] = [:]
    var activeBookId: String?
    var activeChapterId: String?

    let fileURL: URL
    private var saveWork: DispatchWorkItem?

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = dir.appendingPathComponent("moyu-store.json")
        load()
    }

    // MARK: 读写

    private struct Snapshot: Codable {
        var version: Int
        var books: [MoyuBook]
        var ideas: [MoyuIdea]
        var world: [MoyuWorldItem]
        var stats: [String: Int]
        var activeBookId: String?
        var activeChapterId: String?
    }

    var hasData: Bool { FileManager.default.fileExists(atPath: fileURL.path) }

    func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        guard let s = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            NSLog("[Moyu] 数据文件解析失败，保留原文件")
            return
        }
        books = s.books
        ideas = s.ideas
        world = s.world
        stats = s.stats
        activeBookId = s.activeBookId
        activeChapterId = s.activeChapterId
    }

    func saveNow() {
        let s = Snapshot(version: 1, books: books, ideas: ideas, world: world,
                         stats: stats, activeBookId: activeBookId, activeChapterId: activeChapterId)
        let enc = JSONEncoder()
        guard let data = try? enc.encode(s) else { return }
        let tmp = fileURL.appendingPathExtension("tmp")
        do {
            try data.write(to: tmp, options: .atomic)
            _ = try? FileManager.default.replaceItemAt(fileURL, withItemAt: tmp)
        } catch {
            NSLog("[Moyu] 保存失败: %@", error.localizedDescription)
        }
    }

    /// 防抖保存：连续输入时只在停顿后落盘一次
    func save() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: w)
    }

    // MARK: 日期与统计

    static func dayKey(_ offset: Int = 0) -> String {
        let d = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    var todayWords: Int { stats[MoyuStore.dayKey()] ?? 0 }

    var streak: Int {
        var n = 0
        for i in 0..<400 {
            let k = MoyuStore.dayKey(-i)
            if (stats[k] ?? 0) > 0 { n += 1 }
            else if i == 0 { continue }
            else { break }
        }
        return n
    }

    var totalWords: Int { books.filter { !$0.guide }.reduce(0) { $0 + $1.words } }

    // MARK: 作品

    var activeBook: MoyuBook? {
        if let id = activeBookId, let b = books.first(where: { $0.id == id }) { return b }
        return books.first
    }

    func book(_ id: String) -> MoyuBook? { books.first(where: { $0.id == id }) }

    @discardableResult
    func addBook(title: String) -> MoyuBook {
        var b = MoyuBook(id: MoyuID.make(), title: title.isEmpty ? "未命名作品" : title,
                         cover: Int.random(in: 0..<6))
        b.chapters = [MoyuChapter(title: "第一章", content: "", updatedAt: Date().timeIntervalSince1970 * 1000)]
        books.insert(b, at: 0)
        activeBookId = b.id
        activeChapterId = b.chapters.first?.id
        save()
        return b
    }

    func deleteBook(_ id: String) {
        books.removeAll { $0.id == id }
        if activeBookId == id { activeBookId = books.first?.id }
        save()
    }

    func renameBook(_ id: String, to title: String) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        books[i].title = title
        books[i].updatedAt = Date().timeIntervalSince1970 * 1000
        save()
    }

    // MARK: 章节

    @discardableResult
    func addChapter(bookId: String) -> MoyuChapter? {
        guard let bi = books.firstIndex(where: { $0.id == bookId }) else { return nil }
        let c = MoyuChapter(title: "第\(books[bi].chapters.count + 1)章", content: "",
                            updatedAt: Date().timeIntervalSince1970 * 1000)
        books[bi].chapters.append(c)
        books[bi].updatedAt = Date().timeIntervalSince1970 * 1000
        activeChapterId = c.id
        save()
        return c
    }

    func deleteChapter(bookId: String, chapterId: String) {
        guard let bi = books.firstIndex(where: { $0.id == bookId }) else { return }
        books[bi].chapters.removeAll { $0.id == chapterId }
        save()
    }

    /// 写入正文，并按增量计入今日字数
    func updateContent(bookId: String, chapterId: String, text: String) {
        guard let bi = books.firstIndex(where: { $0.id == bookId }),
              let ci = books[bi].chapters.firstIndex(where: { $0.id == chapterId }) else { return }
        let before = books[bi].chapters[ci].words
        let after = text.moyuWordCount
        if after > before {
            let k = MoyuStore.dayKey()
            stats[k] = (stats[k] ?? 0) + (after - before)
        }
        books[bi].chapters[ci].content = text
        books[bi].chapters[ci].updatedAt = Date().timeIntervalSince1970 * 1000
        books[bi].updatedAt = Date().timeIntervalSince1970 * 1000
        save()
    }

    func updateChapterTitle(bookId: String, chapterId: String, title: String) {
        guard let bi = books.firstIndex(where: { $0.id == bookId }),
              let ci = books[bi].chapters.firstIndex(where: { $0.id == chapterId }) else { return }
        books[bi].chapters[ci].title = title
        books[bi].updatedAt = Date().timeIntervalSince1970 * 1000
        save()
    }

    func chapter(bookId: String, chapterId: String) -> MoyuChapter? {
        book(bookId)?.chapters.first { $0.id == chapterId }
    }

    // MARK: 灵感

    func addIdea(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        ideas.insert(MoyuIdea(text: text), at: 0)
        save()
    }

    func deleteIdea(_ id: String) {
        ideas.removeAll { $0.id == id }
        save()
    }

    /// 灵感直接变成一章
    @discardableResult
    func ideaToChapter(_ id: String, bookId: String) -> MoyuChapter? {
        guard let idea = ideas.first(where: { $0.id == id }) else { return nil }
        guard let bi = books.firstIndex(where: { $0.id == bookId }) else { return nil }
        let title = String(idea.text.prefix(14))
        let c = MoyuChapter(title: title.isEmpty ? "新章" : title, content: idea.text,
                            updatedAt: Date().timeIntervalSince1970 * 1000)
        books[bi].chapters.append(c)
        books[bi].updatedAt = Date().timeIntervalSince1970 * 1000
        save()
        return c
    }

    // MARK: 世界观

    func addWorld(kind: String, name: String, note: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        world.insert(MoyuWorldItem(kind: kind, name: name, note: note), at: 0)
        save()
    }

    func deleteWorld(_ id: String) {
        world.removeAll { $0.id == id }
        save()
    }

    func world(kind: String) -> [MoyuWorldItem] {
        world.filter { $0.kind == kind }
    }

    // MARK: 迁移（一次性从旧网页 localStorage 导入）

    func importLegacy(json: String) -> Bool {
        guard !json.isEmpty, let d = json.data(using: .utf8) else { return false }
        guard let root = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return false }
        guard let rawBooks = root["books"] as? [[String: Any]] else { return false }

        var imported: [MoyuBook] = []
        for rb in rawBooks {
            let id = rb["id"] as? String ?? MoyuID.make()
            let title = rb["title"] as? String ?? "未命名"
            var b = MoyuBook(id: id, title: title,
                             author: rb["author"] as? String ?? "",
                             desc: rb["desc"] as? String ?? "",
                             guide: rb["guide"] as? Bool ?? false,
                             cover: rb["cover"] as? Int ?? 0)
            let rawChapters = rb["chapters"] as? [[String: Any]] ?? []
            b.chapters = rawChapters.map { rc in
                MoyuChapter(id: rc["id"] as? String ?? MoyuID.make(),
                            title: rc["title"] as? String ?? "",
                            content: rc["content"] as? String ?? "",
                            updatedAt: rc["updatedAt"] as? Double ?? 0)
            }
            b.updatedAt = rb["updatedAt"] as? Double ?? 0
            imported.append(b)
        }
        books = imported

        if let rawStats = root["stats"] as? [String: Any] {
            var s: [String: Int] = [:]
            for (k, v) in rawStats {
                if let n = v as? Int { s[k] = n }
                else if let d = v as? Double { s[k] = Int(d) }
            }
            stats = s
        }

        if let rawIdeas = root["ideas"] as? [[String: Any]] {
            ideas = rawIdeas.map { ri in
                MoyuIdea(text: ri["text"] as? String ?? "", tag: ri["tag"] as? String ?? "")
            }
        }

        if let w = root["world"] as? [String: Any] {
            var items: [MoyuWorldItem] = []
            let kinds = ["chars": "chars", "places": "places", "factions": "factions",
                         "items": "items", "timeline": "timeline"]
            for (key, kind) in kinds {
                let arr = w[key] as? [[String: Any]] ?? []
                for r in arr {
                    let name = r["name"] as? String ?? r["title"] as? String ?? ""
                    let note = r["note"] as? String ?? r["desc"] as? String ?? ""
                    if !name.isEmpty { items.append(MoyuWorldItem(kind: kind, name: name, note: note)) }
                }
            }
            world = items
        }

        activeBookId = root["activeBookId"] as? String
        activeChapterId = root["activeChapterId"] as? String
        saveNow()
        return !books.isEmpty
    }

    // MARK: 备份导出

    func exportJSON() -> String {
        let s = Snapshot(version: 1, books: books, ideas: ideas, world: world,
                         stats: stats, activeBookId: activeBookId, activeChapterId: activeChapterId)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        guard let d = try? enc.encode(s), let str = String(data: d, encoding: .utf8) else { return "{}" }
        return str
    }
}
