#import "Search.h"
#import <CoreServices/CoreServices.h>

static NSString *const FinderActions = @"/System/Library/CoreServices/Finder.app/Contents/Applications";

static NSString *Fold(NSString *s) {
    return [s stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSCaseInsensitiveSearch |
                                         NSWidthInsensitiveSearch
                                  locale:nil];
}

// Accept both "AirDrop" and "air drop", even when Finder uses a localized display name.
static NSString *ActionKey(NSString *folded) {
    static NSCharacterSet *separators;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        separators = [NSCharacterSet characterSetWithCharactersInString:@" -‐‑–&"];
    });
    return [[folded componentsSeparatedByCharactersInSet:separators] componentsJoinedByString:@""];
}

@interface Match ()
@property(nonatomic, copy) NSString *key, *initials, *actionKey;
@property(nonatomic, copy) NSArray<NSString *> *aliases;
@property(nonatomic, copy) NSURL *settingsURL;
@end

@implementation Match
- (NSURL *)openURL {
    return self.settingsURL ?: [NSURL fileURLWithPath:self.path];
}

+ (NSArray<Match *> *)settingsPanes {
    // Only use built-in destinations. Search text never becomes part of a URL.
    static NSArray<Match *> *panes;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        // Extension filename, user-facing name, then optional search aliases.
        NSArray *catalog = @[
            @[ @"Wi-Fi", @"Wi-Fi", @"wireless", @"internet" ],
            @[ @"Bluetooth", @"Bluetooth", @"bt", @"airpods", @"pair device" ],
            @[ @"Network", @"Network", @"ethernet" ],
            @[ @"Sound", @"Sound", @"volume", @"audio", @"speakers", @"microphone" ],
            @[ @"DisplaysExt", @"Displays", @"brightness", @"monitors", @"resolution", @"night shift" ],
            @[ @"PowerPreferences", @"Battery", @"power", @"low power mode" ],
            @[ @"Appearance", @"Appearance", @"dark mode", @"light mode" ],
            @[ @"Wallpaper", @"Wallpaper", @"background" ],
            @[ @"KeyboardSettings", @"Keyboard" ],
            @[ @"MouseExtension", @"Mouse" ],
            @[ @"TrackpadExtension", @"Trackpad", @"gestures" ],
            @[ @"DesktopSettings", @"Desktop & Dock", @"dock", @"mission control" ],
            @[ @"NotificationsSettings", @"Notifications", @"alerts" ],
            @[ @"FocusSettingsExtension", @"Focus", @"do not disturb", @"dnd" ],
            @[ @"LockScreen", @"Lock Screen" ],
            @[ @"PrinterScannerSettings", @"Printers & Scanners", @"scanners" ],
            @[ @"AccessibilitySettingsExtension", @"Accessibility" ],
            @[ @"Storage", @"Storage", @"disk space" ],
            @[ @"SoftwareUpdateSettingsExtension", @"Software Update", @"updates", @"macos update" ],
            @[ @"DateAndTime Extension", @"Date & Time", @"time zone" ],
            @[ @"LoginItems", @"Login Items", @"startup apps" ],
            @[ @"TimeMachineSettings", @"Time Machine", @"backup" ],
            @[ @"SpotlightPreferenceExtension", @"Spotlight" ],
            @[ @"AirDropHandoffExtension", @"AirDrop & Handoff", @"handoff" ],
        ];
        NSMutableArray *available = [NSMutableArray array];
        for (NSArray<NSString *> *entry in catalog) {
            NSString *path =
                [NSString stringWithFormat:@"/System/Library/ExtensionKit/Extensions/%@.appex", entry[0]];
            NSDictionary *info = [NSDictionary
                dictionaryWithContentsOfFile:[path stringByAppendingPathComponent:@"Contents/Info.plist"]];
            NSString *identifier = info[@"CFBundleIdentifier"];
            if (![identifier hasPrefix:@"com.apple."])
                continue;
            Match *m = [Match at:path kind:SettingsPane];
            m->_name = entry[1];
            m->_parent = @"System Settings";
            m.key = Fold(m.name);
            m.actionKey = ActionKey(m.key);
            m.settingsURL =
                [NSURL URLWithString:[@"x-apple.systempreferences:" stringByAppendingString:identifier]];
            NSMutableArray *keywords = [NSMutableArray array];
            for (NSUInteger i = 2; i < entry.count; i++)
                [keywords addObject:ActionKey(Fold(entry[i]))];
            m.aliases = keywords;
            [available addObject:m];
        }
        panes = [available copy];
    });
    return panes;
}

