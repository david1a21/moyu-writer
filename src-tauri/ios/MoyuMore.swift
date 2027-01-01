//
//  MoyuMore.swift
//  设定 / 灵感 / 数据 / 我的
//

import UIKit

// MARK: - 设定

final class WorldRow: UITableViewCell {
    static let id = "WorldRow"
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: .subtitle, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        textLabel?.font = Ink.serif(16, bold: true)
        textLabel?.textColor = Ink.text
        detailTextLabel?.font = Ink.sans(12)
        detailTextLabel?.textColor = Ink.dim
        detailTextLabel?.numberOfLines = 2
        let sel = UIView()
        sel.backgroundColor = Ink.surface2
        selectedBackgroundView = sel
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class WorldVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let kinds: [(String, String)] = [
        ("chars", "人物"), ("places", "地点"), ("factions", "势力"),
        ("items", "物件"), ("timeline", "时间线")
    ]
    private var current = 0
    private var items: [MoyuWorldItem] = []
    private var tv: UITableView!
    private let seg = UISegmentedControl(items: ["人物", "地点", "势力", "物件", "时间线"])

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
        title = "设定"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: icon("plus", 17, .semibold), style: .plain, target: self, action: #selector(add))

        seg.selectedSegmentIndex = 0
        seg.addTarget(self, action: #selector(switchKind), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false
        seg.selectedSegmentTintColor = Ink.surface
        view.addSubview(seg)

        tv = UITableView(frame: .zero, style: .plain)
        tv.backgroundColor = .clear
        tv.separatorColor = Ink.hair
        tv.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
        tv.dataSource = self
        tv.delegate = self
        tv.rowHeight = UITableView.automaticDimension
        tv.estimatedRowHeight = 58
        tv.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 90, right: 0)
        tv.register(WorldRow.self, forCellReuseIdentifier: WorldRow.id)
        tv.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tv)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
            seg.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            seg.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            seg.heightAnchor.constraint(equalToConstant: 34),

            tv.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 8),
            tv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tv.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tv.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reload()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    @objc func switchKind() {
        current = seg.selectedSegmentIndex
        reload()
    }

    func reload() {
        items = MoyuStore.shared.world(kind: kinds[current].0)
        tv.reloadData()
    }

    @objc func add() {
        let kindName = kinds[current].1
        let a = UIAlertController(title: "新增\(kindName)", message: nil, preferredStyle: .alert)
        a.addTextField { $0.placeholder = "名称" }
        a.addTextField { $0.placeholder = "备注（可不填）" }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let name = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let note = a.textFields?.last?.text ?? ""
            guard !name.isEmpty else { return }
            MoyuStore.shared.addWorld(kind: self.kinds[self.current].0, name: name, note: note)
            self.reload()
        })
        present(a, animated: true)
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { items.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: WorldRow.id, for: ip)
        guard ip.row < items.count else { return c }
        let w = items[ip.row]
        c.textLabel?.text = w.name
        c.detailTextLabel?.text = w.note
        return c
    }

    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let del = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            guard let self = self, ip.row < self.items.count else { done(false); return }
            MoyuStore.shared.deleteWorld(self.items[ip.row].id)
            self.reload()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [del])
    }
}

// MARK: - 灵感

final class IdeaRow: UITableViewCell {
    static let id = "IdeaRow"
    private let body = UILabel()
    private let time = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        let sel = UIView()
        sel.backgroundColor = Ink.surface2
        selectedBackgroundView = sel

        body.font = Ink.serif(15.5)
        body.textColor = Ink.text
        body.numberOfLines = 0

        time.font = Ink.sans(11)
        time.textColor = Ink.dim

        [body, time].forEach { contentView.addSubview($0); $0.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            body.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            body.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            body.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 14),

            time.leadingAnchor.constraint(equalTo: body.leadingAnchor),
            time.topAnchor.constraint(equalTo: body.bottomAnchor, constant: 6),
            time.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    func bind(_ i: MoyuIdea) {
        body.text = i.text
        if i.createdAt > 0 {
            let d = Date(timeIntervalSince1970: i.createdAt / 1000)
            time.text = d.formatted(date: .abbreviated, time: .shortened)
        } else {
            time.text = ""
        }
    }
}

