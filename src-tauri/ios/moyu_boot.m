// ===== moyu native boot（第 2 代：全原生界面）=====
// 用 ObjC constructor 做启动钩子：不依赖 Tauri 的 AppDelegate 结构，
// 链接进 App 后进程启动即执行，把安装工作丢回主线程。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>

__attribute__((constructor))
static void moyu_native_boot(void) {
    if (@available(iOS 13.0, *)) {
        dispatch_async(dispatch_get_main_queue(), ^{
            // 第 3 代：独立原生软件。数据自己存（Documents/moyu-store.json），
            // 界面全部 UIKit 绘制，网页只在首次启动时被读一次旧数据，之后完全不用。
            BOOL useNativeRewrite = YES;
            if (useNativeRewrite) {
                Class app = NSClassFromString(@"MoyuNativeApp");
                SEL launch = NSSelectorFromString(@"launch");
                if (app && [app respondsToSelector:launch]) {
                    ((void (*)(id, SEL))objc_msgSend)((id)app, launch);
                    NSLog(@"[MoyuNative] 原生界面已接管");
                    return;
                }
            }
            Class chrome = NSClassFromString(@"MoyuNativeChrome");
            SEL boot = NSSelectorFromString(@"boot");
            if (chrome && [chrome respondsToSelector:boot]) {
                ((void (*)(id, SEL))objc_msgSend)((id)chrome, boot);
            }
        });
    }
}
// ===== moyu native boot end =====
