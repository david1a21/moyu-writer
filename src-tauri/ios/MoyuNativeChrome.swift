// ===== moyu-native-chrome begin =====
// 墨屿 iOS 原生栏：顶栏 + 底栏全部由 UIKit 绘制，材质使用系统 UIGlassEffect（不可用时回退系统材质）。
// 本文件由 resources/patch-ios.py 在 CI 中追加进生成的 AppDelegate.swift，
// 不改 Xcode 工程文件，因此幂等、可重复执行。
import UIKit
import WebKit

// MARK: - 安全区探针：贴在根视图上，只用来跟踪刘海/底部横条变化
final class MoyuChromeProbe: UIView {
    var onInsets: ((UIEdgeInsets) -> Void)?

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        onInsets?(safeAreaInsets)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onInsets?(safeAreaInsets) }
    }
}

// MARK: - 底部导航项（UIControl，非网页绘制）
final class MoyuTabItem: UIControl {
    let key: String
    private let iconView = UIImageView()
    private let label = UILabel()

    init(key: String, title: String, symbol: String) {
        self.key = key
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        iconView.image = UIImage(systemName: symbol)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        label.text = title
        label.font = UIFont.systemFont(ofSize: 10.5, weight: .semibold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            iconView.widthAnchor.constraint(equalToConstant: 23),
            iconView.heightAnchor.constraint(equalToConstant: 23),
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 3)
        ])
        refresh()
    }

    required init?(coder: NSCoder) { return nil }

    override var isSelected: Bool {
        didSet { refresh() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.5 : 1.0 }
    }

    private func refresh() {
        let c = isSelected ? MoyuNativeChrome.brand : UIColor.secondaryLabel
        iconView.tintColor = c
        label.textColor = c
    }
}

// MARK: - 主体
@objc(MoyuNativeChrome)
final class MoyuNativeChrome: NSObject {
    static let shared = MoyuNativeChrome()
    static let brand = UIColor(red: 0.47, green: 0.40, blue: 0.95, alpha: 1.0)

    private weak var rootView: UIView?
    private weak var web: WKWebView?
    private var topBar: UIVisualEffectView?
    private var bottomBar: UIVisualEffectView?
    private var probe: MoyuChromeProbe?
    private var topHeight: NSLayoutConstraint?
    private var bottomHeight: NSLayoutConstraint?
    private var titleLabel: UILabel?
    private var backButton: UIButton?
    private var moreButton: UIButton?
    private var tabItems: [MoyuTabItem] = []
    private var timer: Timer?
    private var installed = false
    private var lastView = ""
    private var lastTheme = ""
    private var lastChapter = ""
    private var lastReport = ""

    @objc static func boot() {
        if true { return }  // 第 3 代改为独立原生软件，旧的玻璃栏外壳不再启用
        MoyuNativeChrome.shared.installIfNeeded()
    }

    private func installIfNeeded() {
        if installed { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            MoyuNativeChrome.shared.attach(retries: 14)
        }
    }

