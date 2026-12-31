//
//  MoyuNativeApp.swift
//  墨屿写作 · 第 2 代 · 完全原生 UIKit 界面
//  网页退居后台，只当数据引擎；前台每一屏都是原生控件
//

import UIKit
import WebKit

// MARK: - 主题

enum MoyuTheme {
    static var ink: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.075, green: 0.082, blue: 0.098, alpha: 1)
            : UIColor(red: 0.965, green: 0.957, blue: 0.941, alpha: 1)
    } }
    static var card: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.125, green: 0.137, blue: 0.157, alpha: 1)
            : UIColor.white
    } }
    static var text: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.909, green: 0.898, blue: 0.882, alpha: 1)
            : UIColor(red: 0.098, green: 0.098, blue: 0.110, alpha: 1)
    } }
    static var sub: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 0.55, alpha: 1) : UIColor(white: 0.42, alpha: 1)
    } }
    static var line: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.08) : UIColor(white: 0, alpha: 0.07)
    } }
    static let seal = UIColor(red: 0.706, green: 0.235, blue: 0.180, alpha: 1)

    private static func font(_ names: [String], _ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        for n in names { if let f = UIFont(name: n, size: size) { return f } }
        return UIFont.systemFont(ofSize: size, weight: weight)
    }

    static func serif(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        let bold = (weight == .bold || weight == .semibold || weight == .heavy || weight == .black)
        return font(bold ? ["STSongti-SC-Bold", "Songti SC Bold", "Songti SC"]
                         : ["STSongti-SC-Regular", "Songti SC"], size, weight)
    }

    static func round(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }
}

// MARK: - 模型

struct MoyuBook {
    var id = ""
    var title = ""
    var author = ""
    var guide = false
    var cover = 0
    var chapters = 0
    var words = 0

    init(_ d: [String: Any]) {
        id = d["id"] as? String ?? ""
        title = d["title"] as? String ?? ""
        author = d["author"] as? String ?? ""
        guide = d["guide"] as? Bool ?? false
        cover = d["cover"] as? Int ?? 0
        chapters = d["chapters"] as? Int ?? 0
        words = d["words"] as? Int ?? 0
    }
}

struct MoyuChapter {
    var id = ""
    var title = ""
    var words = 0

    init(_ d: [String: Any]) {
        id = d["id"] as? String ?? ""
        title = d["title"] as? String ?? ""
        words = d["words"] as? Int ?? 0
    }
}

// MARK: - 数据桥

final class MoyuBridge {
    static let shared = MoyuBridge()
    weak var web: WKWebView?

    /// 网页侧的 __moyuAPI 返回的已经是 JSON 字符串，这里不再做二次序列化
    private func evaluate(_ js: String, _ done: @escaping (Any?) -> Void) {
        guard let web = web else { done(nil); return }
        let wrapped = "(function(){try{return String((function(){return \(js)})())}catch(e){return ''}})()"
        web.evaluateJavaScript(wrapped) { r, _ in done(r) }
    }

    /// 取对象/数组
    func obj(_ js: String, _ done: @escaping (Any?) -> Void) {
        evaluate(js) { raw in
            guard let s = raw as? String, let d = s.data(using: .utf8), !s.isEmpty else { done(nil); return }
            done(try? JSONSerialization.jsonObject(with: d, options: [.fragmentsAllowed]))
        }
    }

    func dict(_ js: String, _ done: @escaping ([String: Any]) -> Void) {
        obj(js) { done(($0 as? [String: Any]) ?? [:]) }
    }

    func array(_ js: String, _ done: @escaping ([[String: Any]]) -> Void) {
        obj(js) { done(($0 as? [[String: Any]]) ?? []) }
    }

    /// 取字符串结果
    func str(_ js: String, _ done: ((String) -> Void)? = nil) {
        evaluate(js) { done?(($0 as? String) ?? "") }
    }

