#import <Cocoa/Cocoa.h>
@interface Shortcut : NSObject
@property(nonatomic, readonly, copy) NSString *label;
- (instancetype)initWithAction:(void (^)(void))action;
- (void)stop;
@end
