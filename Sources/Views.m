#import "Views.h"
#import <QuartzCore/QuartzCore.h>

NSColor *Ink(CGFloat alpha) {
    return [NSColor colorWithWhite:1 alpha:alpha];
}
NSImage *Symbol(NSString *name, CGFloat size) {
    NSImage *symbol = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    return [symbol imageWithSymbolConfiguration:[NSImageSymbolConfiguration
                                                    configurationWithPointSize:size
                                                                        weight:NSFontWeightRegular]];
}
NSImage *IconFor(Match *match) {
    static NSCache *icons;
    if (!icons) {
        icons = [NSCache new];
        icons.countLimit = 72;
    }
    NSImage *icon = [icons objectForKey:match.path];
    if (!icon) {
        icon = [NSWorkspace.sharedWorkspace iconForFile:match.path];
        if (icon)
            [icons setObject:icon forKey:match.path];
    }
    return icon;
}
static void DrawText(NSString *s, NSRect r, CGFloat size, CGFloat weight, CGFloat opacity, BOOL center,
                     BOOL middle) {
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.alignment = center ? NSTextAlignmentCenter : NSTextAlignmentLeft;
    style.lineBreakMode = middle ? NSLineBreakByTruncatingMiddle : NSLineBreakByTruncatingTail;
    NSFont *font = [NSFont systemFontOfSize:size weight:weight];
    NSDictionary *attrs = @{
        NSFontAttributeName : font,
        NSForegroundColorAttributeName : Ink(opacity),
        NSParagraphStyleAttributeName : style
    };
    CGFloat h = ceil(font.ascender - font.descender + font.leading);
    r.origin.y = round(NSMidY(r) - h / 2.0);
    r.size.height = h + 1;
    [s drawInRect:r withAttributes:attrs];
}
static void Fill(NSRect rect, CGFloat radius, CGFloat alpha) {
    [Ink(alpha) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius] fill];
}
static void DrawSymbol(NSString *name, NSRect frame, CGFloat size, CGFloat opacity) {
    NSImageSymbolConfiguration *configuration =
        [NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightRegular];
    configuration = [configuration
        configurationByApplyingConfiguration:[NSImageSymbolConfiguration
                                                 configurationWithPaletteColors:@[ NSColor.whiteColor ]]];
    NSImage *s = [[NSImage imageWithSystemSymbolName:name
                            accessibilityDescription:nil] imageWithSymbolConfiguration:configuration];
    NSRect dest = NSMakeRect(round(NSMidX(frame) - s.size.width / 2), round(NSMidY(frame) - s.size.height / 2),
                             s.size.width, s.size.height);
    [s drawInRect:dest
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:opacity
        respectFlipped:YES
                 hints:nil];
}

@implementation HaloPanel
- (void)copyAnswer {
    if (!self.answer.length)
        return;
    NSPasteboard *board = NSPasteboard.generalPasteboard;
    [board clearContents];
    [board setString:self.answer forType:NSPasteboardTypeString];
}
- (BOOL)canBecomeKeyWindow {
    return YES;
}
- (BOOL)canBecomeMainWindow {
    return NO;
}
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if ((event.modifierFlags & NSEventModifierFlagDeviceIndependentFlagsMask) == NSEventModifierFlagCommand) {
        if (self.answer && [event.charactersIgnoringModifiers.lowercaseString isEqual:@"c"] &&
            [self.firstResponder isKindOfClass:NSTextView.class] &&
            ![(NSTextView *)self.firstResponder selectedRange].length) {
            [self copyAnswer];
            return YES;
        }
        NSDictionary *actions =
            @{@"a" : @"selectAll:", @"v" : @"paste:", @"x" : @"cut:", @"c" : @"copy:", @"z" : @"undo:"};
        NSString *action = actions[event.charactersIgnoringModifiers.lowercaseString];
        if (action)
            return [NSApp sendAction:NSSelectorFromString(action) to:nil from:self];
    }
    return [super performKeyEquivalent:event];
}
@end
@implementation AnswerRow
- (BOOL)isFlipped {
    return YES;
}
- (void)setAnswer:(NSString *)answer {
    _answer = [answer copy];
    [self setAccessibilityLabel:answer ? [@"Copy result, " stringByAppendingString:answer] : nil];
    self.toolTip = answer;
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)rect {
    if (!_answer)
        return;
    CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
    Fill(NSInsetRect(self.bounds, 0, 1), 17, self.highlighted ? .26 : .17);
    DrawSymbol(@"equal", NSMakeRect(12, 0, 32, h), 18, .72);
    CGFloat fontSize = w < 400 ? 22 : 25;
    while (fontSize > 15 && [_answer sizeWithAttributes:@{
                                NSFontAttributeName : [NSFont systemFontOfSize:fontSize
                                                                        weight:NSFontWeightMedium]
                            }]
                                    .width > w - 150)
        fontSize--;
    DrawText(_answer, NSMakeRect(53, 0, w - 150, h), fontSize, NSFontWeightMedium, 1, NO, NO);
    DrawText(@"Copy", NSMakeRect(w - 87, 0, 47, h), 13, NSFontWeightMedium, .82, YES, NO);
    Fill(NSMakeRect(w - 38, (h - 22) / 2, 26, 22), 6, .14);
    DrawSymbol(@"return", NSMakeRect(w - 38, (h - 22) / 2, 26, 22), 12, .94);
}
@end
@implementation Canvas
- (BOOL)isFlipped {
    return YES;
}
@end
@implementation Glass
+ (instancetype)surface:(NSRect)frame {
    Glass *v = [[Glass alloc] initWithFrame:frame];
    v.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    v.material = NSVisualEffectMaterialHUDWindow;
    v.state = NSVisualEffectStateActive;
    v.wantsLayer = YES;
    v.layer.masksToBounds = YES;
    v.layer.cornerRadius = MIN(29, frame.size.height / 2);
    v.layer.cornerCurve =
        frame.size.width == frame.size.height ? kCACornerCurveCircular : kCACornerCurveContinuous;
    v.layer.borderWidth = 0.8;
    v.layer.borderColor = Ink(.23).CGColor;
    CAGradientLayer *shade = [CAGradientLayer layer];
    shade.frame = v.bounds;
    shade.autoresizingMask = kCALayerWidthSizable | kCALayerHeightSizable;
    shade.colors = @[
        (id)[NSColor colorWithWhite:.165 alpha:.84].CGColor,
        (id)[NSColor colorWithWhite:.125 alpha:.82].CGColor, (id)[NSColor colorWithWhite:.145 alpha:.81].CGColor
    ];
    [v.layer addSublayer:shade];
    return v;
}
@end