    /// 把任意 Swift 字符串安全地喂进 JS 表达式
    static func lit(_ v: String) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: [v], options: []),
              let a = String(data: d, encoding: .utf8) else { return "\"\"" }
        return String(a.dropFirst().dropLast())
    }

    func snapshot(_ done: @escaping ([String: Any]) -> Void) {
        dict("window.__moyuAPI.snapshot()", done)
    }
    func book(_ id: String, _ done: @escaping ([String: Any]) -> Void) {
        dict("window.__moyuAPI.book(\(MoyuBridge.lit(id)))", done)
    }
    func chapter(_ b: String, _ c: String, _ done: @escaping ([String: Any]) -> Void) {
        dict("window.__moyuAPI.chapter(\(MoyuBridge.lit(b)),\(MoyuBridge.lit(c)))", done)
    }
    func setContent(_ b: String, _ c: String, _ t: String) {
        str("window.__moyuAPI.setContent(\(MoyuBridge.lit(b)),\(MoyuBridge.lit(c)),\(MoyuBridge.lit(t)))")
    }
    func setTitle(_ b: String, _ c: String, _ t: String) {
        str("window.__moyuAPI.setTitle(\(MoyuBridge.lit(b)),\(MoyuBridge.lit(c)),\(MoyuBridge.lit(t)))")
    }
    func addBook(_ t: String, _ done: @escaping (String) -> Void) {
        str("window.__moyuAPI.addBook(\(MoyuBridge.lit(t)))") { done($0) }
    }
    func addChapter(_ b: String, _ done: @escaping (String) -> Void) {
        str("window.__moyuAPI.addChapter(\(MoyuBridge.lit(b)))") { done($0) }
    }
}

// MARK: - 通用

func moyuIcon(_ name: String, _ size: CGFloat = 17, _ weight: UIImage.SymbolWeight = .regular) -> UIImage? {
    UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight))
}

final class MoyuHairline: UIView {
    init() {
        super.init(frame: .zero)
        backgroundColor = MoyuTheme.line
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - 书架

final class ShelfCell: UICollectionViewCell {
    static let id = "ShelfCell"

    private let coverBox = UIView()
    private let grad = CAGradientLayer()
    private let coverTitle = UILabel()
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .clear

        coverBox.layer.cornerRadius = 12
        coverBox.layer.cornerCurve = .continuous
        coverBox.clipsToBounds = true
        coverBox.layer.borderWidth = 1
        coverBox.layer.borderColor = MoyuTheme.line.cgColor
        grad.startPoint = CGPoint(x: 0, y: 0)
        grad.endPoint = CGPoint(x: 1, y: 1)
        coverBox.layer.addSublayer(grad)
        contentView.addSubview(coverBox)

        coverTitle.font = MoyuTheme.serif(15, .semibold)
        coverTitle.textColor = UIColor(white: 1, alpha: 0.92)
        coverTitle.numberOfLines = 3
        coverBox.addSubview(coverTitle)

        nameLabel.font = MoyuTheme.round(14, .semibold)
        nameLabel.textColor = MoyuTheme.text
        nameLabel.numberOfLines = 1
        contentView.addSubview(nameLabel)

        metaLabel.font = MoyuTheme.round(11.5)
        metaLabel.textColor = MoyuTheme.sub
        contentView.addSubview(metaLabel)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = contentView.bounds.width
        let h = w * 1.34
        coverBox.frame = CGRect(x: 0, y: 0, width: w, height: h)
        grad.frame = CGRect(x: 0, y: 0, width: w, height: h)
        coverTitle.frame = CGRect(x: 12, y: h - 62, width: w - 24, height: 50)
        nameLabel.frame = CGRect(x: 2, y: h + 9, width: w - 4, height: 19)
        metaLabel.frame = CGRect(x: 2, y: h + 29, width: w - 4, height: 16)
    }

    private static let palettes: [(UIColor, UIColor)] = [
        (UIColor(red: 0.16, green: 0.24, blue: 0.32, alpha: 1), UIColor(red: 0.09, green: 0.13, blue: 0.19, alpha: 1)),
        (UIColor(red: 0.30, green: 0.18, blue: 0.16, alpha: 1), UIColor(red: 0.15, green: 0.09, blue: 0.09, alpha: 1)),
        (UIColor(red: 0.18, green: 0.28, blue: 0.24, alpha: 1), UIColor(red: 0.09, green: 0.15, blue: 0.13, alpha: 1)),
        (UIColor(red: 0.28, green: 0.24, blue: 0.34, alpha: 1), UIColor(red: 0.14, green: 0.12, blue: 0.18, alpha: 1)),
        (UIColor(red: 0.24, green: 0.26, blue: 0.30, alpha: 1), UIColor(red: 0.12, green: 0.13, blue: 0.15, alpha: 1)),
        (UIColor(red: 0.34, green: 0.28, blue: 0.18, alpha: 1), UIColor(red: 0.17, green: 0.14, blue: 0.09, alpha: 1))
    ]

    func bind(_ b: MoyuBook) {
        nameLabel.text = b.title
        metaLabel.text = b.guide ? "使用指南 · \(b.chapters) 章" : "\(b.chapters) 章 · \(b.words) 字"
        coverTitle.text = b.title
        let p = Self.palettes[max(0, min(5, b.cover))]
        grad.colors = [p.0.cgColor, p.1.cgColor]
        coverBox.layer.borderColor = MoyuTheme.line.cgColor
        setNeedsLayout()
    }
}

final class ShelfVC: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    var books: [MoyuBook] = []
    var onOpen: ((MoyuBook) -> Void)?
    private var cv: UICollectionView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        title = "墨屿写作"
        navigationController?.navigationBar.prefersLargeTitles = true

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: moyuIcon("plus", 17, .semibold), style: .plain, target: self, action: #selector(newBook))

