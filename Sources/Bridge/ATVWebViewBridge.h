#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@protocol ATVWebViewBridgeDelegate <NSObject>
@optional
- (void)webViewDidStartLoading;
- (void)webViewDidFinishLoadingWithTitle:(nullable NSString *)title url:(nullable NSURL *)url;
- (void)webViewDidFailWithError:(NSError *)error;
@end

/// Runtime bridge to WebKit's WKWebView on tvOS without linking WebKit at compile time.
@interface ATVWebViewBridge : NSObject

@property (nonatomic, weak, nullable) id<ATVWebViewBridgeDelegate> delegate;
@property (nonatomic, readonly) UIView *webView;
@property (nonatomic, readonly, nullable) UIScrollView *scrollView;
@property (nonatomic, readonly, nullable) NSURL *currentURL;
@property (nonatomic, readonly, nullable) NSString *currentTitle;
@property (nonatomic, readonly) BOOL canGoBack;
@property (nonatomic, readonly) BOOL canGoForward;
@property (nonatomic, readonly) BOOL isLoading;

- (instancetype)initWithFrame:(CGRect)frame;
- (void)loadURL:(NSURL *)url;
- (void)goBack;
- (void)goForward;
- (void)reload;
- (void)stopLoading;
- (void)evaluateJavaScript:(NSString *)script completion:(void (^ _Nullable)(id _Nullable result, NSError * _Nullable error))completion;

@end

NS_ASSUME_NONNULL_END
