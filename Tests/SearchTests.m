#import "Search.h"
#define check(cond)                                                                                            \
    do {                                                                                                       \
        if (!(cond)) {                                                                                         \
            NSLog(@"FAIL at line %d: %s", __LINE__, #cond);                                                    \
            return 1;                                                                                          \
        }                                                                                                      \
    } while (0)
int main(int argc, char **argv) {
    @autoreleasepool {
        NSArray *fixture = @[
            [Match at:@"/tmp/Sketches" kind:Folders], [Match at:@"/tmp/Sketch.app" kind:Apps],
            [Match at:@"/tmp/Sketch" kind:Folders], [Match at:@"/tmp/Sketch.mp3" kind:Media],
            [Match at:@"/tmp/café.pdf" kind:Files], [Match at:@"/tmp/Sketch.app" kind:Apps]
        ];
        check(Rank(fixture, @"sketch").firstObject.kind == Apps);
        check(Rank(fixture, @"sketch").count == 4);
        check(Rank(fixture, @"SK").count == 4);
        check(Rank(fixture, @"CaFe").count == 1);
        check(Rank(fixture, @"Sketch.mp3").firstObject.kind == Media);
        check(Rank(fixture, @"mp3").count == 1);
        check(Rank(fixture, @"no such name").count == 0);
        NSArray *apps = InstalledApps();
        check([Rank(apps, @"calc").firstObject.name isEqual:@"Calculator"]);
        NSString *actions = @"/System/Library/CoreServices/Finder.app/Contents/Applications";
        NSString *airDrop = [actions stringByAppendingPathComponent:@"AirDrop.app"];
        NSArray *withNamesake = [apps arrayByAddingObject:[Match at:@"/tmp/AirDrop" kind:Folders]];
        check([[Rank(apps, @"air") valueForKey:@"path"] containsObject:airDrop]);
        for (NSString *q in @[ @"airdr", @"AiRdRoP", @"air drop", @"air-drop" ]) {
            Match *top = Rank(withNamesake, q).firstObject;
            check([top.path isEqual:airDrop]);
            check([top.parent isEqual:@"Finder"]);
            check(top.kind == Apps);
        }
        for (NSString *name in @[ @"Recents", @"iCloud Drive", @"Network", @"Computer" ]) {
            NSString *path =
                [actions stringByAppendingPathComponent:[name stringByAppendingPathExtension:@"app"]];
            if ([NSFileManager.defaultManager fileExistsAtPath:path])
                check([Rank(apps, name).firstObject.path isEqual:path]);
        }
        check([Rank(apps, @"iclouddrive").firstObject.path.lastPathComponent isEqual:@"iCloud Drive.app"]);
        NSDictionary *settings = @{
            @"Wi-Fi" : @[ @"wifi", @"WI-FI", @"Wi‑Fi", @"wi fi", @"wifi settings", @"wireless" ],
            @"Bluetooth" : @[ @"blu", @"Bluetooth", @"bt", @"blue tooth", @"settings bluetooth" ],
            @"Displays" : @[ @"brightness", @"display" ],
            @"Sound" : @[ @"volume", @"sound" ],
            @"Network" : @[ @"network settings" ],
            @"Appearance" : @[ @"dark mode" ]
        };
        for (NSString *name in settings) {
            for (NSString *query in settings[name]) {
                Match *pane = Rank(apps, query).firstObject;
                check(pane.kind == SettingsPane && [pane.name isEqual:name]);
                check([pane.parent isEqual:@"System Settings"]);
                check([pane.openURL.scheme isEqual:@"x-apple.systempreferences"]);
                check([NSFileManager.defaultManager fileExistsAtPath:pane.path]);
            }
        }
        check([Rank(apps, @"wifi").firstObject.openURL.absoluteString
            isEqual:@"x-apple.systempreferences:com.apple.wifi-settings-extension"]);
        check([Rank(apps, @"bluetooth").firstObject.openURL.absoluteString
            isEqual:@"x-apple.systempreferences:com.apple.BluetoothSettings"]);
        check(Rank(apps, @"airdrop").firstObject.openURL.isFileURL);
        check(Rank(apps, @"settings").firstObject.kind == Apps);
        check(!Rank(apps, @"wifi?toggle").count);
        CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
        for (int i = 0; i < 500; i++)
            @autoreleasepool {
                Rank(apps, @"cal");
            }
        printf("%lu apps, %.3f ms average ranking time\n", apps.count,
               (CFAbsoluteTimeGetCurrent() - start) * 2);
        for (int i = 1; i < argc; i++) {
            NSString *q = @(argv[i]);
            start = CFAbsoluteTimeGetCurrent();
            NSArray<Match *> *hits = Rank(FindFiles(q), q);
            printf("%lu matches, %.2f ms\n", hits.count, (CFAbsoluteTimeGetCurrent() - start) * 1000);
            for (Match *hit in [hits subarrayWithRange:NSMakeRange(0, MIN(hits.count, 3))])
                printf("  %ld %s\n", hit.kind, hit.name.UTF8String);
        }
    }
}