        let layout = UICollectionViewFlowLayout()
        let w = (UIScreen.main.bounds.width - 32 - 14) / 2
        layout.itemSize = CGSize(width: floor(w), height: floor(w * 1.34) + 32)
        layout.minimumInteritemSpacing = 14
        layout.minimumLineSpacing = 26
        layout.sectionInset = UIEdgeInsets(top: 8, left: 16, bottom: 120, right: 16)

        cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.dataSource = self
        cv.delegate = self
        cv.alwaysBounceVertical = true
        cv.contentInsetAdjustmentBehavior = .automatic
        cv.register(ShelfCell.self, forCellWithReuseIdentifier: ShelfCell.id)
        cv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(cv)
        NSLayoutConstraint.activate([
            cv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            cv.topAnchor.constraint(equalTo: view.topAnchor),
            cv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    func reload() {
        MoyuBridge.shared.snapshot { [weak self] snap in
            guard let self = self else { return }
            let arr = (snap["books"] as? [[String: Any]]) ?? []
            self.books = arr.map { MoyuBook($0) }
            self.cv.reloadData()
        }
    }

    @objc func newBook() {
        let a = UIAlertController(title: "新建作品", message: "给这本书起个名字", preferredStyle: .alert)
        a.addTextField { $0.placeholder = "书名" }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "开始写", style: .default) { [weak self] _ in
            let raw = a.textFields?.first?.text ?? ""
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            MoyuBridge.shared.addBook(t.isEmpty ? "未命名作品" : t) { _ in self?.reload() }
        })
        present(a, animated: true)
    }

    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        books.count
    }

    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: ShelfCell.id, for: ip)
        if let s = c as? ShelfCell, ip.item < books.count { s.bind(books[ip.item]) }
        return c
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        cv.deselectItem(at: ip, animated: true)
        guard ip.item < books.count else { return }
        onOpen?(books[ip.item])
    }
}

// MARK: - 章节目录

final class ChapterCell: UITableViewCell {
    static let id = "ChapterCell"
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: .subtitle, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        textLabel?.font = MoyuTheme.serif(16.5, .semibold)
        textLabel?.textColor = MoyuTheme.text
        detailTextLabel?.font = MoyuTheme.round(11.5)
        detailTextLabel?.textColor = MoyuTheme.sub
        let bg = UIView()
        bg.backgroundColor = UIColor(white: 1, alpha: 0.05)
        selectedBackgroundView = bg
        accessoryType = .disclosureIndicator
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class BookVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let bookId: String
    private var chapters: [MoyuChapter] = []
    private var tv: UITableView!

