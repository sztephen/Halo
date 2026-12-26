#import <Cocoa/Cocoa.h>

typedef NS_ENUM(NSInteger, ItemKind) { Apps, Folders, Files, Media };
@interface Match : NSObject
@property(nonatomic, copy, readonly) NSString *path, *name, *parent;
@property(nonatomic, readonly) ItemKind kind;
+ (instancetype)at:(NSString *)path kind:(ItemKind)kind;
@end

NSArray<Match *> *InstalledApps(void);
NSArray<Match *> *Rank(NSArray<Match *> *items, NSString *text);
NSArray<Match *> *FindFiles(NSString *text);