+ (instancetype)at:(NSString *)path kind:(ItemKind)kind {
    Match *m = [Match new];
    m->_path = [path copy];
    m->_kind = kind;
    NSString *name = path.lastPathComponent;
    if (kind == Apps) {
        name = [NSFileManager.defaultManager displayNameAtPath:path];
        if ([name.pathExtension.lowercaseString isEqual:@"app"])
            name = name.stringByDeletingPathExtension;
    }
    m->_name = name;
    m->_key = Fold(name);
    if (kind == Apps) {
        // Cache initials once per application, e.g. VSC for Visual Studio Code.
        NSMutableString *initials = [NSMutableString string];
        BOOL start = YES;
        for (NSUInteger i = 0; i < name.length; i++) {
            unichar ch = [name characterAtIndex:i];
            BOOL letter = [NSCharacterSet.alphanumericCharacterSet characterIsMember:ch];
            if (letter && (start || [NSCharacterSet.uppercaseLetterCharacterSet characterIsMember:ch]))
                [initials appendFormat:@"%C", ch];
            start = !letter;
        }
        m->_initials = Fold(initials);
    }
    NSString *folder = path.stringByDeletingLastPathComponent;
    if (kind == Apps && [folder isEqual:FinderActions]) {
        m->_parent = @"Finder";
        m->_actionKey = ActionKey(Fold(path.lastPathComponent.stringByDeletingPathExtension));
    } else {
        m->_parent = [folder isEqual:NSHomeDirectory()] ? folder : folder.stringByAbbreviatingWithTildeInPath;
    }
    return m;
}
@end

NSArray<Match *> *InstalledApps(void) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSMutableArray *out = [NSMutableArray array];
    NSArray *roots = @[
        @"/Applications", @"/System/Applications", @"/System/Library/CoreServices/Applications",
        [@"~/Applications" stringByExpandingTildeInPath]
    ];
    NSMutableArray *dirs = [roots mutableCopy];
    // Finder ships standalone launchers for its destinations. Only scan this one
    // bundle directory, so other apps' private helpers stay out of search.
    [dirs addObject:FinderActions];
    for (NSUInteger i = 0; i < dirs.count; i++) {
        NSString *dir = dirs[i];
        for (NSString *file in [fm contentsOfDirectoryAtPath:dir error:nil]) {
            if ([file hasPrefix:@"."])
                continue;
            NSString *path = [dir stringByAppendingPathComponent:file];
            if ([file.pathExtension.lowercaseString isEqual:@"app"]) {
                if (![path isEqual:NSBundle.mainBundle.bundlePath])
                    [out addObject:[Match at:path kind:Apps]];
            } else if (i < roots.count && !file.pathExtension.length) {
                BOOL folder = NO;
                if ([fm fileExistsAtPath:path isDirectory:&folder] && folder)
                    [dirs addObject:path];
            }
        }
    }
    [out addObject:[Match at:@"/System/Library/CoreServices/Finder.app" kind:Apps]];
    [out addObjectsFromArray:[Match settingsPanes]];
    return out;
}

static NSInteger Score(Match *m, NSString *q, NSString *actionQuery, NSString *paneQuery) {
    NSString *key = m.key;
    if (!q.length)
        return 0;
    if (m.kind == SettingsPane) {
        if (!paneQuery.length)
            return [actionQuery isEqual:@"settings"] ? 50 : 0;
        // An explicit Finder action (e.g. Network) still wins for the bare name.
        if ([m.actionKey isEqual:paneQuery])
            return 239;
        if ([m.actionKey hasPrefix:paneQuery])
            return paneQuery.length >= 3 ? 182 : 155;
        NSInteger score = [m.actionKey containsString:paneQuery] ? 85 : 0;
        for (NSString *alias in m.aliases) {
            if ([alias isEqual:paneQuery])
                return 210;
            if (paneQuery.length >= 3 && [alias hasPrefix:paneQuery])
                score = 130;
        }
        return score;
    }
    if (m.actionKey && actionQuery.length) {
        if ([m.actionKey isEqual:actionQuery])
            return 240;
        if ([m.actionKey hasPrefix:actionQuery])
            return actionQuery.length >= 3 ? 182 : 175;
    }
    NSInteger bonus = m.kind == Apps ? 35 : 0;
    if ([key isEqual:q])
        return 200 + bonus;
    if (m.kind == Apps && [q hasSuffix:@".app"] && [[key stringByAppendingString:@".app"] isEqual:q])
        return 230;
    if ([key.stringByDeletingPathExtension isEqual:q])
        return 170 + bonus;
    NSRange range = [key rangeOfString:q];
    if (range.location == 0)
        return 140 + bonus;
    if (range.location != NSNotFound) {
        return (![NSCharacterSet.alphanumericCharacterSet
                    characterIsMember:[key characterAtIndex:range.location - 1]]
                    ? 110
                    : 80) +
               bonus;
    }
    return [m.initials hasPrefix:q] ? 95 : 0;
}

