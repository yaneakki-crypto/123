#import "ATVWebViewBridge.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>

@interface ATVWebViewBridge ()
@property (nonatomic, strong) UIView *webView;
@end

@implementation ATVWebViewBridge

+ (void)loadWebKitFramework {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        const char *paths[] = {
            "/System/Library/Frameworks/WebKit.framework/WebKit",
            "/System/Library/PrivateFrameworks/WebKit.framework/WebKit"
        };
        for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); i++) {
            if (dlopen(paths[i], RTLD_NOW) != NULL) {
                break;
            }
        }
    });
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super init];
    if (self) {
        [[self class] loadWebKitFramework];

        Class wkConfigClass = NSClassFromString(@"WKWebViewConfiguration");
        Class wkWebViewClass = NSClassFromString(@"WKWebView");

        if (wkWebViewClass && wkConfigClass) {
            id config = [[wkConfigClass alloc] init];

            // Enable inline media playback if supported
            SEL allowsInlineSel = NSSelectorFromString(@"setAllowsInlineMediaPlayback:");
            if ([config respondsToSelector:allowsInlineSel]) {
                ((void (*)(id, SEL, BOOL))objc_msgSend)(config, allowsInlineSel, YES);
            }

            id allocated = [wkWebViewClass alloc];
            SEL initSel = NSSelectorFromString(@"initWithFrame:configuration:");
            id wv = ((id (*)(id, SEL, CGRect, id))objc_msgSend)(allocated, initSel, frame, config);
            _webView = wv;

            SEL setNavDelegateSel = NSSelectorFromString(@"setNavigationDelegate:");
            if ([_webView respondsToSelector:setNavDelegateSel]) {
                ((void (*)(id, SEL, id))objc_msgSend)(_webView, setNavDelegateSel, self);
            }

            // Desktop-friendly Safari user agent
            SEL setUASel = NSSelectorFromString(@"setCustomUserAgent:");
            if ([_webView respondsToSelector:setUASel]) {
                NSString *ua = @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15";
                ((void (*)(id, SEL, id))objc_msgSend)(_webView, setUASel, ua);
            }
        } else {
            // Fallback empty view if WebKit failed to load
            _webView = [[UIView alloc] initWithFrame:frame];
            _webView.backgroundColor = [UIColor blackColor];
        }
    }
    return self;
}

- (UIScrollView *)scrollView {
    SEL sel = NSSelectorFromString(@"scrollView");
    if ([self.webView respondsToSelector:sel]) {
        return ((UIScrollView * (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return nil;
}

- (NSURL *)currentURL {
    SEL sel = NSSelectorFromString(@"URL");
    if ([self.webView respondsToSelector:sel]) {
        return ((NSURL * (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return nil;
}

- (NSString *)currentTitle {
    SEL sel = NSSelectorFromString(@"title");
    if ([self.webView respondsToSelector:sel]) {
        return ((NSString * (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return nil;
}

- (BOOL)canGoBack {
    SEL sel = NSSelectorFromString(@"canGoBack");
    if ([self.webView respondsToSelector:sel]) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return NO;
}

- (BOOL)canGoForward {
    SEL sel = NSSelectorFromString(@"canGoForward");
    if ([self.webView respondsToSelector:sel]) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return NO;
}

- (BOOL)isLoading {
    SEL sel = NSSelectorFromString(@"isLoading");
    if ([self.webView respondsToSelector:sel]) {
        return ((BOOL (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
    return NO;
}

- (void)loadURL:(NSURL *)url {
    SEL sel = NSSelectorFromString(@"loadRequest:");
    if ([self.webView respondsToSelector:sel]) {
        NSURLRequest *request = [NSURLRequest requestWithURL:url];
        ((id (*)(id, SEL, id))objc_msgSend)(self.webView, sel, request);
    }
}

- (void)goBack {
    SEL sel = NSSelectorFromString(@"goBack");
    if ([self.webView respondsToSelector:sel]) {
        ((id (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
}

- (void)goForward {
    SEL sel = NSSelectorFromString(@"goForward");
    if ([self.webView respondsToSelector:sel]) {
        ((id (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
}

- (void)reload {
    SEL sel = NSSelectorFromString(@"reload");
    if ([self.webView respondsToSelector:sel]) {
        ((id (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
}

- (void)stopLoading {
    SEL sel = NSSelectorFromString(@"stopLoading");
    if ([self.webView respondsToSelector:sel]) {
        ((void (*)(id, SEL))objc_msgSend)(self.webView, sel);
    }
}

- (void)evaluateJavaScript:(NSString *)script completion:(void (^)(id _Nullable, NSError * _Nullable))completion {
    SEL sel = NSSelectorFromString(@"evaluateJavaScript:completionHandler:");
    if ([self.webView respondsToSelector:sel]) {
        ((void (*)(id, SEL, id, id))objc_msgSend)(self.webView, sel, script, completion);
    } else if (completion) {
        completion(nil, nil);
    }
}

#pragma mark - WKNavigationDelegate (dynamic selectors)

- (void)webView:(id)webView didStartProvisionalNavigation:(id)navigation {
    if ([self.delegate respondsToSelector:@selector(webViewDidStartLoading)]) {
        [self.delegate webViewDidStartLoading];
    }
}

- (void)webView:(id)webView didFinishNavigation:(id)navigation {
    if ([self.delegate respondsToSelector:@selector(webViewDidFinishLoadingWithTitle:url:)]) {
        [self.delegate webViewDidFinishLoadingWithTitle:self.currentTitle url:self.currentURL];
    }
}

- (void)webView:(id)webView didFailNavigation:(id)navigation withError:(NSError *)error {
    if ([self.delegate respondsToSelector:@selector(webViewDidFailWithError:)]) {
        [self.delegate webViewDidFailWithError:error];
    }
}

- (void)webView:(id)webView didFailProvisionalNavigation:(id)navigation withError:(NSError *)error {
    if ([self.delegate respondsToSelector:@selector(webViewDidFailWithError:)]) {
        [self.delegate webViewDidFailWithError:error];
    }
}

@end