@implementation Row
- (BOOL)isFlipped {
    return YES;
}
- (void)setChosen:(BOOL)value {
    _chosen = value;
    self.needsDisplay = YES;
    [self setAccessibilitySelected:value];
}
- (void)setMatch:(Match *)match {
    _match = match;
    self.toolTip =
        match.kind == SettingsPane ? [@"System Settings → " stringByAppendingString:match.name] : match.path;
    if (!match) {
        [self setAccessibilityLabel:nil];
        return;
    }
    [self setAccessibilityLabel:[NSString stringWithFormat:@"%@, %@", match.name, match.parent]];
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)rect {
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (_chosen || self.highlighted)
        Fill(NSInsetRect(self.bounds, 0, 1), 17, self.highlighted ? .26 : .17);
    CGFloat size = _compact ? 35 : 40;
    CGFloat start = _compact ? 51 : 59;
    NSImage *icon = IconFor(_match);
    [icon drawInRect:NSMakeRect(8, round((h - size) / 2), size, size)
              fromRect:NSZeroRect
             operation:NSCompositingOperationSourceOver
              fraction:1
        respectFlipped:YES
                 hints:@{NSImageHintInterpolation : @(NSImageInterpolationHigh)}];
    // In the side layout reserve just the return key so names and paths stay readable.
    CGFloat textWidth = w - start - (_chosen ? (_compact ? 48 : 103) : 12);
    CGFloat line = _compact ? 27 : 30;
    DrawText(_match.name, NSMakeRect(start, _compact ? 5 : 8, textWidth, 22), _compact ? 15.5 : 16.5,
             _chosen ? NSFontWeightSemibold : NSFontWeightMedium, .99, NO, YES);
    DrawSymbol(_match.kind == SettingsPane ? @"gearshape" : @"folder", NSMakeRect(start, line + 1, 14, 18), 11,
               _chosen ? .78 : .56);
    DrawText(_match.parent, NSMakeRect(start + 19, line, textWidth - 19, 19), _compact ? 12.5 : 13,
             NSFontWeightRegular, _chosen ? .78 : .59, NO, YES);
    if (_chosen) {
        if (!_compact)
            DrawText(@"Open", NSMakeRect(w - 87, 0, 47, h), 13, NSFontWeightMedium, .82, YES, NO);
        Fill(NSMakeRect(w - 38, (h - 22) / 2, 26, 22), 6, .14);
        DrawSymbol(@"return", NSMakeRect(w - 38, (h - 22) / 2, 26, 22), 12, .94);
    }
}
@end

@implementation DragBar {
    NSPoint _down, _grab;
    BOOL _dragging;
}
// Preserve standard text selection on the typed query. Blank space, the
// placeholder, and both icons all act as a handle without adding controls.
- (NSView *)hitTest:(NSPoint)point {
    NSView *hit = [super hitTest:point];
    if (!hit)
        return nil;
    if (_field.stringValue.length &&
        NSPointInRect([self convertPoint:point fromView:self.superview], _field.frame)) {
        CGFloat width = [_field.stringValue sizeWithAttributes:@{NSFontAttributeName : _field.font}].width;
        if (point.x - NSMinX(self.frame) < NSMinX(_field.frame) + width + 9)
            return hit;
    }
    return self;
}
- (BOOL)mouseDownCanMoveWindow {
    return NO;
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {
    return YES;
}
- (void)mouseDown:(NSEvent *)event {
    _down = [self.window convertPointToScreen:event.locationInWindow];
    _grab = [self convertPoint:event.locationInWindow fromView:nil];
    _dragging = NO;
    if (event.clickCount == 2 && _grab.x < 55)
        self.resetBar();
    _grab.x += _horizontalInset;
}
- (void)track:(NSEvent *)event finished:(BOOL)finished {
    NSPoint p = [self.window convertPointToScreen:event.locationInWindow];
    if (!_dragging && hypot(p.x - _down.x, p.y - _down.y) < 3)
        return;
    if (!_dragging) {
        _dragging = YES;
        [NSCursor.closedHandCursor set];
    }
    self.moveBar(NSMakePoint(p.x - _grab.x, p.y + _grab.y), p,
                 !(event.modifierFlags & NSEventModifierFlagOption), finished);
}
- (void)mouseDragged:(NSEvent *)event {
    [self track:event finished:NO];
}
- (void)mouseUp:(NSEvent *)event {
    if (_dragging) {
        [self track:event finished:YES];
        _dragging = NO;
        [NSCursor.arrowCursor set];
    } else if (self.window.firstResponder != _field.currentEditor) {
        [self.window makeFirstResponder:_field];
    }
}
@end
