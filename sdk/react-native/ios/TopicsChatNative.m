#import <React/RCTViewManager.h>

@interface RCT_EXTERN_MODULE(TopicsChatNativeManager, RCTViewManager)
RCT_EXPORT_VIEW_PROPERTY(baseURL, NSString)
RCT_EXPORT_VIEW_PROPERTY(publishableKey, NSString)
RCT_EXPORT_VIEW_PROPERTY(identityToken, NSString)
RCT_EXPORT_VIEW_PROPERTY(initialDestination, NSDictionary)
RCT_EXPORT_VIEW_PROPERTY(theme, NSString)
RCT_EXPORT_VIEW_PROPERTY(hiddenFeatures, NSArray)
RCT_EXPORT_VIEW_PROPERTY(onIdentityRequired, RCTDirectEventBlock)
RCT_EXPORT_VIEW_PROPERTY(onConversationOpened, RCTDirectEventBlock)
@end
