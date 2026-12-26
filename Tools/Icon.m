// Run with ./build.sh icon to regenerate the application icon.
#import <Cocoa/Cocoa.h>

static NSColor *rgb(unsigned c) {
    return [NSColor colorWithSRGBRed:((c >> 16) & 255) / 255.0
                               green:((c >> 8) & 255) / 255.0
                                blue:(c & 255) / 255.0
                               alpha:1];
}
static void drawIcon(void) {
    NSBezierPath *base = [NSBezierPath bezierPathWithRoundedRect:NSMakeRect(100, 100, 824, 824)
                                                         xRadius:185
                                                         yRadius:185];
    [NSGraphicsContext saveGraphicsState];
    NSShadow *shadow = [NSShadow new];
    shadow.shadowColor = [NSColor colorWithWhite:0 alpha:.44];
    shadow.shadowBlurRadius = 22;
    shadow.shadowOffset = NSMakeSize(0, -14);
    [shadow set];
    [rgb(0x14151d) setFill];
    [base fill];
    [NSGraphicsContext restoreGraphicsState];
    [base addClip];
    [[[NSGradient alloc] initWithColors:@[ rgb(0x485068), rgb(0x212431), rgb(0x10121e) ]] drawInBezierPath:base
                                                                                                     angle:280];
    [rgb(0x626677) setStroke];
    base.lineWidth = 8;
    [base stroke];
    NSAffineTransform *transform = [NSAffineTransform transform];
    [transform translateXBy:512 yBy:512];
    [transform rotateByDegrees:25];
    [transform concat];
    NSBezierPath *ring = [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-334, -196, 668, 392)];
    [ring appendBezierPathWithOvalInRect:NSMakeRect(-267, -136, 534, 272)];
    ring.windingRule = NSEvenOddWindingRule;
    [NSGraphicsContext saveGraphicsState];
    shadow.shadowColor = [rgb(0x85aaff) colorWithAlphaComponent:.9];
    shadow.shadowOffset = NSZeroSize;
    shadow.shadowBlurRadius = 68;
    [shadow set];
    [rgb(0xffffff) setFill];
    [ring fill];
    [NSGraphicsContext restoreGraphicsState];
    [[[NSGradient alloc]
        initWithColors:@[ rgb(0x8ba1ff), rgb(0xfbfaff), rgb(0xbdedff), rgb(0xffffff), rgb(0xa8a4ff) ]]
        drawInBezierPath:ring
                   angle:140];
    [rgb(0xffffff) setStroke];
    ring.lineWidth = 4;
    [ring stroke];
}
int main(void) {
    @autoreleasepool {
        for (int size = 16; size <= 512; size *= 2)
            for (int scale = 1; scale <= 2; scale++) {
                if (size == 64)
                    continue;
                int px = size * scale;
                NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                                pixelsWide:px
                                                                                pixelsHigh:px
                                                                             bitsPerSample:8
                                                                           samplesPerPixel:4
                                                                                  hasAlpha:YES
                                                                                  isPlanar:NO
                                                                            colorSpaceName:NSDeviceRGBColorSpace
                                                                               bytesPerRow:0
                                                                              bitsPerPixel:0];
                NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
                NSAffineTransform *t = [NSAffineTransform transform];
                [t scaleBy:px / 1024.0];
                [t concat];
                drawIcon();
                NSGraphicsContext.currentContext = nil;
                NSString *file = [NSString stringWithFormat:@".build/Halo.iconset/icon_%dx%d%@.png", size, size,
                                                            scale == 1 ? @"" : @"@2x"];
                [[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:file
                                                                                        atomically:YES];
            }
    }
}
