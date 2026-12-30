// Compiled into the app target by apple.sh. Only the local app sandbox is used
// to exchange events with Godot. No support server or photo library access.
#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>
#import <ImageIO/ImageIO.h>
#import <arpa/inet.h>
#import <fcntl.h>
#import <unistd.h>

static NSString *const SJType = @"_superjoker._tcp.";
static NSString *SJPath(NSString *file) {
    return [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject
            stringByAppendingPathComponent:file];
}

@interface SJServices : NSObject <NSNetServiceDelegate, NSNetServiceBrowserDelegate, PHPickerViewControllerDelegate>
@property(nonatomic,strong) dispatch_source_t watcher;
@property(nonatomic,strong) NSNetService *publication;
@property(nonatomic,strong) NSNetServiceBrowser *browser;
@property(nonatomic,strong) NSMutableDictionary<NSString *, NSNetService *> *peers;
@property(nonatomic,copy) NSDictionary *request;
@property(nonatomic,copy) NSString *state;
@property(nonatomic,copy) NSString *photoID;
@end

@implementation SJServices
+ (void)load {
    // Defer UIKit work until the app has a main run loop.
    dispatch_async(dispatch_get_main_queue(), ^{
        static SJServices *services;
        services = [SJServices new];
        [services install];
    });
}

- (void)install {
    self.peers = [NSMutableDictionary dictionary];
    NSString *dir = SJPath(@"sj-input");
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    for (NSString *old in @[@"lan", @"photo"]) {
        [fm removeItemAtPath:[dir stringByAppendingPathComponent:old] error:nil];
    }
    [fm removeItemAtPath:SJPath(@"sj-image.jpg") error:nil];
    int fd = open(dir.fileSystemRepresentation, O_EVTONLY);
    if (fd < 0) return;
    self.watcher = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, fd, DISPATCH_VNODE_WRITE, dispatch_get_main_queue());
    dispatch_source_set_event_handler(self.watcher, ^{ [self readCommands]; });
    dispatch_source_set_cancel_handler(self.watcher, ^{ close(fd); });
    dispatch_resume(self.watcher);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resume:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(suspend:) name:UIApplicationDidEnterBackgroundNotification object:nil];
}

- (NSDictionary *)take:(NSString *)name {
    NSString *path = SJPath([@"sj-input" stringByAppendingPathComponent:name]);
    NSString *pending = SJPath(@"sj-reading");
    if (rename(path.fileSystemRepresentation, pending.fileSystemRepresentation) != 0) return nil;
    NSData *data = [NSData dataWithContentsOfFile:pending];
    [NSFileManager.defaultManager removeItemAtPath:pending error:nil];
    if (!data) return nil;
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
}

- (void)readCommands {
    NSDictionary *lan = [self take:@"lan"];
    if (lan) {
        BOOL update = [lan[@"id"] isEqual:self.request[@"id"]] && self.publication;
        self.request = lan;
        if (update) [self updateRecord];
        else [self restart];
    }
    NSDictionary *photo = [self take:@"photo"];
    if (photo) [self selectImage:photo[@"id"]];
}

- (void)resume:(NSNotification *)note {
    if (self.request && ![self.request[@"mode"] isEqual:@"stop"]) [self restart];
}
- (void)suspend:(NSNotification *)note { [self stop]; }
- (void)stop {
    self.browser.delegate = nil;
    [self.browser stop];
    self.browser = nil;
    self.publication.delegate = nil;
    [self.publication stop];
    self.publication = nil;
    for (NSNetService *peer in self.peers.allValues) {
        peer.delegate = nil;
        [peer stopMonitoring];
        [peer stop];
    }
    [self.peers removeAllObjects];
}

- (void)restart {
    [self stop];
    NSString *op = self.request[@"mode"];
    if ([op isEqual:@"stop"] || UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) return;
    [self report:@"starting"];
    if ([op isEqual:@"host"]) {
        self.publication = [[NSNetService alloc] initWithDomain:@"local." type:SJType
            name:[@"SJ-" stringByAppendingString:self.request[@"token"]] port:39281];
        self.publication.delegate = self;
        [self updateRecord];
        [self.publication publish];
    } else {
        self.browser = [NSNetServiceBrowser new];
        self.browser.delegate = self;
        [self.browser searchForServicesOfType:SJType inDomain:@"local."];
    }
}

- (void)updateRecord {
    NSData *ad = [self.request[@"ad"] dataUsingEncoding:NSUTF8StringEncoding];
    if (ad.length && ad.length <= 192)
        [self.publication setTXTRecordData:[NSNetService dataFromTXTRecordDictionary:@{@"ad":ad}]];
}

