#import <UIKit/UIKit.h>
@import TopicsChat;

@interface IntegrationViewController : UIViewController
@end

@implementation IntegrationViewController {
    UITextField *_origin;
    UITextField *_key;
    UILabel *_hint;
    BOOL _started;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.view.backgroundColor = [UIColor colorWithRed:0.95 green:0.97 blue:0.94 alpha:1];
    UILabel *title = [UILabel new];
    title.text = @"AI Chat SDK for Objective-C";
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleLargeTitle];
    title.adjustsFontForContentSizeCategory = YES;
    title.numberOfLines = 0;
    title.accessibilityTraits |= UIAccessibilityTraitHeader;
    UILabel *description = [UILabel new];
    description.text = @"Copy the publishable key from Applications → Quickstart to open the SDK.";
    description.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    description.numberOfLines = 0;
    description.textColor = UIColor.secondaryLabelColor;
    NSDictionary *environment = NSProcessInfo.processInfo.environment;
    _origin = [UITextField new];
    _origin.text = environment[@"TOPICS_DEMO_ORIGIN"] ?: @"http://127.0.0.1:4370";
    _origin.placeholder = @"Service URL";
    _origin.accessibilityIdentifier = @"demo.url";
    _key = [UITextField new];
    _key.text = environment[@"TOPICS_DEMO_APP_KEY"];
    _key.placeholder = @"tp_pk_…";
    _key.accessibilityIdentifier = @"demo.key";
    for (UITextField *field in @[_origin, _key]) {
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.smartQuotesType = UITextSmartQuotesTypeNo;
        field.borderStyle = UITextBorderStyleRoundedRect;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
        [field.heightAnchor constraintGreaterThanOrEqualToConstant:46].active = YES;
    }
    UIButtonConfiguration *config = [UIButtonConfiguration filledButtonConfiguration];
    config.title = @"Open chat";
    config.buttonSize = UIButtonConfigurationSizeLarge;
    config.baseBackgroundColor = [UIColor colorWithRed:0.13 green:0.33 blue:0.23 alpha:1];
    UIButton *open = [UIButton buttonWithConfiguration:config primaryAction:nil];
    open.accessibilityIdentifier = @"demo.open";
    [open addTarget:self action:@selector(launch) forControlEvents:UIControlEventTouchUpInside];
    _hint = [UILabel new];
    _hint.textColor = UIColor.systemRedColor;
    _hint.numberOfLines = 0;
    UIStackView *box = [[UIStackView alloc] initWithArrangedSubviews:@[title, description, _origin, _key, open, _hint]];
    box.axis = UILayoutConstraintAxisVertical;
    box.spacing = 13;
    box.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:box];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [box.topAnchor constraintEqualToAnchor:safe.topAnchor constant:48],
        [box.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:22],
        [box.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-22],
    ]];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!_started && [NSProcessInfo.processInfo.environment[@"TOPICS_DEMO_AUTOSTART"] isEqualToString:@"1"]) {
        _started = YES;
        [self launch];
    }
}

- (void)launch {
    NSString *rawURL = [_origin.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSURL *url = [NSURL URLWithString:rawURL ?: @""];
    NSString *appKey = [_key.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (url == nil || ![appKey hasPrefix:@"tp_pk_"]) {
        _hint.text = @"Enter the service URL and a publishable app key.";
        return;
    }
    _hint.text = nil;
    [self.view endEditing:YES];
    ChatViewController *chat = [[ChatViewController alloc] initWithBaseURL:url publishableKey:appKey];
    chat.platform = @"objc";
    NSDictionary *environment = NSProcessInfo.processInfo.environment;
    NSString *identity = environment[@"TOPICS_DEMO_IDENTITY_TOKEN"];
    if (identity) [chat setIdentityToken:identity];
    NSString *chatId = environment[@"TOPICS_DEMO_CONVERSATION_ID"];
    if (chatId) [chat openConversationWithID:chatId];
    else [chat showConversations];
    NSString *hidden = environment[@"TOPICS_DEMO_HIDDEN_FEATURES"];
    if (hidden) chat.hiddenFeatures = [hidden componentsSeparatedByString:@","];
    [self presentViewController:chat animated:YES completion:nil];
}
@end

@interface DemoSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation DemoSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [IntegrationViewController new];
    [self.window makeKeyAndVisible];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application
    configurationForConnectingSceneSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *configuration = [[UISceneConfiguration alloc] initWithName:nil sessionRole:session.role];
    configuration.delegateClass = DemoSceneDelegate.class;
    return configuration;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
    }
}
