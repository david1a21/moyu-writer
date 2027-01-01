//
//  MoyuShelf.swift
//  书架 / 章节目录 / 写作
//

import UIKit

// MARK: - 主题（新软件统一视觉）

enum Ink {
    static var bg: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.067, green: 0.075, blue: 0.090, alpha: 1)
            : UIColor(red: 0.972, green: 0.965, blue: 0.953, alpha: 1)
    } }
    static var surface: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.110, green: 0.121, blue: 0.141, alpha: 1)
            : UIColor.white
    } }
    static var surface2: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.145, green: 0.157, blue: 0.180, alpha: 1)
            : UIColor(red: 0.949, green: 0.941, blue: 0.925, alpha: 1)
    } }
    static var text: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.925, green: 0.914, blue: 0.898, alpha: 1)
            : UIColor(red: 0.090, green: 0.090, blue: 0.102, alpha: 1)
    } }
    static var dim: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 0.52, alpha: 1) : UIColor(white: 0.44, alpha: 1)
    } }
    static var hair: UIColor { UIColor { t in
        t.userInterfaceStyle == .dark ? UIColor(white: 1, alpha: 0.075) : UIColor(white: 0, alpha: 0.065)
    } }
    static let seal = UIColor(red: 0.741, green: 0.271, blue: 0.208, alpha: 1)

    static func serif(_ size: CGFloat, bold: Bool = false) -> UIFont {
        let names = bold ? ["STSongti-SC-Bold", "Songti SC Bold", "Songti SC"]
                         : ["STSongti-SC-Regular", "Songti SC"]
        for n in names { if let f = UIFont(name: n, size: size) { return f } }
        return UIFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    }
    static func sans(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }
}

func icon(_ name: String, _ size: CGFloat = 17, _ weight: UIImage.SymbolWeight = .regular) -> UIImage? {
    UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight))
}

/// 卡片底板：圆角 + 细边
final class InkCard: UIView {
    init(radius: CGFloat = 18) {
        super.init(frame: .zero)
        backgroundColor = Ink.surface
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = Ink.hair.cgColor
    }
    required init?(coder: NSCoder) { fatalError() }
}

// MARK: - 封面

final class InkCover: UIView {
    private let grad = CAGradientLayer()
    private let titleLabel = UILabel()
    private let spine = UIView()
    private let rule = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = 10
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 1, alpha: 0.06).cgColor

        grad.startPoint = CGPoint(x: 0, y: 0)
        grad.endPoint = CGPoint(x: 0.85, y: 1)
        layer.addSublayer(grad)

        spine.backgroundColor = UIColor(white: 0, alpha: 0.28)
        addSubview(spine)

        rule.backgroundColor = UIColor(white: 1, alpha: 0.22)
        addSubview(rule)

        titleLabel.font = Ink.serif(14, bold: true)
        titleLabel.textColor = UIColor(white: 1, alpha: 0.94)
        titleLabel.numberOfLines = 3
        titleLabel.textAlignment = .left
        addSubview(titleLabel)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
        spine.frame = CGRect(x: 0, y: 0, width: 7, height: bounds.height)
        rule.frame = CGRect(x: 7, y: 26, width: bounds.width - 7, height: 1)
        let pad: CGFloat = 13
        titleLabel.frame = CGRect(x: 7 + pad, y: 38,
                                  width: bounds.width - 7 - pad * 2,
                                  height: max(20, bounds.height - 92))
    }

    private static let palette: [((CGFloat, CGFloat, CGFloat), (CGFloat, CGFloat, CGFloat))] = [
        ((0.19, 0.26, 0.35), (0.09, 0.13, 0.19)),
        ((0.36, 0.20, 0.18), (0.16, 0.10, 0.10)),
        ((0.16, 0.29, 0.25), (0.08, 0.15, 0.13)),
        ((0.29, 0.24, 0.36), (0.14, 0.12, 0.19)),
        ((0.24, 0.27, 0.31), (0.11, 0.13, 0.15)),
        ((0.38, 0.30, 0.18), (0.17, 0.14, 0.09))
    ]

    func bind(title: String, cover: Int) {
        titleLabel.text = title
        let p = Self.palette[max(0, min(5, cover))]
        grad.colors = [UIColor(red: p.0.0, green: p.0.1, blue: p.0.2, alpha: 1).cgColor,
                       UIColor(red: p.1.0, green: p.1.1, blue: p.1.2, alpha: 1).cgColor]
    }
}

// MARK: - 书架

final class BookCell: UICollectionViewCell {
    static let id = "BookCell"
    let cover = InkCover()
    let name = UILabel()
    let meta = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(cover)
        name.font = Ink.sans(14.5, .semibold)
        name.textColor = Ink.text
        name.numberOfLines = 1
        contentView.addSubview(name)
        meta.font = Ink.sans(11.5)
        meta.textColor = Ink.dim
        contentView.addSubview(meta)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = contentView.bounds.width
        let h = w * 1.36
        cover.frame = CGRect(x: 0, y: 0, width: w, height: h)
        name.frame = CGRect(x: 1, y: h + 10, width: w - 2, height: 19)
        meta.frame = CGRect(x: 1, y: h + 30, width: w - 2, height: 16)
    }

    func bind(_ b: MoyuBook) {
        cover.bind(title: b.title, cover: b.cover)
        name.text = b.title
        if b.guide { meta.text = "使用指南 · \(b.chapters.count) 章" }
        else { meta.text = "\(b.chapters.count) 章 · \(b.words) 字" }
    }
}

