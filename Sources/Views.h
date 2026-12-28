#import "Search.h"

NSColor *Ink(CGFloat alpha);
NSImage *Symbol(NSString *name, CGFloat size);
NSImage *IconFor(Match *match);
@interface HaloPanel : NSPanel
@property(nonatomic, copy) NSString *answer;
- (void)copyAnswer;
@end
@interface AnswerRow : NSButton
@property(nonatomic, copy) NSString *answer;
@end
@interface Canvas : NSView
@end
@interface Glass : NSVisualEffectView
+ (instancetype)surface:(NSRect)frame;
@end
@interface Row : NSButton
@property(nonatomic, strong) Match *match;
@property(nonatomic) BOOL chosen, compact;
@end

@interface DragBar : Canvas
@property(nonatomic) CGFloat horizontalInset;
@property(nonatomic, weak) NSTextField *field;
@property(nonatomic, copy) void (^moveBar)(NSPoint topLeft, NSPoint pointer, BOOL snap, BOOL finished);
@property(nonatomic, copy) void (^resetBar)(void);
@end
