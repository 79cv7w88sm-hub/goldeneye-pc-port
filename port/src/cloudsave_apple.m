/*
 * iCloud Drive sync of the cartridge save. See cloudsave.h.
 * Compiled by Apple clang with ARC for the Mac and iOS builds.
 */
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#if TARGET_OS_IPHONE
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#endif

#include "cloudsave.h"

extern void sysLogPrintf(int level, const char *fmt, ...);
#define CS_LOG(...) sysLogPrintf(2, __VA_ARGS__)   /* LOG_NOTE (platform.h) */

static NSString *const kBookmarkKey = @"GEICloudSaveFolder";
static dispatch_queue_t s_queue;

static dispatch_queue_t csQueue(void)
{
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s_queue = dispatch_queue_create("ge.cloudsave", DISPATCH_QUEUE_SERIAL); });
    return s_queue;
}

/* The iCloud folder, with access started (iOS security scope); nil if none.
 * Call csEndFolder() with what this returned. */
static NSURL *csBeginFolder(void)
{
#if TARGET_OS_IPHONE
    NSData *bm = [NSUserDefaults.standardUserDefaults dataForKey:kBookmarkKey];
    if (bm == nil) return nil;
    BOOL stale = NO;
    NSURL *u = [NSURL URLByResolvingBookmarkData:bm options:0 relativeToURL:nil
                             bookmarkDataIsStale:&stale error:nil];
    if (u == nil || ![u startAccessingSecurityScopedResource]) return nil;
    if (stale) {
        NSData *fresh = [u bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
        if (fresh) [NSUserDefaults.standardUserDefaults setObject:fresh forKey:kBookmarkKey];
    }
    return u;
#else
    NSURL *drive = [[NSFileManager.defaultManager homeDirectoryForCurrentUser]
        URLByAppendingPathComponent:@"Library/Mobile Documents/com~apple~CloudDocs" isDirectory:YES];
    BOOL dir = NO;
    if (![NSFileManager.defaultManager fileExistsAtPath:drive.path isDirectory:&dir] || !dir) return nil;
    NSURL *u = [drive URLByAppendingPathComponent:@"GoldenEye" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:u withIntermediateDirectories:YES attributes:nil error:nil];
    return u;
#endif
}

static void csEndFolder(NSURL *u)
{
#if TARGET_OS_IPHONE
    [u stopAccessingSecurityScopedResource];
#else
    (void)u;
#endif
}

static NSDate *csModDate(NSURL *u)
{
    return [NSFileManager.defaultManager attributesOfItemAtPath:u.path error:nil].fileModificationDate;
}

/* Coordinated read of the iCloud copy (downloads it if it is only a
 * placeholder). */
static NSData *csReadCloud(NSURL *cloud, NSDate **outDate)
{
    __block NSData *data = nil;
    __block NSDate *date = nil;
    NSError *err = nil;
    [[[NSFileCoordinator alloc] initWithFilePresenter:nil]
        coordinateReadingItemAtURL:cloud options:0 error:&err byAccessor:^(NSURL *u) {
            data = [NSData dataWithContentsOfURL:u];
            date = csModDate(u);
        }];
    if (outDate) *outDate = date;
    return data;
}

static BOOL csWriteCloud(NSURL *cloud, NSData *data, NSDate *date)
{
    __block BOOL ok = NO;
    NSError *err = nil;
    [[[NSFileCoordinator alloc] initWithFilePresenter:nil]
        coordinateWritingItemAtURL:cloud options:NSFileCoordinatorWritingForReplacing error:&err
                        byAccessor:^(NSURL *u) {
            ok = [data writeToURL:u atomically:YES];
            if (ok && date) {
                [NSFileManager.defaultManager setAttributes:@{ NSFileModificationDate: date }
                                               ofItemAtPath:u.path error:nil];
            }
        }];
    return ok;
}

/* Returns 1 if the local save was replaced by the iCloud copy. */
static int csSyncIn(NSString *localPath)
{
    NSURL *folder = csBeginFolder();
    if (folder == nil) return 0;
    int replaced = 0;
    NSURL *cloud = [folder URLByAppendingPathComponent:@"ge007.eep"];
    NSURL *local = [NSURL fileURLWithPath:localPath];
    NSDate *cloudDate = nil;
    NSData *cloudData = csReadCloud(cloud, &cloudDate);
    NSData *localData = [NSData dataWithContentsOfURL:local];
    NSDate *localDate = csModDate(local);

    if (cloudData.length > 0 && ![cloudData isEqualToData:localData] &&
        (localData == nil || localDate == nil ||
         [cloudDate timeIntervalSinceDate:localDate] > 1.0)) {
        if (localData != nil) {
            [localData writeToFile:[localPath stringByAppendingString:@".before-icloud.bak"] atomically:YES];
        }
        if ([cloudData writeToURL:local atomically:YES]) {
            if (cloudDate) {
                [NSFileManager.defaultManager setAttributes:@{ NSFileModificationDate: cloudDate }
                                               ofItemAtPath:localPath error:nil];
            }
            replaced = 1;
            CS_LOG("cloudsave: loaded the newer save from iCloud Drive (%s)", cloud.path.UTF8String);
        }
    } else if (localData.length > 0 && ![cloudData isEqualToData:localData]) {
        if (csWriteCloud(cloud, localData, localDate)) {
            CS_LOG("cloudsave: copied this device's newer save to iCloud Drive");
        }
    } else {
        CS_LOG("cloudsave: iCloud Drive save is in step (%s)", cloud.path.UTF8String);
    }
    csEndFolder(folder);
    return replaced;
}

void cloudSaveSyncIn(const char *localPath)
{
    @autoreleasepool {
        NSString *p = [NSString stringWithUTF8String:localPath];
        /* Don't hold up boot for long if iCloud is slow or offline. */
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        dispatch_async(csQueue(), ^{ @autoreleasepool { csSyncIn(p); } dispatch_semaphore_signal(done); });
        if (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC)) != 0) {
            CS_LOG("cloudsave: iCloud Drive did not answer in time; using this device's save");
        }
    }
}