    init(id: String, title: String) {
        bookId = id
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: moyuIcon("plus", 17, .semibold), style: .plain, target: self, action: #selector(addChapter))

        tv = UITableView(frame: .zero, style: .plain)
        tv.backgroundColor = .clear
        tv.separatorColor = MoyuTheme.line
        tv.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
        tv.dataSource = self
        tv.delegate = self
        tv.rowHeight = 62
        tv.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 60, right: 0)
        tv.register(ChapterCell.self, forCellReuseIdentifier: ChapterCell.id)
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tv.topAnchor.constraint(equalTo: view.topAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reload()
    }

    func reload() {
        MoyuBridge.shared.book(bookId) { [weak self] b in
            guard let self = self else { return }
            let arr = (b["chapters"] as? [[String: Any]]) ?? []
            self.chapters = arr.map { MoyuChapter($0) }
            self.tv.reloadData()
        }
    }

    @objc func addChapter() {
        MoyuBridge.shared.addChapter(bookId) { [weak self] cid in
            guard let self = self, !cid.isEmpty, !cid.hasPrefix("err") else { return }
            self.reload()
        }
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { chapters.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: ChapterCell.id, for: ip)
        guard ip.row < chapters.count else { return c }
        let ch = chapters[ip.row]
        c.textLabel?.text = ch.title
        c.detailTextLabel?.text = ch.words == 0 ? "还没开始" : "\(ch.words) 字"
        return c
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        guard ip.row < chapters.count else { return }
        let e = EditorVC()
        e.bookId = bookId
        e.chapterId = chapters[ip.row].id
        e.chapterTitle = chapters[ip.row].title
        e.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(e, animated: true)
    }
}

// MARK: - 写作

final class EditorVC: UIViewController, UITextViewDelegate, UITextFieldDelegate {
    var bookId = ""
    var chapterId = ""
    var chapterTitle = ""

    private var dirty = false
    private var saveTimer: Timer?

    private let titleField = UITextField()
    private let metaBar = UILabel()
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        navigationItem.largeTitleDisplayMode = .never

        titleField.text = chapterTitle
        titleField.font = MoyuTheme.serif(23, .bold)
        titleField.textColor = MoyuTheme.text
        titleField.attributedPlaceholder = NSAttributedString(
            string: "给这一章起个名字…",
            attributes: [.foregroundColor: MoyuTheme.sub, .font: MoyuTheme.serif(23, .bold)])
        titleField.delegate = self
        titleField.returnKeyType = .done
        titleField.addTarget(self, action: #selector(titleChanged), for: .editingChanged)

        metaBar.font = MoyuTheme.round(11.5)
        metaBar.textColor = MoyuTheme.sub

        textView.backgroundColor = .clear
        textView.delegate = self
        textView.keyboardDismissMode = .interactive
        textView.alwaysBounceVertical = true
        textView.textContainerInset = UIEdgeInsets(top: 14, left: 16, bottom: 48, right: 16)

        view.addSubview(titleField)
        view.addSubview(metaBar)
        view.addSubview(textView)
        [titleField, metaBar, textView].forEach { $0.translatesAutoresizingMaskIntoConstraints = false }

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            titleField.topAnchor.constraint(equalTo: g.topAnchor, constant: 10),
            titleField.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            titleField.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            titleField.heightAnchor.constraint(equalToConstant: 34),

            metaBar.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 2),
            metaBar.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            metaBar.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            metaBar.heightAnchor.constraint(equalToConstant: 16),

