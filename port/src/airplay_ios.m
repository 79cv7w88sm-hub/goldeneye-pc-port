/*
 * iPhone / iPad: "Screen Mirroring". See airplay.h. Compiled only for iOS.
 */
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

#include "airplay.h"

static UIViewController *geTopController(void)
{
    UIWindow *key = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) {
            if (w.isKeyWindow) { key = w; break; }
            if (!key) key = w;
        }
    }
    UIViewController *vc = key.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

static void geShowAirPlayHelp(void)
{
    UIViewController *vc = geTopController();
    if (vc == nil || [vc isKindOfClass:[UIAlertController class]]) return;
    const BOOL pad = UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad;
    NSString *msg = [NSString stringWithFormat:
        @"iOS only lets you start this yourself:\n\n"
         "1. Swipe down from the top-right corner %@ to open Control Center.\n"
         "2. Tap Screen Mirroring.\n"
         "3. Choose your Apple TV or AirPlay TV.\n\n"
         "The game keeps running and shows on the TV. "
         "Stop mirroring the same way.",
        pad ? @"of the screen" : @"(by the battery)"];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Screen Mirroring"
                                                               message:msg
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}

void airplayOpen(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{ geShowAirPlayHelp(); });
}

/* --- iPad menu bar ------------------------------------------------------
 * SDL owns the app delegate (SDLUIKitDelegate), the last stop of the
 * responder chain, so add the menu-building and action methods to it. */
static void geBuildMenu(id self, SEL _cmd, id<UIMenuBuilder> builder)
{
    if (builder.system != UIMenuSystem.mainSystem) return;
    UICommand *airplay = [UICommand commandWithTitle:@"Screen Mirroring…"
                                               image:[UIImage systemImageNamed:@"rectangle.on.rectangle"]
                                              action:NSSelectorFromString(@"geAirPlay:")
                                        propertyList:nil];
    UIMenu *game = [UIMenu menuWithTitle:@"Game" image:nil identifier:@"local.goldeneye.game"
                                 options:0 children:@[airplay]];
    [builder insertSiblingMenu:game afterMenuForIdentifier:UIMenuView];
}

static void geAirPlayAction(id self, SEL _cmd, id sender)
{
    airplayOpen();
}

void airplayInstallMenu(void)
{
    Class delegate = NSClassFromString(@"SDLUIKitDelegate");
    if (delegate == Nil) return;
    class_addMethod(delegate, @selector(buildMenuWithBuilder:), (IMP)geBuildMenu, "v@:@");
    class_addMethod(delegate, NSSelectorFromString(@"geAirPlay:"), (IMP)geAirPlayAction, "v@:@");
    [UIMenuSystem.mainSystem setNeedsRebuild];
}
