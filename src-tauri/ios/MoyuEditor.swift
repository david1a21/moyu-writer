//
//  MoyuEditor.swift
//  章节目录 + 写作台（原生 TextKit）
//

import UIKit

// MARK: - 章节列表

final class ChapterRow: UITableViewCell {
    static let id = "ChapterRow"
    private let num = UILabel()
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .default
        let sel = UIView()
        sel.backgroundColor = Ink.surface2
        selectedBackgroundView = sel

        num.font = Ink.sans(11, .semibold)
        num.textColor = Ink.dim
        num.textAlignment = .center
        num.layer.cornerRadius = 7
        num.layer.cornerCurve = .continuous
        num.backgroundColor = Ink.surface2
        num.clipsToBounds = true

        nameLabel.font = Ink.serif(16.5, bold: true)
        nameLabel.textColor = Ink.text

        metaLabel.font = Ink.sans(11.5)
        metaLabel.textColor = Ink.dim
        metaLabel.textAlignment = .right

        [num, nameLabel, metaLabel].forEach { contentView.addSubview($0); $0.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            num.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            num.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            num.widthAnchor.constraint(equalToConstant: 26),
            num.heightAnchor.constraint(equalToConstant: 26),

            nameLabel.leadingAnchor.constraint(equalTo: num.trailingAnchor, constant: 13),
            nameLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            nameLabel.trailingAnchor.constraint(lessThanOrEqualTo: metaLabel.leadingAnchor, constant: -10),

            metaLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            metaLabel.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            metaLabel.widthAnchor.constraint(equalToConstant: 74)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func bind(index: Int, chapter: MoyuChapter) {
        num.text = "\(index + 1)"
        nameLabel.text = chapter.title
        metaLabel.text = chapter.words == 0 ? "空" : "\(chapter.words) 字"
    }
}

final class BookVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let bookId: String
    private var chapters: [MoyuChapter] = []
    private var tv: UITableView!
    private let head = UILabel()

    init(bookId: String, title: String) {
        self.bookId = bookId
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: icon("plus", 17, .semibold), style: .plain, target: self, action: #selector(addChapter))

        head.font = Ink.sans(12)
        head.textColor = Ink.dim
        head.numberOfLines = 1

        tv = UITableView(frame: .zero, style: .plain)
        tv.backgroundColor = .clear
        tv.separatorColor = Ink.hair
        tv.separatorInset = UIEdgeInsets(top: 0, left: 57, bottom: 0, right: 20)
        tv.dataSource = self
        tv.delegate = self
        tv.rowHeight = 58
        tv.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 80, right: 0)
        tv.register(ChapterRow.self, forCellReuseIdentifier: ChapterRow.id)
        tv.tableHeaderView = makeHeader()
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

    private func makeHeader() -> UIView {
        let box = UIView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 44))
        head.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(head)
        NSLayoutConstraint.activate([
            head.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 20),
            head.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -20),
            head.topAnchor.constraint(equalTo: box.topAnchor, constant: 6)
        ])
        return box
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    func reload() {
        guard let b = MoyuStore.shared.book(bookId) else { return }
        chapters = b.chapters
        head.text = "\(b.chapters.count) 章 · 全书 \(b.words) 字"
        tv.reloadData()
    }

    @objc func addChapter() {
        guard let c = MoyuStore.shared.addChapter(bookId: bookId) else { return }
        reload()
        open(c)
    }

    private func open(_ c: MoyuChapter) {
        let e = EditorVC(bookId: bookId, chapter: c)
        e.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(e, animated: true)
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { chapters.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = t.dequeueReusableCell(withIdentifier: ChapterRow.id, for: ip)
        guard let row = cell as? ChapterRow else { return cell }
        if ip.row < chapters.count { row.bind(index: ip.row, chapter: chapters[ip.row]) }
        return row
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        guard ip.row < chapters.count else { return }
        open(chapters[ip.row])
    }

    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let del = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            guard let self = self, ip.row < self.chapters.count else { done(false); return }
            let c = self.chapters[ip.row]
            let a = UIAlertController(title: "删除「\(c.title)」？", message: "这一章的内容会一起删除。",
                                      preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in done(false) })
            a.addAction(UIAlertAction(title: "删除", style: .destructive) { _ in
                MoyuStore.shared.deleteChapter(bookId: self.bookId, chapterId: c.id)
                self.reload()
                done(true)
            })
            self.present(a, animated: true)
        }
        return UISwipeActionsConfiguration(actions: [del])
    }

    func tableView(_ t: UITableView, contextMenuConfigurationForRowAt ip: IndexPath,
                   point: CGPoint) -> UIContextMenuConfiguration? {
        guard ip.row < chapters.count else { return nil }
        let c = chapters[ip.row]
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let rename = UIAction(title: "重命名", image: icon("pencil")) { _ in self?.rename(c) }
            return UIMenu(title: "", children: [rename])
        }
    }

    private func rename(_ c: MoyuChapter) {
        let a = UIAlertController(title: "章节名", message: nil, preferredStyle: .alert)
        a.addTextField { $0.text = c.title }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            MoyuStore.shared.updateChapterTitle(bookId: self.bookId, chapterId: c.id, title: t)
            self.reload()
        })
        present(a, animated: true)
    }
}

