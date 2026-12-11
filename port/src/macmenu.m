/*
 * macOS menu bar. SDL builds the standard app menu (About, Hide, Quit ⌘Q,
 * which posts SDL_QUIT -> the game's normal quit path) and a Window menu.
 * This adds:
 *   App menu:  Settings… (⌘,)          -> F10 options overlay (SDL's own
 *                                         Preferences item, retargeted)
 *   Game menu: Take Screenshot (⇧⌘S)  -> PNG in ~/Pictures/GoldenEye
 *              Enter/Exit Full Screen (⌘F) -> the port's own fullscreen
 *                 request, so Video.Fullscreen stays in sync; with SDL's
 *                 default Spaces hint that is native macOS fullscreen.
 * Menu actions run on the main thread, which is the host thread these
 * functions expect.
 */
#import <Cocoa/Cocoa.h>

#include "macmenu.h"

extern void optionsOverlayToggle(void);      /* port/src/optionsoverlay.c */
extern void videoRequestScreenshot(void);    /* port/src/video.c */
extern void videoRequestFullscreen(int on);  /* port/src/video.c */

static BOOL geWindowIsFullscreen(void)
{
    NSWindow *w = [NSApp keyWindow] ?: [NSApp mainWindow];
    return w != nil && (w.styleMask & NSWindowStyleMaskFullScreen) != 0;
}

@interface GEMenuTarget : NSObject
@end

@implementation GEMenuTarget
- (void)showSettings:(id)sender
{
    optionsOverlayToggle();
}

- (void)takeScreenshot:(id)sender
{
    videoRequestScreenshot();
}

- (void)toggleGameFullScreen:(id)sender
{
    videoRequestFullscreen(geWindowIsFullscreen() ? 0 : 1);
}

- (BOOL)validateMenuItem:(NSMenuItem *)item
{
    if (item.action == @selector(toggleGameFullScreen:)) {
        item.title = geWindowIsFullscreen() ? @"Exit Full Screen" : @"Enter Full Screen";
    }
    return YES;
}
@end

static GEMenuTarget *s_menuTarget;

static NSMenuItem *geMenuItem(NSString *title, SEL action, NSString *key, NSEventModifierFlags mods)
{
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:key];
    item.keyEquivalentModifierMask = mods;
    item.target = s_menuTarget;
    return item;
}

void macMenuInstall(void)
{
    @autoreleasepool {
        NSMenu *mainMenu = [NSApp mainMenu];
        if (mainMenu == nil || mainMenu.numberOfItems == 0 || s_menuTarget != nil) {
            return;
        }
        s_menuTarget = [GEMenuTarget new];

        /* Settings… (⌘,): SDL's app menu already has a Preferences item that
         * macOS shows as "Settings…"; point it at the options overlay. Add
         * one after "About …" only if SDL ever stops providing it. */
        NSMenu *appMenu = [mainMenu itemAtIndex:0].submenu;
        if (appMenu != nil) {
            NSMenuItem *settings = nil;
            NSInteger aboutAt = -1;
            for (NSInteger i = 0; i < appMenu.numberOfItems; i++) {
                NSMenuItem *item = [appMenu itemAtIndex:i];
                if ([item.keyEquivalent isEqualToString:@","]) settings = item;
                if (aboutAt < 0 && [item.title hasPrefix:@"About"]) aboutAt = i;
            }
            if (settings != nil) {
                settings.title = @"Settings…";
                settings.action = @selector(showSettings:);
                settings.target = s_menuTarget;
            } else {
                NSInteger at = aboutAt + 1;
                [appMenu insertItem:[NSMenuItem separatorItem] atIndex:at];
                [appMenu insertItem:geMenuItem(@"Settings…", @selector(showSettings:), @",",
                                               NSEventModifierFlagCommand)
                            atIndex:at + 1];
            }
        }

        NSMenu *gameMenu = [[NSMenu alloc] initWithTitle:@"Game"];
        [gameMenu addItem:geMenuItem(@"Take Screenshot", @selector(takeScreenshot:), @"s",
                                     NSEventModifierFlagCommand | NSEventModifierFlagShift)];
        [gameMenu addItem:[NSMenuItem separatorItem]];
        [gameMenu addItem:geMenuItem(@"Enter Full Screen", @selector(toggleGameFullScreen:), @"f",
                                     NSEventModifierFlagCommand)];
        NSMenuItem *gameItem = [[NSMenuItem alloc] initWithTitle:@"Game" action:nil keyEquivalent:@""];
        gameItem.submenu = gameMenu;
        [mainMenu insertItem:gameItem atIndex:1];
    }
}
