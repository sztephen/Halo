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