            textView.topAnchor.constraint(equalTo: metaBar.bottomAnchor, constant: 6),
            textView.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        buildAccessory()
        load()
    }

    private func buildAccessory() {
        let bar = UIView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 44))
        bar.backgroundColor = MoyuTheme.card
        bar.autoresizingMask = .flexibleWidth

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 5
        stack.alignment = .center
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -8),
            stack.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            stack.heightAnchor.constraint(equalToConstant: 32)
        ])

        for k in ["，", "。", "？", "！", "、", "…", "—", "「", "」"] {
            let b = UIButton(type: .system)
            b.setTitle(k, for: .normal)
            b.titleLabel?.font = MoyuTheme.serif(17)
            b.setTitleColor(MoyuTheme.text, for: .normal)
            b.backgroundColor = UIColor(white: 1, alpha: 0.06)
            b.layer.cornerRadius = 7
            b.layer.cornerCurve = .continuous
            b.addTarget(self, action: #selector(insertPunct(_:)), for: .touchUpInside)
            stack.addArrangedSubview(b)
        }

        let done = UIButton(type: .system)
        done.setImage(moyuIcon("keyboard.chevron.compact.down", 17), for: .normal)
        done.tintColor = MoyuTheme.sub
        done.addTarget(self, action: #selector(hideKeyboard), for: .touchUpInside)
        stack.addArrangedSubview(done)

        textView.inputAccessoryView = bar
    }

    @objc func insertPunct(_ sender: UIButton) {
        if let t = sender.title(for: .normal) { textView.insertText(t) }
    }

    @objc func hideKeyboard() { view.endEditing(true) }

    private func bodyAttributes() -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 9
        p.paragraphSpacing = 6
        return [
            .font: MoyuTheme.serif(17.5),
            .foregroundColor: MoyuTheme.text,
            .paragraphStyle: p
        ]
    }

    func load() {
        MoyuBridge.shared.chapter(bookId, chapterId) { [weak self] c in
            guard let self = self else { return }
            let content = c["content"] as? String ?? ""
            if let t = c["title"] as? String, !t.isEmpty {
                self.titleField.text = t
                self.chapterTitle = t
            }
            self.textView.attributedText = NSAttributedString(string: content, attributes: self.bodyAttributes())
            self.textView.typingAttributes = self.bodyAttributes()
            self.updateMeta(saved: true)
        }
    }

    private func updateMeta(saved: Bool) {
        metaBar.text = "\(textView.text.count) 字 · " + (saved ? "已保存" : "保存中…")
    }

    @objc func titleChanged() {
        chapterTitle = titleField.text ?? ""
        dirty = true
        scheduleSave()
    }

    func textFieldShouldReturn(_ tf: UITextField) -> Bool {
        tf.resignFirstResponder()
        return true
    }

    func textViewDidChange(_ tv: UITextView) {
        dirty = true
        updateMeta(saved: false)
        scheduleSave()
    }

    private func scheduleSave() {
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: false) { [weak self] _ in
            self?.flush()
        }
    }

    func flush() {
        guard dirty, !bookId.isEmpty, !chapterId.isEmpty else { return }
        dirty = false
        // WKWebView 只能在主线程调用
        let body = textView.text ?? ""
        let title = titleField.text ?? ""
        MoyuBridge.shared.setContent(bookId, chapterId, body)
        MoyuBridge.shared.setTitle(bookId, chapterId, title)
        updateMeta(saved: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveTimer?.invalidate()
        flush()
    }
}

// MARK: - 灵感

final class IdeasVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var items: [[String: Any]] = []
    private var tv: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        title = "灵感"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: moyuIcon("square.and.pencil", 17), style: .plain, target: self, action: #selector(add))

        tv = UITableView(frame: .zero, style: .plain)
        tv.backgroundColor = .clear
        tv.separatorColor = MoyuTheme.line
        tv.dataSource = self
        tv.delegate = self
        tv.rowHeight = UITableView.automaticDimension
        tv.estimatedRowHeight = 70
        tv.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 90, right: 0)
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tv.topAnchor.constraint(equalTo: view.topAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    func reload() {
        MoyuBridge.shared.array("window.__moyuAPI.ideas()") { [weak self] arr in
            self?.items = arr
            self?.tv.reloadData()
        }
    }

    @objc func add() {
        let a = UIAlertController(title: "记一句", message: nil, preferredStyle: .alert)
        a.addTextField { $0.placeholder = "想到什么就写什么…" }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "收下", style: .default) { [weak self] _ in
            let raw = a.textFields?.first?.text ?? ""
            let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            MoyuBridge.shared.str("window.__moyuAPI.addIdea(\(MoyuBridge.lit(t)))") { _ in self?.reload() }
        })
        present(a, animated: true)
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { items.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let id = "idea"
        let c = t.dequeueReusableCell(withIdentifier: id) ?? UITableViewCell(style: .subtitle, reuseIdentifier: id)
        c.backgroundColor = .clear
        c.textLabel?.numberOfLines = 0
        c.textLabel?.font = MoyuTheme.serif(16)
        c.textLabel?.textColor = MoyuTheme.text
        c.detailTextLabel?.font = MoyuTheme.round(11)
        c.detailTextLabel?.textColor = MoyuTheme.sub
        guard ip.row < items.count else { return c }
        let d = items[ip.row]
        c.textLabel?.text = d["text"] as? String ?? ""
        let at = d["at"] as? Double ?? 0
        if at > 0 {
            c.detailTextLabel?.text = Date(timeIntervalSince1970: at / 1000)
                .formatted(date: .abbreviated, time: .shortened)
        } else {
            c.detailTextLabel?.text = ""
        }
        return c
    }

    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let del = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            guard let self = self, ip.row < self.items.count else { done(false); return }
            let id = self.items[ip.row]["id"] as? String ?? ""
            MoyuBridge.shared.str("window.__moyuAPI.delIdea(\(MoyuBridge.lit(id)))") { _ in
                self.reload()
                done(true)
            }
        }
        return UISwipeActionsConfiguration(actions: [del])
    }
}