final class IdeasVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var items: [MoyuIdea] = []
    private var tv: UITableView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
        title = "灵感"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: icon("square.and.pencil", 17), style: .plain, target: self, action: #selector(add))

        tv = UITableView(frame: .zero, style: .plain)
        tv.backgroundColor = .clear
        tv.separatorColor = Ink.hair
        tv.dataSource = self
        tv.delegate = self
        tv.rowHeight = UITableView.automaticDimension
        tv.estimatedRowHeight = 74
        tv.contentInset = UIEdgeInsets(top: 6, left: 0, bottom: 90, right: 0)
        tv.register(IdeaRow.self, forCellReuseIdentifier: IdeaRow.id)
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
        items = MoyuStore.shared.ideas
        tv.reloadData()
    }

    @objc func add() {
        let a = UIAlertController(title: "记一句", message: "想到什么就写什么，回头能直接变成一章。", preferredStyle: .alert)
        a.addTextField { $0.placeholder = "比如：雨夜，他在码头等一个不会来的人" }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "收下", style: .default) { [weak self] _ in
            guard let self = self else { return }
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            MoyuStore.shared.addIdea(t)
            self.items = MoyuStore.shared.ideas
            self.tv.reloadData()
        })
        present(a, animated: true)
    }

    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { items.count }

    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: IdeaRow.id, for: ip)
        if let r = c as? IdeaRow, ip.row < items.count { r.bind(items[ip.row]) }
        return c
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        guard ip.row < items.count else { return }
        let idea = items[ip.row]
        pickBook { [weak self] book in
            guard let self = self, let b = book else { return }
            if MoyuStore.shared.ideaToChapter(idea.id, bookId: b.id) != nil {
                self.items = MoyuStore.shared.ideas
                self.tv.reloadData()
                let a = UIAlertController(title: "已放进《\(b.title)》",
                                          message: "这一句已经变成新的一章。", preferredStyle: .alert)
                a.addAction(UIAlertAction(title: "好", style: .default))
                self.present(a, animated: true)
            }
        }
    }

    private func pickBook(_ done: @escaping (MoyuBook?) -> Void) {
        let books = MoyuStore.shared.books.filter { !$0.guide }
        if books.isEmpty {
            let a = UIAlertController(title: "还没有作品", message: "先去书架建一本书。", preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "好", style: .default) { _ in done(nil) })
            present(a, animated: true)
            return
        }
        let sheet = UIAlertController(title: "放进哪本书", message: nil, preferredStyle: .actionSheet)
        for b in books {
            sheet.addAction(UIAlertAction(title: b.title, style: .default) { _ in done(b) })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in done(nil) })
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    func tableView(_ t: UITableView, trailingSwipeActionsConfigurationForRowAt ip: IndexPath) -> UISwipeActionsConfiguration? {
        let del = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            guard let self = self, ip.row < self.items.count else { done(false); return }
            MoyuStore.shared.deleteIdea(self.items[ip.row].id)
            self.items = MoyuStore.shared.ideas
            self.tv.reloadData()
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [del])
    }
}

// MARK: - 数据

final class StatTile: UIView {
    let value = UILabel()
    private let cap = UILabel()

    init(title: String, accent: Bool = false) {
        super.init(frame: .zero)
        backgroundColor = Ink.surface
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = Ink.hair.cgColor

        value.font = Ink.sans(26, .bold)
        value.textColor = accent ? Ink.seal : Ink.text
        value.text = "0"
        cap.font = Ink.sans(11.5)
        cap.textColor = Ink.dim
        cap.text = title

        addSubview(value); addSubview(cap)
        value.translatesAutoresizingMaskIntoConstraints = false
        cap.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            value.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 15),
            value.topAnchor.constraint(equalTo: topAnchor, constant: 13),
            cap.leadingAnchor.constraint(equalTo: value.leadingAnchor),
            cap.topAnchor.constraint(equalTo: value.bottomAnchor, constant: 0)
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

final class StatsVC: UIViewController {
    private let scroll = UIScrollView()
    private let stack = UIStackView()
    private let bookList = UIStackView()
    private var tiles: [String: StatTile] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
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
        row1.axis = .horizontal; row1.spacing = 12; row1.distribution = .fillEqually
        let t1 = StatTile(title: "今日字数", accent: true)
        let t2 = StatTile(title: "连续天数")
        [t1, t2].forEach { $0.heightAnchor.constraint(equalToConstant: 80).isActive = true }
        row1.addArrangedSubview(t1); row1.addArrangedSubview(t2)
        tiles["today"] = t1; tiles["streak"] = t2

        let row2 = UIStackView()
        row2.axis = .horizontal; row2.spacing = 12; row2.distribution = .fillEqually
        let t3 = StatTile(title: "总字数")
        let t4 = StatTile(title: "作品")
        [t3, t4].forEach { $0.heightAnchor.constraint(equalToConstant: 80).isActive = true }
        row2.addArrangedSubview(t3); row2.addArrangedSubview(t4)
        tiles["total"] = t3; tiles["books"] = t4

        stack.addArrangedSubview(row1)
        stack.addArrangedSubview(row2)

        let head = UILabel()
        head.text = "各书进度"
        head.font = Ink.serif(15, bold: true)
        head.textColor = Ink.dim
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
        let s = MoyuStore.shared
        tiles["today"]?.value.text = "\(s.todayWords)"
        tiles["streak"]?.value.text = "\(s.streak)"
        tiles["total"]?.value.text = "\(s.totalWords)"
        tiles["books"]?.value.text = "\(s.books.filter { !$0.guide }.count)"

