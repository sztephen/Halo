#import <Cocoa/Cocoa.h>

static const CGFloat Width = 560, Header = 58, RowHeight = 58, ResultsY = 68;
static const CGFloat SideWidth = 382, SideRowHeight = 52;
typedef NS_ENUM(NSInteger, DockSide) { Floating, DockLeft, DockRight };
typedef struct {
    // The full-width drag rectangle stays stable when the visible bar shrinks.
    NSPoint anchor;
    NSInteger rows;
    BOOL above;
    DockSide side;
} Placement;

static inline CGFloat BarWidth(Placement p) {
    return p.side == Floating ? Width : SideWidth;
}
static inline CGFloat ResultHeight(Placement p) {
    return p.side == Floating ? RowHeight : SideRowHeight;
}
static inline CGFloat HorizontalInset(Placement p) {
    return p.side == DockRight ? Width - SideWidth : 0;
}
static inline NSRect PanelFrame(Placement p, CGFloat h) {
    return NSMakeRect(p.anchor.x + HorizontalInset(p), p.anchor.y - (p.above ? Header : h), BarWidth(p), h);
}

Placement DefaultPlacement(NSRect screen);
Placement PlaceBar(NSRect screen, NSPoint desired, BOOL snap);
NSPoint RelativePosition(NSRect screen, NSPoint anchor);
Placement RestorePosition(NSRect screen, NSPoint fraction, BOOL docked);