final class ShelfVC: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate {
    private var books: [MoyuBook] = []
    private var cv: UICollectionView!
    private var emptyHint: UIView?
    var onOpen: ((MoyuBook) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg
        title = "墨屿写作"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: icon("plus", 17, .semibold), style: .plain, target: self, action: #selector(newBook))

        let layout = UICollectionViewFlowLayout()
        let w = (UIScreen.main.bounds.width - 32 - 15) / 2
        layout.itemSize = CGSize(width: floor(w), height: floor(w * 1.36) + 36)
        layout.minimumInteritemSpacing = 15
        layout.minimumLineSpacing = 28
        layout.sectionInset = UIEdgeInsets(top: 6, left: 16, bottom: 120, right: 16)

        cv = UICollectionView(frame: .zero, collectionViewLayout: layout)
        cv.backgroundColor = .clear
        cv.dataSource = self
        cv.delegate = self
        cv.alwaysBounceVertical = true
        cv.register(BookCell.self, forCellWithReuseIdentifier: BookCell.id)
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
        books = MoyuStore.shared.books
        cv.reloadData()
        updateEmpty()
    }

    private func updateEmpty() {
        emptyHint?.removeFromSuperview()
        emptyHint = nil
        guard books.isEmpty else { return }

        let box = UIView()
        box.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(box)

        let t = UILabel()
        t.text = "书架还是空的"
        t.font = Ink.serif(19, bold: true)
        t.textColor = Ink.text
        t.textAlignment = .center

        let s = UILabel()
        s.text = "点右上角 ＋ 建一本书，只填一个书名就能开始。"
        s.font = Ink.sans(13)
        s.textColor = Ink.dim
        s.numberOfLines = 0
        s.textAlignment = .center

        let btn = UIButton(type: .system)
        btn.setTitle("新建第一本书", for: .normal)
        btn.titleLabel?.font = Ink.sans(14.5, .semibold)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = Ink.seal
        btn.layer.cornerRadius = 13
        btn.layer.cornerCurve = .continuous
        btn.contentEdgeInsets = UIEdgeInsets(top: 12, left: 22, bottom: 12, right: 22)
        btn.addTarget(self, action: #selector(newBook), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [t, s, btn])
        stack.axis = .vertical
        stack.spacing = 12
        stack.alignment = .center
        stack.setCustomSpacing(26, after: s)
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)

        NSLayoutConstraint.activate([
            box.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            box.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            box.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            box.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            stack.topAnchor.constraint(equalTo: box.topAnchor),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor)
        ])
        emptyHint = box
    }

    @objc func newBook() {
        let a = UIAlertController(title: "新建作品", message: "给这本书起个名字", preferredStyle: .alert)
        a.addTextField { tf in
            tf.placeholder = "书名"
            tf.autocapitalizationType = .none
        }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "开始写", style: .default) { [weak self] _ in
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let b = MoyuStore.shared.addBook(title: t)
            self?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self?.onOpen?(b) }
        })
        present(a, animated: true)
    }

    func collectionView(_ cv: UICollectionView, numberOfItemsInSection s: Int) -> Int { books.count }

    func collectionView(_ cv: UICollectionView, cellForItemAt ip: IndexPath) -> UICollectionViewCell {
        let c = cv.dequeueReusableCell(withReuseIdentifier: BookCell.id, for: ip)
        if let cell = c as? BookCell, ip.item < books.count { cell.bind(books[ip.item]) }
        return c
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt ip: IndexPath) {
        cv.deselectItem(at: ip, animated: true)
        guard ip.item < books.count else { return }
        onOpen?(books[ip.item])
    }

    func collectionView(_ cv: UICollectionView, contextMenuConfigurationForItemAt ip: IndexPath,
                        point: CGPoint) -> UIContextMenuConfiguration? {
        guard ip.item < books.count else { return nil }
        let b = books[ip.item]
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let rename = UIAction(title: "重命名", image: icon("pencil")) { _ in
                self?.rename(b)
            }
            let del = UIAction(title: "删除作品", image: icon("trash"), attributes: .destructive) { _ in
                self?.confirmDelete(b)
            }
            return UIMenu(title: b.title, children: [rename, del])
        }
    }

    private func rename(_ b: MoyuBook) {
        let a = UIAlertController(title: "重命名", message: nil, preferredStyle: .alert)
        a.addTextField { $0.text = b.title }
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty else { return }
            MoyuStore.shared.renameBook(b.id, to: t)
            self?.reload()
        })
        present(a, animated: true)
    }

    private func confirmDelete(_ b: MoyuBook) {
        let a = UIAlertController(title: "删除《\(b.title)》？",
                                  message: "这本书的所有章节都会被删除，无法恢复。",
                                  preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "取消", style: .cancel))
        a.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            MoyuStore.shared.deleteBook(b.id)
            self?.reload()
        })
        present(a, animated: true)
    }
}