void cloudSavePush(const char *localPath)
{
    NSString *p = [NSString stringWithUTF8String:localPath];
    static int pending = 0;   /* coalesce a burst of writes into one copy */
    if (__atomic_exchange_n(&pending, 1, __ATOMIC_ACQ_REL)) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), csQueue(), ^{
        @autoreleasepool {
            __atomic_store_n(&pending, 0, __ATOMIC_RELEASE);
            NSURL *folder = csBeginFolder();
            if (folder == nil) return;
            NSURL *local = [NSURL fileURLWithPath:p];
            NSData *d = [NSData dataWithContentsOfURL:local];
            if (d.length > 0 && !csWriteCloud([folder URLByAppendingPathComponent:@"ge007.eep"], d, csModDate(local))) {
                CS_LOG("cloudsave: could not copy the save to iCloud Drive");
            }
            csEndFolder(folder);
        }
    });
}

#if TARGET_OS_IPHONE
/* ---- iPhone / iPad folder picker ------------------------------------ */
extern const char *sysResolvePath(const char *path);

@interface GECloudPickerDelegate : NSObject <UIDocumentPickerDelegate>
@end

static GECloudPickerDelegate *s_pickerDelegate;

static UIViewController *csTopController(void)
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

static void csAlert(NSString *title, NSString *msg)
{
    UIViewController *vc = csTopController();
    if (vc == nil) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg
                                                        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}

@implementation GECloudPickerDelegate
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    NSURL *u = urls.firstObject;
    if (u == nil || ![u startAccessingSecurityScopedResource]) return;
    NSData *bm = [u bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
    [u stopAccessingSecurityScopedResource];
    if (bm == nil) { csAlert(@"iCloud saves", @"That folder can't be used. Try another one."); return; }
    [NSUserDefaults.standardUserDefaults setObject:bm forKey:kBookmarkKey];
    NSString *local = [NSString stringWithUTF8String:sysResolvePath("$S/ge007.eep")];
    NSString *name = u.lastPathComponent;
    dispatch_async(csQueue(), ^{
        int replaced = csSyncIn(local);
        dispatch_async(dispatch_get_main_queue(), ^{
            csAlert(@"iCloud saves on",
                    replaced
                    ? [NSString stringWithFormat:@"Your save was loaded from \"%@\". Close the game "
                       "(swipe it away in the app switcher) and open it again to play it.", name]
                    : [NSString stringWithFormat:@"Your save now syncs with \"%@\" in iCloud Drive. "
                       "Quit the game on one device before playing on another.", name]);
        });
    });
}
@end

void cloudSaveChooseFolder(void)
{
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *vc = csTopController();
        if (vc == nil) return;
        if (s_pickerDelegate == nil) s_pickerDelegate = [GECloudPickerDelegate new];
        UIDocumentPickerViewController *p =
            [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeFolder ]];
        p.delegate = s_pickerDelegate;
        p.directoryURL = [NSURL fileURLWithPath:@"/private/var/mobile/Library/Mobile Documents/com~apple~CloudDocs"];
        UIAlertController *a = [UIAlertController
            alertControllerWithTitle:@"iCloud saves"
                             message:@"Pick the GoldenEye folder in iCloud Drive (make it with the "
                                     @"new-folder button if it isn't there). The Mac version uses "
                                     @"the same folder."
                      preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [a addAction:[UIAlertAction actionWithTitle:@"Choose Folder" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *x) {
            [csTopController() presentViewController:p animated:YES completion:nil];
        }]];
        [vc presentViewController:a animated:YES completion:nil];
    });
}
#else
void cloudSaveChooseFolder(void) {}
#endif
