#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
墨屿 iOS 原生栏注入器（幂等）

在 `npx tauri ios init` 生成 Xcode 工程之后、构建之前运行：
把 src-tauri/ios/MoyuNativeChrome.swift 追加进生成的 AppDelegate.swift，
并在 didFinishLaunching 里插入一行 install() 调用。

不改 project.pbxproj —— 直接把代码塞进已参与编译的文件，最不容易被
Tauri 模板变动搞坏。
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SWIFT_SRC = ROOT / "src-tauri" / "ios" / "MoyuNativeChrome.swift"
BEGIN = "// ===== moyu-native-chrome begin ====="
END = "// ===== moyu-native-chrome end ====="
CALL = "MoyuNativeChrome.install()"


def find_appdelegate():
    gen = ROOT / "src-tauri" / "gen" / "apple"
    if not gen.exists():
        return None
    hits = [p for p in gen.rglob("AppDelegate.swift")]
    if not hits:
        return None
    # 优先 Sources/ 下的那个
    hits.sort(key=lambda p: (0 if "Sources" in p.parts else 1, len(str(p))))
    return hits[0]


def main():
    ad = find_appdelegate()
    if ad is None:
        print("[patch-ios] 找不到 AppDelegate.swift，跳过（构建继续）")
        return 0

    src = SWIFT_SRC.read_text(encoding="utf-8")
    text = ad.read_text(encoding="utf-8")

    # 1) 追加原生栏实现（幂等：已有就整段替换）
    if BEGIN in text and END in text:
        text = re.sub(
            re.escape(BEGIN) + r".*?" + re.escape(END),
            src.strip(),
            text,
            flags=re.S,
        )
        print("[patch-ios] 已更新原生栏实现")
    else:
        text = text.rstrip() + "\n\n" + src.strip() + "\n"
        print("[patch-ios] 已追加原生栏实现")

    # 2) 插入启动调用
    if CALL not in text:
        inserted = False
        m = re.search(
            r"func\s+application\s*\(\s*_?\s*application:\s*UIApplication\s*,\s*didFinishLaunchingWithOptions",
            text,
        )
        if m:
            tail = text[m.end():]
            r = re.search(r"\n(\s*)return\s+true", tail)
            if r:
                pos = m.end() + r.start()
                indent = r.group(1)
                text = text[:pos] + "\n" + indent + "  " + CALL + text[pos:]
                inserted = True
                print("[patch-ios] 已在 didFinishLaunching 中插入 install()")
        if not inserted:
            for pat in [
                r"func\s+applicationDidBecomeActive\s*\([^)]*\)\s*\{",
                r"func\s+sceneDidBecomeActive\s*\([^)]*\)\s*\{",
            ]:
                mm = re.search(pat, text)
                if mm:
                    text = text[: mm.end()] + "\n    " + CALL + text[mm.end():]
                    inserted = True
                    print("[patch-ios] 已在 %s 中插入 install()" % pat[:36])
                    break
        if not inserted:
            print("[patch-ios] 警告：没找到插入点，原生栏不会生效")
    else:
        print("[patch-ios] install() 调用已存在")

    ad.write_text(text, encoding="utf-8")
    print("[patch-ios] 写入 %s" % ad)
    print("[patch-ios] 文件行数 %d" % len(text.splitlines()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
