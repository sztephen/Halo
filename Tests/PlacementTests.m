#import "Placement.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSRect screen = NSMakeRect(-1440, 70, 1440, 900);
        Placement initial = DefaultPlacement(screen);
        assert(!initial.above && initial.rows == 6);
        assert(Width / 2 + initial.anchor.x == NSMidX(screen));
        NSPoint near = NSMakePoint(initial.anchor.x + 12, initial.anchor.y - 12);
        assert(NSEqualPoints(PlaceBar(screen, near, YES).anchor, initial.anchor));
        assert(NSEqualPoints(PlaceBar(screen, near, NO).anchor, near));
        Placement mid = PlaceBar(
            screen, NSMakePoint(NSMidX(screen) - Width / 2 - 13, NSMidY(screen) + Header / 2 + 12), YES);
        assert(mid.anchor.y == NSMidY(screen) + Header / 2 && mid.anchor.x == initial.anchor.x);
        Placement corner = PlaceBar(screen, NSMakePoint(-578 - 7, 70 + Header + 24), YES);
        assert(corner.above && corner.anchor.x == -578 && corner.anchor.y == 70 + Header + 18);
        NSRect smaller = NSMakeRect(0, 0, 1024, 640);
        NSPoint relative = RelativePosition(screen, corner.anchor);
        Placement restored = RestorePosition(smaller, relative, YES);
        assert(restored.anchor.x == 1024 - Width - 18 && restored.anchor.y == Header + 18);
        assert(corner.side == DockRight && restored.side == DockRight);
        assert(NSMaxX(PanelFrame(restored, Header)) == NSMaxX(smaller) - 18);
        assert(BarWidth(restored) == SideWidth);
        Placement left = PlaceBar(screen, NSMakePoint(-1415, 940), YES);
        assert(left.side == DockLeft && !left.above && left.rows == 10);
        assert(NSMinX(PanelFrame(left, Header)) == NSMinX(screen) + 18);
        assert(PlaceBar(screen, NSMakePoint(-1330, 940), YES).side == Floating);
        Placement option = PlaceBar(screen, NSMakePoint(-1500, 940), NO);
        assert(option.side == Floating && BarWidth(option) == Width);
        assert(RestorePosition(screen, RelativePosition(screen, option.anchor), NO).side == Floating);
        int checks = 0;
        for (int h = 420; h <= 1600; h += 37) {
            NSRect f = NSMakeRect(240, -310, 1280, h);
            for (int y = -450; y <= h; y += 9) {
                for (int x = 0; x <= 1600; x += 71) {
                    Placement p = PlaceBar(f, NSMakePoint(x, y), YES);
                    CGFloat height = ResultsY + ResultHeight(p) * p.rows + 10;
                    NSRect panel = PanelFrame(p, height);
                    assert(NSContainsRect(f, panel));
                    assert(p.rows >= 1 && p.rows <= (p.side == Floating ? 6 : 10));
                    if (p.side == DockLeft)
                        assert(NSMinX(panel) == NSMinX(f) + 18);
                    if (p.side == DockRight)
                        assert(NSMaxX(panel) == NSMaxX(f) - 18);
                    NSPoint saved = RelativePosition(f, p.anchor);
                    Placement back = RestorePosition(f, saved, p.side != Floating);
                    assert(NSEqualPoints(back.anchor, p.anchor));
                    assert(back.side == p.side);
                    assert(NSEqualRects(PanelFrame(back, height), panel));
                    checks++;
                }
            }
        }
        printf("Passed center, default, corner, unsnapped, resize, and %d position checks.\n", checks);
    }
}