// MARK: - 数据

final class StatCard: UIView {
    let value = UILabel()
    private let cap = UILabel()

    init(title: String, accent: Bool = false) {
        super.init(frame: .zero)
        backgroundColor = MoyuTheme.card
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = MoyuTheme.line.cgColor

        value.font = MoyuTheme.round(27, .bold)
        value.textColor = accent ? MoyuTheme.seal : MoyuTheme.text
        value.text = "0"
        cap.font = MoyuTheme.round(11.5)
        cap.textColor = MoyuTheme.sub
        cap.text = title

        addSubview(value)
        addSubview(cap)
        value.translatesAutoresizingMaskIntoConstraints = false
        cap.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            value.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            value.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            cap.leadingAnchor.constraint(equalTo: value.leadingAnchor),
            cap.topAnchor.constraint(equalTo: value.bottomAnchor, constant: 1)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class StatsVC: UIViewController {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private var cards: [String: StatCard] = [:]
    private let bookList = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        title = "数据"

        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -110),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32)
        ])

        let row1 = UIStackView()
        row1.axis = .horizontal
        row1.spacing = 12
        row1.distribution = .fillEqually
        let c1 = StatCard(title: "今日字数", accent: true)
        let c2 = StatCard(title: "连续天数")
        [c1, c2].forEach { $0.heightAnchor.constraint(equalToConstant: 82).isActive = true }
        row1.addArrangedSubview(c1)
        row1.addArrangedSubview(c2)
        cards["today"] = c1
        cards["streak"] = c2

        let row2 = UIStackView()
        row2.axis = .horizontal
        row2.spacing = 12
        row2.distribution = .fillEqually
        let c3 = StatCard(title: "总字数")
        let c4 = StatCard(title: "作品数")
        [c3, c4].forEach { $0.heightAnchor.constraint(equalToConstant: 82).isActive = true }
        row2.addArrangedSubview(c3)
        row2.addArrangedSubview(c4)
        cards["total"] = c3
        cards["books"] = c4

        stack.addArrangedSubview(row1)
        stack.addArrangedSubview(row2)

        let head = UILabel()
        head.text = "全部作品"
        head.font = MoyuTheme.serif(15, .semibold)
        head.textColor = MoyuTheme.sub
        stack.addArrangedSubview(head)

        bookList.axis = .vertical
        bookList.spacing = 10
        stack.addArrangedSubview(bookList)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    func reload() {
        MoyuBridge.shared.snapshot { [weak self] snap in
            guard let self = self else { return }
            self.cards["today"]?.value.text = "\(snap["today"] as? Int ?? 0)"
            self.cards["streak"]?.value.text = "\(snap["streak"] as? Int ?? 0)"
            self.cards["total"]?.value.text = "\(snap["total"] as? Int ?? 0)"
            let books = (snap["books"] as? [[String: Any]]) ?? []
            self.cards["books"]?.value.text = "\(books.count)"

            self.bookList.arrangedSubviews.forEach {
                self.bookList.removeArrangedSubview($0)
                $0.removeFromSuperview()
            }
            let maxWords = max(1, books.map { $0["words"] as? Int ?? 0 }.max() ?? 1)

            for b in books {
                let row = UIView()
                row.backgroundColor = MoyuTheme.card
                row.layer.cornerRadius = 12
                row.layer.cornerCurve = .continuous
                row.translatesAutoresizingMaskIntoConstraints = false
                row.heightAnchor.constraint(equalToConstant: 62).isActive = true

                let title = b["title"] as? String ?? ""
                let w = b["words"] as? Int ?? 0

                let name = UILabel()
                name.text = title
                name.font = MoyuTheme.round(13.5, .medium)
                name.textColor = MoyuTheme.text
                name.translatesAutoresizingMaskIntoConstraints = false

                let num = UILabel()
                num.text = "\(w) 字"
                num.font = MoyuTheme.round(11.5)
                num.textColor = MoyuTheme.sub
                num.textAlignment = .right
                num.translatesAutoresizingMaskIntoConstraints = false

                let track = UIView()
                track.backgroundColor = MoyuTheme.line
                track.layer.cornerRadius = 2.5
                track.translatesAutoresizingMaskIntoConstraints = false

                let fill = UIView()
                fill.backgroundColor = MoyuTheme.seal
                fill.layer.cornerRadius = 2.5
                fill.translatesAutoresizingMaskIntoConstraints = false

                row.addSubview(name)
                row.addSubview(num)
                row.addSubview(track)
                track.addSubview(fill)

                NSLayoutConstraint.activate([
                    name.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                    name.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                    name.trailingAnchor.constraint(lessThanOrEqualTo: num.leadingAnchor, constant: -8),

                    num.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                    num.centerYAnchor.constraint(equalTo: name.centerYAnchor),
                    num.widthAnchor.constraint(equalToConstant: 70),

                    track.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                    track.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                    track.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 8),
                    track.heightAnchor.constraint(equalToConstant: 5),

                    fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                    fill.topAnchor.constraint(equalTo: track.topAnchor),
                    fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                    fill.widthAnchor.constraint(equalTo: track.widthAnchor,
                                                multiplier: max(0.015, CGFloat(w) / CGFloat(maxWords)))
                ])

                self.bookList.addArrangedSubview(row)
            }
        }
    }
}

