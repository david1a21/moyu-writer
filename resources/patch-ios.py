#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
墨屿 iOS 原生栏注入器（幂等 · 不依赖具体模板结构）

思路：
  1. 把 MoyuNativeChrome.swift + moyu_boot.m 复制到 gen/apple/Sources/moyu/
  2. 用一个 ObjC constructor 做启动钩子，不需要改 AppDelegate
  3. 只在 XcodeGen 的 sources 是"逐文件列举"时才补 project.yml，
     目录级 sources 会自动包含新文件
"""
import pathlib
import re
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
GEN = ROOT / "src-tauri" / "gen" / "apple"
SRC_SWIFT = ROOT / "src-tauri" / "ios" / "MoyuNativeChrome.swift"
SRC_BOOT = ROOT / "src-tauri" / "ios" / "moyu_boot.m"


def dump(path, limit=40):
    try:
        txt = path.read_text(encoding="utf-8")
    except Exception as e:
        print("  [read fail] %s" % e)
        return
    for line in txt.splitlines()[:limit]:
        print("  | " + line)


def main():
    if not GEN.exists():
        print("[patch-ios] 没有 gen/apple，跳过")
        return 0

    print("[patch-ios] === 现有源码文件 ===")
    for p in sorted(GEN.rglob("*")):
        if p.suffix in (".swift", ".m", ".h") and p.is_file():
            print("  %s" % p.relative_to(GEN))

    out = GEN / "Sources" / "moyu"
    out.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SRC_SWIFT, out / "MoyuNativeChrome.swift")
    shutil.copyfile(SRC_BOOT, out / "moyu_boot.m")
    print("[patch-ios] 已写入 %s" % out.relative_to(GEN))

    # ---- project.yml ----
    yml = GEN / "project.yml"
    if not yml.exists():
        print("[patch-ios] 没有 project.yml（非 XcodeGen 工程），尝试追加到 AppDelegate")
        cand = [p for p in GEN.rglob("*.swift") if "moyu" not in str(p)
                and "UIApplicationDelegate" in p.read_text(encoding="utf-8", errors="ignore")]
        if cand:
            t = cand[0]
            txt = t.read_text(encoding="utf-8")
            if "moyu-native-chrome begin" not in txt:
                body = SRC_SWIFT.read_text(encoding="utf-8")
                txt = txt.rstrip() + "\n\n" + body + "\n"
                m = re.search(r"func\s+application\s*\(\s*_?\s*application:\s*UIApplication\s*,\s*didFinishLaunchingWithOptions", txt)
                if m:
                    tail = txt[m.end():]
                    r = re.search(r"\n(\s*)return\s+true", tail)
                    if r:
                        pos = m.end() + r.start()
                        txt = txt[:pos] + "\n" + r.group(1) + "  MoyuNativeChrome.boot()" + txt[pos:]
                        print("[patch-ios] 已追加并插入 boot() 到 %s" % t.name)
                t.write_text(txt, encoding="utf-8")
        return 0

    text = yml.read_text(encoding="utf-8")
    print("[patch-ios] === project.yml sources 段 ===")
    dump(yml, 60)

    if "Sources/moyu" in text:
        print("[patch-ios] project.yml 已引用 Sources/moyu，无需改动")
        return 0

    # 判断 sources 是不是目录级（列了目录而没列具体文件）
    dir_level = bool(re.search(r"-\s*path:\s*Sources\s*$", text, re.M)) and ".swift" not in text

    if dir_level:
        print("[patch-ios] sources 为目录级，新文件会被自动纳入编译")
        return 0

    # 逐文件列举：在 sources 列表末尾补一条目录
    m = re.search(r"^(\s*)sources:\s*$", text, re.M)
    if not m:
        print("[patch-ios] 警告：project.yml 里没找到 sources:，请人工检查")
        return 0
    indent = m.group(1)
    item_indent = indent + "  "
    insert_at = m.end()
    text = text[:insert_at] + "\n" + item_indent + "- path: Sources/moyu" + text[insert_at:]
    yml.write_text(text, encoding="utf-8")
    print("[patch-ios] 已在 project.yml 的 sources 中追加 Sources/moyu")
    return 0


if __name__ == "__main__":
    sys.exit(main())
