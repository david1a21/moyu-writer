//
//  MoyuRoot.swift
//  根容器 + 启动接管
//  启动时只做一件事：把旧网页里的数据搬进本地文件，之后彻底不依赖网页
//

import UIKit
import WebKit

final class MoyuRootVC: UITabBarController {

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ink.bg

        let shelf = ShelfVC()
        let world = WorldVC()
        let ideas = IdeasVC()
        let stats = StatsVC()
        let me = MeVC()

        let nShelf = UINavigationController(rootViewController: shelf)
        let nWorld = UINavigationController(rootViewController: world)
        let nIdeas = UINavigationController(rootViewController: ideas)
        let nStats = UINavigationController(rootViewController: stats)
        let nMe = UINavigationController(rootViewController: me)

        [nShelf, nWorld, nIdeas, nStats, nMe].forEach {
            $0.navigationBar.prefersLargeTitles = true
            $0.navigationBar.tintColor = Ink.seal
            $0.navigationBar.largeTitleTextAttributes = [.foregroundColor: Ink.text]
            $0.navigationBar.titleTextAttributes = [.foregroundColor: Ink.text]
        }

        nShelf.tabBarItem = UITabBarItem(title: "书籍", image: icon("books.vertical", 19), tag: 0)
        nWorld.tabBarItem = UITabBarItem(title: "设定", image: icon("person.2", 19), tag: 1)
        nIdeas.tabBarItem = UITabBarItem(title: "灵感", image: icon("lightbulb", 19), tag: 2)
        nStats.tabBarItem = UITabBarItem(title: "数据", image: icon("chart.bar", 19), tag: 3)
        nMe.tabBarItem = UITabBarItem(title: "我的", image: icon("person.crop.circle", 19), tag: 4)

        setViewControllers([nShelf, nWorld, nIdeas, nStats, nMe], animated: false)
        tabBar.tintColor = Ink.seal

        shelf.onOpen = { [weak self] b in
            let vc = BookVC(bookId: b.id, title: b.title)
            self?.popToShelfAndPush(vc)
        }
    }

    /// 从任何位置回到“书籍 → 某本书”
    private func popToShelfAndPush(_ vc: UIViewController) {
        guard let nav = viewControllers?.first as? UINavigationController else { return }
        selectedIndex = 0
        nav.popToRootViewController(animated: false)
        nav.pushViewController(vc, animated: true)
    }
}

// MARK: - 启动

@objc(MoyuNativeApp)
final class MoyuNativeApp: NSObject {

    private static var retainedWeb: WKWebView?
    private static var installed = false

    private static var bootTry = 0

    @objc static func launch() {
        DispatchQueue.main.async { start() }
    }

    private static func start() {
        bootTry += 1
        if bootTry > 12 { NSLog("[Moyu] 窗口迟迟未就绪，放弃接管"); return }
        guard !installed else { return }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let win = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
            // 窗口还没建好，稍后再试
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { start() }
            return
        }

        // 首次启动：把旧网页 localStorage 里的书搬到本地文件
        if !MoyuStore.shared.hasData, let web = findWebView(in: win) {
            retainedWeb = web
            harvestLegacy(web: web, attempt: 0) {
                install(win: win, web: web)
            }
        } else {
            install(win: win, web: findWebView(in: win))
        }
    }

    /// 只读一次旧数据。读不到就放弃，不阻塞用户。
    private static func harvestLegacy(web: WKWebView, attempt: Int, done: @escaping () -> Void) {
        if attempt > 40 { NSLog("[Moyu] 旧数据读取超时，直接进入原生"); done(); return }
        web.evaluateJavaScript("(function(){try{var v=localStorage.getItem('inkwell_studio_v1');return v?String(v):''}catch(e){return ''}})()") { r, _ in
            if let s = r as? String, !s.isEmpty {
                let ok = MoyuStore.shared.importLegacy(json: s)
                NSLog("[Moyu] 旧数据导入 %@", ok ? "成功" : "失败")
                done()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    harvestLegacy(web: web, attempt: attempt + 1, done: done)
                }
            }
        }
    }

    private static func install(win: UIWindow, web: WKWebView?) {
        guard !installed else { return }
        installed = true

        if let web = web {
            web.removeFromSuperview()
            web.isUserInteractionEnabled = false
            retainedWeb = web
        }

        let root = MoyuRootVC()
        let transition = CATransition()
        transition.duration = 0.28
        transition.type = .fade
        win.layer.add(transition, forKey: kCATransition)
        win.rootViewController = root
        win.makeKeyAndVisible()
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