// MARK: - 我的

final class MeVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var tv: UITableView!
    private let rows: [(String, String, String)] = [
        ("云同步", "坚果云 / 自定义端点", "arrow.triangle.2.circlepath"),
        ("导出与备份", "整库导出 .inkwell.json", "square.and.arrow.up"),
        ("外观", "跟随系统 / 纸色 / 深夜", "circle.lefthalf.filled"),
        ("关于墨屿", "第 2 代 · 原生界面", "info.circle")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink
        title = "我的"

        tv = UITableView(frame: .zero, style: .insetGrouped)
        tv.backgroundColor = .clear
        tv.dataSource = self
        tv.delegate = self
        tv.register(UITableViewCell.self, forCellReuseIdentifier: "me")
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)
        NSLayoutConstraint.activate([
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tv.topAnchor.constraint(equalTo: view.topAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    func numberOfSections(in t: UITableView) -> Int { 1 }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { rows.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: "me", for: ip)
        var cfg = UIListContentConfiguration.subtitleCell()
        cfg.text = rows[ip.row].0
        cfg.secondaryText = rows[ip.row].1
        cfg.textProperties.font = MoyuTheme.round(15.5, .medium)
        cfg.textProperties.color = MoyuTheme.text
        cfg.secondaryTextProperties.font = MoyuTheme.round(11.5)
        cfg.secondaryTextProperties.color = MoyuTheme.sub
        cfg.image = moyuIcon(rows[ip.row].2, 17)
        cfg.imageProperties.tintColor = MoyuTheme.seal
        c.contentConfiguration = cfg
        c.backgroundColor = MoyuTheme.card
        c.accessoryType = .disclosureIndicator
        return c
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        guard ip.row == 2 else { return }
        let a = UIAlertController(title: "外观", message: nil, preferredStyle: .actionSheet)
        let names = ["跟随系统", "纸质浅色", "深夜墨色"]
        let styles: [UIUserInterfaceStyle] = [.unspecified, .light, .dark]
        for i in 0..<names.count {
            a.addAction(UIAlertAction(title: names[i], style: .default) { [weak self] _ in
                self?.view.window?.overrideUserInterfaceStyle = styles[i]
            })
        }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = a.popoverPresentationController {
            pop.sourceView = t
            pop.sourceRect = t.cellForRow(at: ip)?.frame ?? .zero
        }
        present(a, animated: true)
    }
}

// MARK: - 根容器

final class MoyuRootVC: UITabBarController {
    let shelfNav = UINavigationController(rootViewController: ShelfVC())

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MoyuTheme.ink

        let shelf = shelfNav.viewControllers.first as! ShelfVC
        shelf.title = "墨屿写作"

        let ideas = IdeasVC()
        let stats = StatsVC()
        let me = MeVC()

        let n2 = UINavigationController(rootViewController: ideas)
        let n3 = UINavigationController(rootViewController: stats)
        let n4 = UINavigationController(rootViewController: me)

        [shelfNav, n2, n3, n4].forEach {
            $0.navigationBar.prefersLargeTitles = true
            $0.navigationBar.tintColor = MoyuTheme.seal
        }

        ideas.title = "灵感"
        stats.title = "数据"
        me.title = "我的"

        shelfNav.tabBarItem = UITabBarItem(title: "书架", image: moyuIcon("books.vertical", 19), tag: 0)
        n2.tabBarItem = UITabBarItem(title: "灵感", image: moyuIcon("lightbulb", 19), tag: 1)
        n3.tabBarItem = UITabBarItem(title: "数据", image: moyuIcon("chart.bar", 19), tag: 2)
        n4.tabBarItem = UITabBarItem(title: "我的", image: moyuIcon("person", 19), tag: 3)

        setViewControllers([shelfNav, n2, n3, n4], animated: false)
        tabBar.tintColor = MoyuTheme.seal

        shelf.onOpen = { [weak self] b in
            let vc = BookVC(id: b.id, title: b.title)
            self?.shelfNav.pushViewController(vc, animated: true)
        }
    }
}