NSArray<Match *> *Rank(NSArray<Match *> *items, NSString *text) {
    NSString *query = Fold(text);
    NSString *actionQuery = ActionKey(query);
    NSString *paneQuery = actionQuery;
    if ([actionQuery hasSuffix:@"settings"])
        paneQuery = [actionQuery substringToIndex:actionQuery.length - @"settings".length];
    else if ([actionQuery hasPrefix:@"settings"])
        paneQuery = [actionQuery substringFromIndex:@"settings".length];
    NSMutableArray<Match *> *found = [NSMutableArray array];
    NSMutableDictionary *scores = [NSMutableDictionary dictionary];
    for (Match *m in items) {
        if (scores[m.path])
            continue;
        NSInteger score = Score(m, query, actionQuery, paneQuery);
        if (!score && query.length)
            continue;
        scores[m.path] = @(score);
        [found addObject:m];
    }
    if (query.length) {
        [found sortUsingComparator:^NSComparisonResult(Match *a, Match *b) {
            NSComparisonResult cmp = [scores[b.path] compare:scores[a.path]];
            if (cmp)
                return cmp;
            if (query.length && a.name.length != b.name.length)
                return a.name.length < b.name.length ? NSOrderedAscending : NSOrderedDescending;
            cmp = [a.name localizedStandardCompare:b.name];
            return cmp ?: [a.path compare:b.path];
        }];
    }
    if (found.count > 60)
        [found removeObjectsInRange:NSMakeRange(60, found.count - 60)];
    return found;
}

// Use the system metadata store once per settled query, with no live updates.
NSArray<Match *> *FindFiles(NSString *text) {
    if (!text.length || text.length > 255)
        return @[];
    NSMutableArray *matches = [NSMutableArray array];
    NSString *home = NSHomeDirectory();
    NSMutableString *name = [text mutableCopy];
    for (NSString *c in @[ @"\\", @"\"", @"*", @"?" ]) {
        [name replaceOccurrencesOfString:c
                              withString:[@"\\" stringByAppendingString:c]
                                 options:0
                                   range:NSMakeRange(0, name.length)];
    }
    NSString *predicate = [NSString stringWithFormat:@"kMDItemFSName == \"*%@*\"cd", name];
    MDQueryRef query = MDQueryCreate(NULL, (__bridge CFStringRef)predicate, NULL,
                                     (__bridge CFArrayRef) @[ @"kMDItemFSContentChangeDate" ]);
    if (!query)
        return @[];
    MDQuerySetSortOptionFlagsForAttribute(query, kMDItemFSContentChangeDate, kMDQueryReverseSortOrderFlag);
    MDQuerySetMaxCount(query, 500);
    NSArray *roots = @[ home, @"/Users/Shared", @"/Applications", @"/Volumes" ];
    MDQuerySetSearchScope(query, (__bridge CFArrayRef)roots, 0);
    NSString *library = [home stringByAppendingString:@"/Library/"];
    if (MDQueryExecute(query, kMDQuerySynchronous)) {
        CFIndex n = MIN(500, MDQueryGetResultCount(query));
        for (CFIndex i = 0; i < n; i++)
            @autoreleasepool {
                MDItemRef item = (MDItemRef)MDQueryGetResultAtIndex(query, i);
                NSString *path = CFBridgingRelease(MDItemCopyAttribute(item, kMDItemPath));
                if (!path || [path containsString:@"/."] || [path containsString:@".app/"] ||
                    [path isEqual:NSBundle.mainBundle.bundlePath])
                    continue;
                if ([path hasPrefix:library] &&
                    ![path hasPrefix:[library stringByAppendingString:@"Mobile Documents/"]] &&
                    ![path hasPrefix:[library stringByAppendingString:@"CloudStorage/"]])
                    continue;
                NSArray *types = CFBridgingRelease(MDItemCopyAttribute(item, kMDItemContentTypeTree));
                ItemKind kind = Files;
                if ([path.pathExtension.lowercaseString isEqual:@"app"])
                    kind = Apps;
                else if ([types containsObject:@"public.folder"] &&
                         ![types containsObject:@"com.apple.package"])
                    kind = Folders;
                else if ([types containsObject:@"public.audiovisual-content"] ||
                         [types containsObject:@"public.image"] || [types containsObject:@"public.audio"])
                    kind = Media;
                [matches addObject:[Match at:path kind:kind]];
            }
    }
    CFRelease(query);
    return matches;
}