    @objc static func install() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            MoyuNativeChrome.shared.attach(retries: 10)
        }
    }

    // MARK: 挂载

    private func attach(retries: Int) {
        if installed { return }
        guard let win = MoyuNativeChrome.keyWindow(),
              let root = win.rootViewController?.view,
              let found = MoyuNativeChrome.findWeb(in: root) else {
            if retries > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
                    self?.attach(retries: retries - 1)
                }
            } else {
                NSLog("[MoyuChrome] webview not found, abort")
            }
            return
        }
        rootView = root
        web = found
        build()
        installed = true
        NSLog("[MoyuChrome] installed")
    }

    private static func keyWindow() -> UIWindow? {
        if #available(iOS 13.0, *) {
            for scene in UIApplication.shared.connectedScenes {
                if let ws = scene as? UIWindowScene {
                    for w in ws.windows where w.isKeyWindow { return w }
                }
            }
        }
        for w in UIApplication.shared.windows where w.isKeyWindow { return w }
        return UIApplication.shared.windows.first
    }

    private static func findWeb(in view: UIView) -> WKWebView? {
        if let w = view as? WKWebView { return w }
        for sub in view.subviews {
            if let w = findWeb(in: sub) { return w }
        }
        return nil
    }

    /// 优先用系统液态玻璃；SDK 里没有该符号时（旧 Xcode）靠反射拿不到就回退系统材质。
    private static func glass() -> UIVisualEffectView {
        if let cls = NSClassFromString("UIGlassEffect") as? NSObject.Type,
           let eff = cls.init() as? UIVisualEffect {
            NSLog("[MoyuChrome] material = UIGlassEffect")
            return UIVisualEffectView(effect: eff)
        }
        NSLog("[MoyuChrome] material = UIBlurEffect fallback")
        return UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    }

    // MARK: 构建

    private func build() {
        guard let root = rootView else { return }

        let p = MoyuChromeProbe(frame: .zero)
        p.backgroundColor = .clear
        p.isUserInteractionEnabled = false
        p.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(p)
        NSLayoutConstraint.activate([
            p.topAnchor.constraint(equalTo: root.topAnchor),
            p.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            p.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            p.trailingAnchor.constraint(equalTo: root.trailingAnchor)
        ])
        p.onInsets = { [weak self] ins in self?.applyInsets(ins) }
        probe = p

        // ---- 顶栏 ----
        let top = MoyuNativeChrome.glass()
        top.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(top)
        let th = top.heightAnchor.constraint(equalToConstant: 90)
        topHeight = th
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: root.topAnchor),
            top.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            top.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            th
        ])
        topBar = top

        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        top.contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: top.contentView.leadingAnchor, constant: 18),
            row.trailingAnchor.constraint(equalTo: top.contentView.trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: top.bottomAnchor),
            row.heightAnchor.constraint(equalToConstant: 46)
        ])

        let back = makeIconButton("chevron.left", action: #selector(onBack))
        back.isHidden = true
        backButton = back
        row.addArrangedSubview(back)

        let title = UILabel()
        title.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        title.text = "墨屿"
        title.lineBreakMode = .byTruncatingTail
        titleLabel = title
        row.addArrangedSubview(title)

        let spacer = UIView()
        spacer.setContentHuggingPriority(UILayoutPriority(1), for: .horizontal)
        row.addArrangedSubview(spacer)

        row.addArrangedSubview(makeIconButton("magnifyingglass", action: #selector(onSearch)))
        let more = makeIconButton("ellipsis", action: #selector(onNoop))
        more.showsMenuAsPrimaryAction = true
        more.menu = buildMenu(for: "shelf")
        moreButton = more
        row.addArrangedSubview(more)

        // ---- 底栏 ----
        let bottom = MoyuNativeChrome.glass()
        bottom.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(bottom)
        let bh = bottom.heightAnchor.constraint(equalToConstant: 83)
        bottomHeight = bh
        NSLayoutConstraint.activate([
            bottom.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            bottom.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            bottom.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            bh
        ])
        bottomBar = bottom
        // 底部导航交还网页：网页底栏有全部入口（写作/设定/灵感/数据…），
        // 原生底栏只有 5 项，会吃掉功能入口，所以这里保持隐藏。
        bottom.isHidden = true

        let bar = UIStackView()
        bar.axis = .horizontal
        bar.distribution = .fillEqually
        bar.alignment = .fill
        bar.translatesAutoresizingMaskIntoConstraints = false
        bottom.contentView.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: bottom.contentView.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: bottom.contentView.trailingAnchor),
            bar.topAnchor.constraint(equalTo: bottom.topAnchor),
            bar.heightAnchor.constraint(equalToConstant: 49)
        ])

        let defs: [(String, String, String)] = [
            ("shelf", "书架", "books.vertical.fill"),
            ("write", "写作", "square.and.pencil"),
            ("ideas", "灵感", "lightbulb.fill"),
            ("stats", "数据", "chart.bar.fill"),
            ("mine", "我的", "person.fill")
        ]
        for d in defs {
            let item = MoyuTabItem(key: d.0, title: d.1, symbol: d.2)
            item.addTarget(self, action: #selector(onTab(_:)), for: .touchUpInside)
            bar.addArrangedSubview(item)
            tabItems.append(item)
        }

        startPolling()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self = self, let r = self.rootView else { return }
            self.applyInsets(r.safeAreaInsets)
        }
    }

    private func makeIconButton(_ symbol: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        b.setImage(UIImage(systemName: symbol, withConfiguration: cfg), for: .normal)
        b.tintColor = .label
        b.translatesAutoresizingMaskIntoConstraints = false
        b.widthAnchor.constraint(equalToConstant: 36).isActive = true
        b.heightAnchor.constraint(equalToConstant: 36).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    private func buildMenu(for view: String) -> UIMenu {
        if view == "write" {
            let back = UIAction(title: "返回目录", image: UIImage(systemName: "chevron.left")) { [weak self] _ in
                self?.go("book")
            }
            let side = UIAction(title: "章节目录", image: UIImage(systemName: "list.bullet")) { [weak self] _ in
                self?.clickAct("toggle-side")
            }
            let ink = UIAction(title: "调墨盘", image: UIImage(systemName: "paintpalette")) { [weak self] _ in
                self?.clickAct("ink-dock")
            }
            let target = UIAction(title: "本章目标", image: UIImage(systemName: "scope")) { [weak self] _ in
                self?.clickAct("ch-target")
            }
            let find = UIAction(title: "查找替换", image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
                self?.clickSel("[data-act='tool'][data-t='find']")
            }
            let preview = UIAction(title: "预览", image: UIImage(systemName: "eye")) { [weak self] _ in
                self?.clickSel("[data-act='tool'][data-t='preview']")
            }
            let mo = UIAction(title: "墨令", image: UIImage(systemName: "sparkles")) { [weak self] _ in
                self?.clickAct("mo-trigger")
            }
            let cmd = UIAction(title: "全部功能", image: UIImage(systemName: "square.grid.2x2")) { [weak self] _ in
                self?.clickAct("command")
            }
            return UIMenu(title: "", children: [back, side, ink, target, find, preview, mo, cmd])
        }

        let search = UIAction(title: "搜索", image: UIImage(systemName: "magnifyingglass")) { [weak self] _ in
            self?.eval("window.__moyuSearch && window.__moyuSearch()")
        }
        let pomo = UIAction(title: "专注计时", image: UIImage(systemName: "timer")) { [weak self] _ in
            self?.clickAct("pomo")
        }
        let theme = UIAction(title: "切换主题", image: UIImage(systemName: "circle.lefthalf.filled")) { [weak self] _ in
            self?.clickAct("theme")
        }
        let sync = UIAction(title: "同步", image: UIImage(systemName: "arrow.triangle.2.circlepath")) { [weak self] _ in
            self?.go("sync")
        }
        let settings = UIAction(title: "设置", image: UIImage(systemName: "gearshape")) { [weak self] _ in
            self?.go("world")
        }
        return UIMenu(title: "", children: [search, pomo, theme, sync, settings])
    }

    // MARK: 安全区与尺寸

    private func applyInsets(_ ins: UIEdgeInsets) {
        let t = max(ins.top, 20) + 46
        let b = 49 + max(ins.bottom, 0)
        if let th = topHeight, abs(th.constant - t) > 0.5 { th.constant = t }
        if let bh = bottomHeight, abs(bh.constant - b) > 0.5 { bh.constant = b }
        rootView?.layoutIfNeeded()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.report(force: false)
        }
    }

    private func report(force: Bool) {
        guard let w = web else { return }
        let t = Int((topBar?.bounds.height ?? 0).rounded())
        let b = (bottomBar?.isHidden ?? false) ? 0 : Int((bottomBar?.bounds.height ?? 0).rounded())
        let key = "\(t)x\(b)"
        if !force && key == lastReport { return }
        lastReport = key
        let js = "window.__MOYU_NATIVE_CHROME=true;window.__MOYU_NATIVE_TOP=\(t);window.__MOYU_NATIVE_BOT=\(b);if(window.__moyuApplyNative){window.__moyuApplyNative()}"
        w.evaluateJavaScript(js, completionHandler: nil)
    }

    // MARK: 视图同步

    private func startPolling() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.poll()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func poll() {
        guard let w = web else { return }
        let js = "(window.__moyuView||'')+'|'+(document.documentElement.getAttribute('data-theme')||'night')+'|'+(window.__moyuTitle||'')"
        w.evaluateJavaScript(js) { [weak self] res, _ in
            guard let self = self, let raw = res as? String else { return }
            let parts = raw.components(separatedBy: "|")
            let v = parts.count > 0 ? parts[0] : ""
            let theme = parts.count > 1 ? parts[1] : ""
            let chapTitle = parts.count > 2 ? parts[2] : ""
            if !theme.isEmpty && theme != self.lastTheme {
                self.lastTheme = theme
                self.applyTheme(theme)
            }
            if !v.isEmpty && v != self.lastView {
                self.lastView = v
                self.applyView(v, chapter: chapTitle)
            } else if v == "write" && !chapTitle.isEmpty && chapTitle != self.lastChapter {
                self.lastChapter = chapTitle
                if let t = self.titleLabel, t.text != chapTitle { t.text = chapTitle }
            }
        }
    }

    /// 原生栏与状态栏跟随网页主题，避免浅色主题下状态栏文字糊在深色玻璃上
    private func applyTheme(_ theme: String) {
        let dark = (theme == "night")
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        topBar?.overrideUserInterfaceStyle = style
        bottomBar?.overrideUserInterfaceStyle = style
        if let win = MoyuNativeChrome.keyWindow() {
            win.overrideUserInterfaceStyle = style
        }
        titleLabel?.textColor = dark ? UIColor.white : UIColor(white: 0.08, alpha: 1)
        NSLog("[MoyuChrome] theme = %@", theme)
    }

    private func applyView(_ v: String, chapter: String = "") {
        let titles: [String: String] = [
            "shelf": "墨屿 · 书架",
            "write": "写作",
            "ideas": "灵感",
            "stats": "数据",
            "mine": "我的",
            "world": "设定",
            "sync": "同步",
            "book": "作品"
        ]
        let isWrite = (v == "write")
        if isWrite && !chapter.isEmpty {
            titleLabel?.text = chapter
            lastChapter = chapter
        } else {
            titleLabel?.text = titles[v] ?? "墨屿"
        }
        // 写作页：返回按钮出现，顶栏收成一条；底栏让给网页标点栏
        backButton?.isHidden = !isWrite
        moreButton?.menu = buildMenu(for: v)
        bottomBar?.isHidden = true
        let mapped: String
        if v == "book" { mapped = "shelf" }
        else if v == "world" || v == "sync" { mapped = "" }
        else { mapped = v }
        for item in tabItems { item.isSelected = (item.key == mapped) }
        rootView?.layoutIfNeeded()
        report(force: true)
    }

    // MARK: 与网页通信

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.web?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func go(_ v: String) {
        eval("window.__moyuSetView && window.__moyuSetView('" + v + "')")
    }

    private func clickAct(_ act: String) {
        clickSel("[data-act='" + act + "']")
    }

    private func clickSel(_ selector: String) {
        eval("var e=document.querySelector('" + selector + "'); if(e){e.click();}")
    }

    // MARK: 事件

    @objc private func onTab(_ sender: UIControl) {
        guard let item = sender as? MoyuTabItem else { return }
        go(item.key)
    }

    @objc private func onBack() {
        go("book")
    }

    @objc private func onSearch() {
        eval("window.__moyuSearch && window.__moyuSearch()")
    }

    @objc private func onNoop() {}
}
// ===== moyu-native-chrome end =====
