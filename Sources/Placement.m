#import "Placement.h"

// Keep an inset from the Dock and menu bar. Tiny displays may need all the room.
static NSRect Travel(NSRect screen) {
    CGFloat x = MIN(18, MAX(0, (NSWidth(screen) - Width) / 2));
    CGFloat y = MIN(18, MAX(0, (NSHeight(screen) - Header) / 2));
    return NSMakeRect(NSMinX(screen) + x, NSMinY(screen) + y + Header, MAX(0, NSWidth(screen) - Width - 2 * x),
                      MAX(0, NSHeight(screen) - Header - 2 * y));
}

static CGFloat DefaultTop(NSRect screen) {
    CGFloat rows = MAX(1, MIN(6, floor((NSHeight(screen) - ResultsY - 50) / RowHeight)));
    return round(
        MAX(NSMinY(screen) + ResultsY + rows * RowHeight + 28, NSMaxY(screen) - NSHeight(screen) * .28));
}

static CGFloat Magnet(CGFloat value, CGFloat low, CGFloat high, BOOL snap) {
    if (snap) {
        CGFloat mid = (low + high) / 2;
        if (fabs(value - mid) <= 16)
            return mid;
        if (value <= low + 16)
            return low;
        if (value >= high - 16)
            return high;
    }
    return MIN(high, MAX(low, value));
}

static Placement Resolve(NSRect screen, NSPoint desired, BOOL snap, BOOL dock) {
    NSRect travel = Travel(screen);
    CGFloat x = Magnet(desired.x, NSMinX(travel), NSMaxX(travel), snap);
    CGFloat y = Magnet(desired.y, NSMinY(travel), NSMaxY(travel), snap);
    if (snap && y == desired.y && fabs(y - DefaultTop(screen)) <= 16 && fabs(y - NSMidY(travel)) > 16 &&
        DefaultTop(screen) < NSMaxY(travel) - 16)
        y = DefaultTop(screen);
    DockSide side = Floating;
    if (dock && NSWidth(travel) > 0) {
        if (x == NSMinX(travel))
            side = DockLeft;
        else if (x == NSMaxX(travel))
            side = DockRight;
    }
    NSPoint anchor = NSMakePoint(round(x), round(y));
    // Expand away from the nearer edge, without moving the field under the pointer.
    CGFloat below = anchor.y - NSMinY(screen);
    CGFloat above = NSMaxY(screen) - anchor.y + Header;
    BOOL upwards = above > below + 1;
    CGFloat room = (upwards ? above : below) - ResultsY - 10 - 12;
    Placement result = {anchor, 0, upwards, side};
    result.rows = MAX(1, MIN(side == Floating ? 6 : 10, floor(room / ResultHeight(result))));
    return result;
}

Placement PlaceBar(NSRect screen, NSPoint desired, BOOL snap) {
    return Resolve(screen, desired, snap, snap);
}

Placement DefaultPlacement(NSRect screen) {
    return PlaceBar(screen, NSMakePoint(NSMidX(screen) - Width / 2, DefaultTop(screen)), NO);
}

NSPoint RelativePosition(NSRect screen, NSPoint anchor) {
    NSRect t = Travel(screen);
    return NSMakePoint(NSWidth(t) ? (anchor.x - NSMinX(t)) / NSWidth(t) : .5,
                       NSHeight(t) ? (anchor.y - NSMinY(t)) / NSHeight(t) : .5);
}

Placement RestorePosition(NSRect screen, NSPoint fraction, BOOL docked) {
    NSRect t = Travel(screen);
    return Resolve(screen,
                   NSMakePoint(NSMinX(t) + fraction.x * NSWidth(t), NSMinY(t) + fraction.y * NSHeight(t)), NO,
                   docked);
}