// MARK: - 写作台

final class EditorVC: UIViewController, UITextViewDelegate, UITextFieldDelegate {
    private let bookId: String
    private var chapter: MoyuChapter
    private var chapterId: String { chapter.id }

    private let titleField = UITextField()
    private let countLabel = UILabel()
    private let rule = UIView()
    private let textView = UITextView()

    init(bookId: String, chapter: MoyuChapter) {
        self.bookId = bookId
        self.chapter = chapter
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.largeTitleDisplayMode = .never

        titleField.text = chapter.title
        titleField.font = Ink.serif(24, bold: true)
        titleField.textColor = Ink.text
        titleField.attributedPlaceholder = NSAttributedString(
            string: "给这一章起个名字…",
            attributes: [.foregroundColor: Ink.dim, .font: Ink.serif(24, bold: true)])
        titleField.delegate = self
        titleField.returnKeyType = .done
        titleField.addTarget(self, action: #selector(titleChanged), for: .editingChanged)

        countLabel.font = Ink.sans(11.5)
        countLabel.textColor = Ink.dim
        countLabel.textAlignment = .right

        rule.backgroundColor = Ink.hair

        textView.backgroundColor = .clear
        textView.delegate = self
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 20, bottom: 60, right: 20)
        textView.allowsEditingTextAttributes = false

        [titleField, countLabel, rule, textView].forEach {
            view.addSubview($0); $0.translatesAutoresizingMaskIntoConstraints = false
        }

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            titleField.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            titleField.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            titleField.trailingAnchor.constraint(equalTo: countLabel.leadingAnchor, constant: -10),
            titleField.heightAnchor.constraint(equalToConstant: 34),

            countLabel.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            countLabel.centerYAnchor.constraint(equalTo: titleField.centerYAnchor),
            countLabel.widthAnchor.constraint(equalToConstant: 66),

            rule.topAnchor.constraint(equalTo: titleField.bottomAnchor, constant: 8),
            rule.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 20),
            rule.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -20),
            rule.heightAnchor.constraint(equalToConstant: 1),

            textView.topAnchor.constraint(equalTo: rule.bottomAnchor, constant: 2),
            textView.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        buildAccessory()
        loadBody()
    }

    // MARK: 排版

    private func bodyAttributes() -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 9.5
        p.paragraphSpacing = 9
        p.lineBreakMode = .byWordWrapping
        return [.font: Ink.serif(18), .foregroundColor: Ink.text, .paragraphStyle: p]
    }

    private func loadBody() {
        let attrs = bodyAttributes()
        textView.attributedText = NSAttributedString(string: chapter.content, attributes: attrs)
        textView.typingAttributes = attrs
        if !chapter.content.isEmpty {
            textView.setContentOffset(.zero, animated: false)
        }
        updateCount()
    }

    private func updateCount() {
        let n = (textView.text ?? "").moyuWordCount
        countLabel.text = "\(n) 字"
    }

    // MARK: 底部工具条

    private func buildAccessory() {
        let bar = UIView(frame: CGRect(x: 0, y: 0, width: UIScreen.main.bounds.width, height: 46))
        bar.backgroundColor = Ink.surface
        bar.autoresizingMask = .flexibleWidth

        let top = UIView()
        top.backgroundColor = Ink.hair
        top.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(top)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 5
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(stack)

        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: bar.topAnchor),
            top.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            top.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            top.heightAnchor.constraint(equalToConstant: 1),
            stack.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -8),
            stack.bottomAnchor.constraint(equalTo: bar.bottomAnchor, constant: -7),
            stack.heightAnchor.constraint(equalToConstant: 34)
        ])

        func key(_ title: String, _ action: Selector) {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = Ink.serif(17)
            b.setTitleColor(Ink.text, for: .normal)
            b.backgroundColor = Ink.surface2
            b.layer.cornerRadius = 8
            b.layer.cornerCurve = .continuous
            b.addTarget(self, action: action, for: .touchUpInside)
            stack.addArrangedSubview(b)
        }

        key("，", #selector(p1)); key("。", #selector(p2))
        key("？", #selector(p3)); key("！", #selector(p4))
        key("、", #selector(p5)); key("…", #selector(p6))

        // 缩进 / 分隔 / 撤销
        let indent = UIButton(type: .system)
        indent.setImage(icon("text.append", 16), for: .normal)
        indent.tintColor = Ink.text
        indent.backgroundColor = Ink.surface2
        indent.layer.cornerRadius = 8
        indent.layer.cornerCurve = .continuous
        indent.addTarget(self, action: #selector(insertIndent), for: .touchUpInside)
        stack.addArrangedSubview(indent)

        let undo = UIButton(type: .system)
        undo.setImage(icon("arrow.uturn.backward", 15), for: .normal)
        undo.tintColor = Ink.text
        undo.backgroundColor = Ink.surface2
        undo.layer.cornerRadius = 8
        undo.layer.cornerCurve = .continuous
        undo.addTarget(self, action: #selector(doUndo), for: .touchUpInside)
        stack.addArrangedSubview(undo)

        let done = UIButton(type: .system)
        done.setImage(icon("keyboard.chevron.compact.down", 16), for: .normal)
        done.tintColor = Ink.seal
        done.backgroundColor = Ink.surface2
        done.layer.cornerRadius = 8
        done.layer.cornerCurve = .continuous
        done.addTarget(self, action: #selector(dismissKeyboard), for: .touchUpInside)
        stack.addArrangedSubview(done)

        textView.inputAccessoryView = bar
    }

    @objc func p1() { insert("，") }
    @objc func p2() { insert("。") }
    @objc func p3() { insert("？") }
    @objc func p4() { insert("！") }
    @objc func p5() { insert("、") }
    @objc func p6() { insert("…") }

    private func insert(_ s: String) {
        textView.insertText(s)
        commit()
    }

    /// 段首两个全角空格，中文排版常用
    @objc func insertIndent() {
        textView.insertText("\u{3000}\u{3000}")
        commit()
    }

    @objc func doUndo() {
        if textView.undoManager?.canUndo == true {
            textView.undoManager?.undo()
            commit()
        }
    }

    @objc func dismissKeyboard() { view.endEditing(true) }

    // MARK: 保存

    @objc func titleChanged() {
        chapter.title = titleField.text ?? ""
        MoyuStore.shared.updateChapterTitle(bookId: bookId, chapterId: chapterId, title: chapter.title)
    }

    func textFieldShouldReturn(_ tf: UITextField) -> Bool { tf.resignFirstResponder(); return true }

    func textViewDidChange(_ tv: UITextView) {
        commit()
    }

    private func commit() {
        chapter.content = textView.text ?? ""
        MoyuStore.shared.updateContent(bookId: bookId, chapterId: chapterId, text: chapter.content)
        updateCount()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        MoyuStore.shared.saveNow()
    }
}