        bookList.arrangedSubviews.forEach {
            bookList.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let books = s.books.filter { !$0.guide }
        guard !books.isEmpty else {
            let hint = UILabel()
            hint.text = "还没有作品。写下第一句之后，这里才会开始有数字。"
            hint.font = Ink.sans(13)
            hint.textColor = Ink.dim
            hint.numberOfLines = 0
            bookList.addArrangedSubview(hint)
            return
        }

        let maxWords = max(1, books.map { $0.words }.max() ?? 1)
        for b in books {
            let row = InkCard(radius: 14)
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 64).isActive = true

            let name = UILabel()
            name.text = b.title
            name.font = Ink.sans(13.5, .medium)
            name.textColor = Ink.text
            name.translatesAutoresizingMaskIntoConstraints = false

            let num = UILabel()
            num.text = "\(b.words) 字"
            num.font = Ink.sans(11.5)
            num.textColor = Ink.dim
            num.textAlignment = .right
            num.translatesAutoresizingMaskIntoConstraints = false

            let track = UIView()
            track.backgroundColor = Ink.surface2
            track.layer.cornerRadius = 2.5
            track.translatesAutoresizingMaskIntoConstraints = false

            let fill = UIView()
            fill.backgroundColor = Ink.seal
            fill.layer.cornerRadius = 2.5
            fill.translatesAutoresizingMaskIntoConstraints = false

            row.addSubview(name); row.addSubview(num); row.addSubview(track); track.addSubview(fill)
            NSLayoutConstraint.activate([
                name.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                name.topAnchor.constraint(equalTo: row.topAnchor, constant: 13),
                name.trailingAnchor.constraint(lessThanOrEqualTo: num.leadingAnchor, constant: -8),

                num.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                num.centerYAnchor.constraint(equalTo: name.centerYAnchor),
                num.widthAnchor.constraint(equalToConstant: 72),

                track.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                track.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                track.topAnchor.constraint(equalTo: name.bottomAnchor, constant: 9),
                track.heightAnchor.constraint(equalToConstant: 5),

                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor,
                                            multiplier: max(0.02, CGFloat(b.words) / CGFloat(maxWords)))
            ])
            bookList.addArrangedSubview(row)
        }
    }
}

// MARK: - 我的

final class MeVC: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private var tv: UITableView!
    private let rows: [(String, String, String)] = [
        ("导出全部", "生成一份 .json 备份，可存到文件 App", "square.and.arrow.up"),
        ("外观", "跟随系统 / 浅色 / 深色", "circle.lefthalf.filled"),
        ("存储位置", "数据保存在本机，不经过任何服务器", "internaldrive"),
        ("关于墨屿", "原生版 · 独立数据层", "info.circle")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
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
        cfg.textProperties.font = Ink.sans(15.5, .medium)
        cfg.textProperties.color = Ink.text
        cfg.secondaryTextProperties.font = Ink.sans(11.5)
        cfg.secondaryTextProperties.color = Ink.dim
        cfg.image = icon(rows[ip.row].2, 16)
        cfg.imageProperties.tintColor = Ink.seal
        c.contentConfiguration = cfg
        c.backgroundColor = Ink.surface
        if ip.row == 0 || ip.row == 1 { c.accessoryType = .disclosureIndicator }
        else { c.accessoryType = .none }
        c.selectionStyle = .default
        return c
    }

    func tableView(_ t: UITableView, didSelectRowAt ip: IndexPath) {
        t.deselectRow(at: ip, animated: true)
        if ip.row == 0 { exportAll() }
        if ip.row == 1 { pickTheme(ip) }
    }

    private func exportAll() {
        let json = MoyuStore.shared.exportJSON()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("墨屿备份.json")
        do {
            try json.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            let a = UIAlertController(title: "导出失败", message: error.localizedDescription, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "好", style: .default))
            present(a, animated: true)
            return
        }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(sheet, animated: true)
    }

    private func pickTheme(_ ip: IndexPath) {
        let a = UIAlertController(title: "外观", message: nil, preferredStyle: .actionSheet)
        let names = ["跟随系统", "浅色", "深色"]
        let styles: [UIUserInterfaceStyle] = [.unspecified, .light, .dark]
        for i in 0..<names.count {
            a.addAction(UIAlertAction(title: names[i], style: .default) { [weak self] _ in
                self?.view.window?.overrideUserInterfaceStyle = styles[i]
            })
        }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = a.popoverPresentationController {
            pop.sourceView = tv
            pop.sourceRect = tv.cellForRow(at: ip)?.frame ?? .zero
        }
        present(a, animated: true)
    }
}
