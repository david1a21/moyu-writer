// ===== moyu-native-chrome boot =====
// 用 ObjC constructor 做启动钩子：不依赖 Tauri 的 AppDelegate 结构，
// 链接进 App 后进程启动即执行，把安装工作丢回主线程。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>

__attribute__((constructor))
static void moyu_native_chrome_boot(void) {
    Class cls = NSClassFromString(@"MoyuNativeChrome");
    if (!cls) {
        NSLog(@"[MoyuChrome] class not found");
        return;
    }
    SEL sel = NSSelectorFromString(@"boot");
    if (![cls respondsToSelector:sel]) {
        NSLog(@"[MoyuChrome] boot not found");
        return;
    }
    if (@available(iOS 10.0, *)) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ((void (*)(id, SEL))objc_msgSend)((id)cls, sel);
        });
    }
}
// ===== moyu-native-chrome boot end =====