- (void)report:(NSString *)state {
    self.state = state;
    NSMutableArray *rooms = [NSMutableArray array];
    for (NSNetService *peer in self.peers.allValues) {
        if (peer.port != 39281 || !peer.TXTRecordData) continue;
        NSData *ad = [NSNetService dictionaryFromTXTRecordData:peer.TXTRecordData][@"ad"];
        if (![ad isKindOfClass:NSData.class] || ad.length > 192) continue;
        NSString *title = [[NSString alloc] initWithData:ad encoding:NSUTF8StringEncoding];
        if (![title hasPrefix:@"ND1|"]) continue;
        for (NSData *addr in peer.addresses) {
            if (addr.length < sizeof(sockaddr_in)) continue;
            const sockaddr_in *v4 = (const sockaddr_in *)addr.bytes;
            if (v4->sin_family != AF_INET) continue;
            char ip[INET_ADDRSTRLEN];
            if (inet_ntop(AF_INET, &v4->sin_addr, ip, sizeof(ip))) {
                [rooms addObject:@[[NSString stringWithUTF8String:ip], title]];
                break;
            }
        }
    }
    NSDictionary *data = @{@"id":self.request[@"id"], @"state":state, @"rooms":rooms};
    [[NSJSONSerialization dataWithJSONObject:data options:0 error:nil] writeToFile:SJPath(@"sj-lan.json") atomically:YES];
}

- (void)netServiceDidPublish:(NSNetService *)service {
    if (service == self.publication) { [self updateRecord]; [self report:@"published"]; }
}
- (void)netService:(NSNetService *)service didNotPublish:(NSDictionary *)error {
    if (service == self.publication) [self report:@"error"];
}
- (void)netServiceBrowserWillSearch:(NSNetServiceBrowser *)browser {
    if (browser == self.browser) [self report:@"searching"];
}
- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didNotSearch:(NSDictionary *)error {
    if (browser == self.browser) [self report:@"error"];
}
- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didFindService:(NSNetService *)peer moreComing:(BOOL)more {
    if (browser != self.browser || ![peer.name hasPrefix:@"SJ-"] || self.peers.count >= 64 || self.peers[peer.name]) return;
    self.peers[peer.name] = peer;
    peer.delegate = self;
    [peer resolveWithTimeout:6];
}
- (void)netServiceBrowser:(NSNetServiceBrowser *)browser didRemoveService:(NSNetService *)peer moreComing:(BOOL)more {
    if (browser != self.browser) return;
    NSNetService *old = self.peers[peer.name];
    old.delegate = nil;
    [old stopMonitoring];
    [old stop];
    [self.peers removeObjectForKey:peer.name];
    [self report:@"searching"];
}
- (void)netServiceDidResolveAddress:(NSNetService *)peer {
    [peer startMonitoring];
    [self report:@"searching"];
}
- (void)netService:(NSNetService *)peer didUpdateTXTRecordData:(NSData *)record {
    [self report:@"searching"];
}
- (void)netService:(NSNetService *)peer didNotResolve:(NSDictionary *)error {
    if (self.peers[peer.name] == peer) [self.peers removeObjectForKey:peer.name];
}

// PHPicker grants access only to the selected item. Downsample and honor EXIF
// before handing a metadata-free copy to the game.
- (void)finishPhoto:(NSString *)state {
    NSDictionary *result = @{@"id":self.photoID, @"state":state};
    [[NSJSONSerialization dataWithJSONObject:result options:0 error:nil] writeToFile:SJPath(@"sj-photo.json") atomically:YES];
    self.photoID = nil;
}
- (void)selectImage:(NSString *)identifier {
    if (self.photoID) return;
    self.photoID = identifier;
    if (@available(iOS 14, *)) {
        UIViewController *root = UIApplication.sharedApplication.keyWindow.rootViewController;
        if (!root || root.presentedViewController) { [self finishPhoto:@"error"]; return; }
        PHPickerConfiguration *config = [PHPickerConfiguration new];
        config.filter = PHPickerFilter.imagesFilter;
        config.selectionLimit = 1;
        PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
        picker.delegate = self;
        [root presentViewController:picker animated:YES completion:nil];
    } else [self finishPhoto:@"error"];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results API_AVAILABLE(ios(14)) {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!results.count) { [self finishPhoto:@"cancel"]; return; }
    [results.firstObject.itemProvider loadFileRepresentationForTypeIdentifier:@"public.image" completionHandler:^(NSURL *url, NSError *error) {
        CGImageSourceRef src = url ? CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL) : NULL;
        BOOL ok = NO;
        if (src) {
            NSDictionary *options = @{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                                      (id)kCGImageSourceCreateThumbnailWithTransform:@YES,
                                      (id)kCGImageSourceThumbnailMaxPixelSize:@2048};
            CGImageRef thumb = CGImageSourceCreateThumbnailAtIndex(src, 0, (__bridge CFDictionaryRef)options);
            if (thumb) {
                ok = [UIImageJPEGRepresentation([UIImage imageWithCGImage:thumb], 0.94) writeToFile:SJPath(@"sj-image.jpg") atomically:YES];
                CGImageRelease(thumb);
            }
            CFRelease(src);
        }
        dispatch_async(dispatch_get_main_queue(), ^{ [self finishPhoto:ok ? @"ok" : @"error"]; });
    }];
}
@end
