#import <React/RCTBridgeModule.h>
#import <React/RCTConvert.h>
#import <React/RCTUtils.h>
#import <UIKit/UIKit.h>

// Observe external dismissal, including dismissal of an ancestor modal.
@interface PromptAlertController : UIAlertController
@property (nonatomic, copy) void (^onDisappear)(void);
@end

@implementation PromptAlertController
- (void)viewDidDisappear:(BOOL)animated
{
  [super viewDidDisappear:animated];
  // Action handlers run during dismissal; let them settle the callback first.
  if (self.onDisappear != nil) dispatch_async(dispatch_get_main_queue(), self.onDisappear);
}
@end

@interface PromptNative : NSObject <RCTBridgeModule>
@end

@implementation PromptNative
RCT_EXPORT_MODULE()

+ (BOOL)requiresMainQueueSetup { return NO; }

- (void)presentPrompt:(PromptAlertController *)alert
             retrying:(BOOL)retrying
           isFinished:(BOOL (^)(void))isFinished
                start:(BOOL (^)(void))start
                finish:(void (^)(NSString *, NSNumber *, NSString *))finish
{
  if (isFinished()) return;
  UIViewController *presenter = RCTKeyWindow().rootViewController;
  while (presenter != nil) {
    id<UIViewControllerTransitionCoordinator> coordinator = presenter.transitionCoordinator;
    if (coordinator != nil) {
      BOOL registered = [coordinator animateAlongsideTransition:nil completion:^(__unused id<UIViewControllerTransitionCoordinatorContext> context) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self presentPrompt:alert retrying:NO isFinished:isFinished start:start finish:finish]; });
      }];
      if (!registered) {
        if (retrying) {
          finish(@"PROMPT_PRESENTATION_FAILED", nil, nil);
        } else {
          dispatch_async(dispatch_get_main_queue(), ^{ [self presentPrompt:alert retrying:YES isFinished:isFinished start:start finish:finish]; });
        }
      }
      return;
    }
    if (presenter.isBeingDismissed || presenter.isBeingPresented) {
      finish(@"PROMPT_PRESENTATION_FAILED", nil, nil);
      return;
    }
    UIViewController *next = presenter.presentedViewController;
    if (next == nil && [presenter isKindOfClass:[UINavigationController class]]) {
      next = ((UINavigationController *)presenter).visibleViewController;
    } else if (next == nil && [presenter isKindOfClass:[UITabBarController class]]) {
      next = ((UITabBarController *)presenter).selectedViewController;
    }
    if (next == nil || next == presenter) break;
    presenter = next;
  }

  if (presenter == nil || presenter.viewIfLoaded.window == nil) {
    finish(@"PROMPT_PRESENTATION_FAILED", nil, nil);
    return;
  }
  if (!start()) return;
  [presenter presentViewController:alert animated:YES completion:^{
    if (alert.presentingViewController == nil || alert.viewIfLoaded.window == nil) {
      finish(@"PROMPT_PRESENTATION_FAILED", nil, nil);
    }
  }];
  if (alert.presentingViewController == nil) finish(@"PROMPT_PRESENTATION_FAILED", nil, nil);
}

RCT_EXPORT_METHOD(show:(NSString *)title
                  message:(NSString *)message
                  buttons:(NSArray<NSDictionary *> *)buttons
                  options:(NSDictionary *)options
                  callback:(RCTResponseSenderBlock)callback)
{
  dispatch_async(dispatch_get_main_queue(), ^{
    __block BOOL completed = NO;
    __block BOOL started = NO;
    BOOL (^start)(void) = ^BOOL {
      if (started || completed) return NO;
      started = YES;
      return YES;
    };
    BOOL (^isFinished)(void) = ^BOOL { return completed; };
    void (^finish)(NSString *, NSNumber *, NSString *) = ^(NSString *error, NSNumber *index, NSString *value) {
      if (completed) return;
      completed = YES;
      callback(@[error ?: (id)[NSNull null], index ?: (id)[NSNull null], value ?: (id)[NSNull null]]);
    };
    PromptAlertController *alert = [PromptAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    alert.onDisappear = ^{ finish(@"PROMPT_PRESENTATION_FAILED", nil, nil); };
    NSString *type = options[@"type"];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
      field.text = options[@"defaultValue"];
      field.secureTextEntry = [type isEqualToString:@"secure-text"];
      if (field.secureTextEntry) field.placeholder = RCTUIKitLocalizedString(@"Password");
      field.keyboardType = [RCTConvert UIKeyboardType:options[@"keyboardType"]];
    }];
    __weak UIAlertController *weakAlert = alert;
    [buttons enumerateObjectsUsingBlock:^(NSDictionary *button, NSUInteger index, BOOL *stop) {
      NSString *style = button[@"style"];
      UIAlertActionStyle actionStyle = [style isEqualToString:@"cancel"] ? UIAlertActionStyleCancel :
        ([style isEqualToString:@"destructive"] ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault);
      NSString *buttonTitle = button[@"text"] ?: RCTUIKitLocalizedString(actionStyle == UIAlertActionStyleCancel ? @"Cancel" : @"OK");
      [alert addAction:[UIAlertAction actionWithTitle:buttonTitle style:actionStyle handler:^(__unused UIAlertAction *action) {
        finish(nil, @(index), [weakAlert.textFields.firstObject.text copy] ?: @"");
      }]];
    }];
    [self presentPrompt:alert retrying:NO isFinished:isFinished start:start finish:finish];
  });
}
@end