// MARK: - 启动

@objc(MoyuNativeApp)
final class MoyuNativeApp: NSObject {

    private static var retainedWeb: WKWebView?

    @objc static func launch() {
        DispatchQueue.main.async {
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
                  let win = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else { return }
            guard let web = MoyuNativeApp.findWebView(in: win) else {
                NSLog("[MoyuNative] 没找到 WKWebView，保持网页界面")
                return
            }

            retainedWeb = web
            MoyuBridge.shared.web = web

            // 网页从可见界面摘掉，只当数据引擎；仍挂在视图树里保证 JS 持续运行
            web.removeFromSuperview()
            web.translatesAutoresizingMaskIntoConstraints = true
            web.alpha = 0.01
            web.isUserInteractionEnabled = false
            web.frame = CGRect(x: 0, y: 0, width: 1, height: 1)

            let host = UIViewController()
            host.view.backgroundColor = MoyuTheme.ink

            let root = MoyuRootVC()
            win.rootViewController = root

            root.addChild(host)
            host.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
            host.view.backgroundColor = .clear
            root.view.addSubview(host.view)
            host.didMove(toParent: root)
            host.view.addSubview(web)

            // 等数据桥就绪再让原生界面拿数据
            var tries = 0
            func waitReady() {
                web.evaluateJavaScript("(typeof window.__moyuAPI !== 'undefined')") { r, _ in
                    if (r as? Bool) == true {
                        DispatchQueue.main.async {
                            root.selectedIndex = 0
                            if let s = root.shelfNav.viewControllers.first as? ShelfVC { s.reload() }
                        }
                    } else if tries < 120 {
                        tries += 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { waitReady() }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { waitReady() }
        }
    }

    private static func findWebView(in win: UIWindow) -> WKWebView? {
        func scan(_ v: UIView) -> WKWebView? {
            if let w = v as? WKWebView { return w }
            for s in v.subviews {
                if let r = scan(s) { return r }
            }
            return nil
        }
        if let w = scan(win) { return w }
        if let root = win.rootViewController {
            func scanVC(_ vc: UIViewController) -> WKWebView? {
                if let w = scan(vc.view) { return w }
                for c in vc.children {
                    if let r = scanVC(c) { return r }
                }
                return nil
            }
            return scanVC(root)
        }
        return nil
    }
}
