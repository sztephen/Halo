#import "Calculator.h"
#import "Placement.h"
#import "Shortcut.h"
#import "Views.h"
#import <QuartzCore/QuartzCore.h>
#import <ServiceManagement/ServiceManagement.h>

static NSScreen *ScreenAt(NSPoint pointer) {
    for (NSScreen *screen in NSScreen.screens)
        if (NSPointInRect(pointer, screen.frame))
            return screen;
    return NSScreen.mainScreen;
}
static NSString *PositionKey(NSScreen *screen) {
    return [@"BarPosition-" stringByAppendingString:[screen.deviceDescription[@"NSScreenNumber"] stringValue]];
}
static Placement SavedPlacement(NSScreen *screen) {
    id saved = [NSUserDefaults.standardUserDefaults objectForKey:PositionKey(screen)];
    // Migrate the original per-screen point without changing a floating bar's height.
    BOOL legacy = [saved isKindOfClass:NSString.class];
    NSString *point = legacy ? saved : saved[@"point"];
    if (!point)
        return DefaultPlacement(screen.visibleFrame);
    return RestorePosition(screen.visibleFrame, NSPointFromString(point),
                           legacy || [saved[@"docked"] boolValue]);
}
static NSImageView *ImageBox(NSRect frame, NSView *container) {
    NSImageView *v = [[NSImageView alloc] initWithFrame:frame];
    v.imageScaling = NSImageScaleProportionallyUpOrDown;
    [container addSubview:v];
    return v;
}

@interface Halo : NSObject <NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate, NSMenuDelegate>
@end
@implementation Halo {
    HaloPanel *_panel;
    Canvas *_canvas, *_list;
    Glass *_background;
    NSTextField *_field, *_message;
    NSImageView *_preview;
    NSView *_divider;
    NSScrollView *_scroll;
    AnswerRow *_answerRow;
    NSString *_mathMessage;
    NSMutableArray<Row *> *_rows;
    NSStatusItem *_status;
    NSMenuItem *_login;
    Shortcut *_shortcut;
    NSArray<Match *> *_apps, *_results, *_recentFiles;
    NSString *_recentQuery;
    BOOL _closing;
    NSInteger _selected;
    BOOL _choosing, _pendingOpen, _waiting;
    NSUInteger _generation;
    dispatch_queue_t _worker;
    dispatch_source_t _termination;
    NSDate *_catalogDate;
    Placement _position;
    DragBar *_bar;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    _worker = dispatch_queue_create("local.halo.search", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    [self buildPanel];
    __weak Halo *weakSelf = self;
    _shortcut = [[Shortcut alloc] initWithAction:^{
        [weakSelf toggle];
    }];
    [self buildMenu];
    signal(SIGTERM, SIG_IGN);
    _termination = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL, SIGTERM, 0, dispatch_get_main_queue());
    dispatch_source_set_event_handler(_termination, ^{
        [NSApp terminate:nil];
    });
    dispatch_resume(_termination);
    _apps = InstalledApps();
    _catalogDate = [NSDate date];
    if (![[NSProcessInfo.processInfo arguments] containsObject:@"--background"])
        [self show];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)visible {
    if (!_panel.visible)
        [self show];
    return YES;
}
- (void)applicationWillTerminate:(NSNotification *)note {
    [_shortcut stop];
}

- (void)buildMenu {
    _status = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSImage *image = [NSImage imageWithSize:NSMakeSize(20, 19)
                                    flipped:NO
                             drawingHandler:^BOOL(NSRect dst) {
                                 [NSColor.blackColor setStroke];
                                 NSAffineTransform *t = [NSAffineTransform transform];
                                 [t translateXBy:10 yBy:9.5];
                                 [t rotateByDegrees:25];
                                 [t concat];
                                 NSBezierPath *oval =
                                     [NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-8.6, -5.2, 17.2, 10.4)];
                                 oval.lineWidth = 2.2;
                                 [oval stroke];
                                 return YES;
                             }];
    image.template = YES;
    _status.button.image = image;
    _status.button.toolTip = @"Halo";
    [_status.button setAccessibilityLabel:@"Halo"];
    NSMenu *menu = [NSMenu new];
    menu.delegate = self;
    NSString *title = [NSString stringWithFormat:@"Show Halo     %@", _shortcut.label ?: @""];
    [menu addItemWithTitle:title action:@selector(show) keyEquivalent:@""].target = self;
    _login = [menu addItemWithTitle:@"Open at Login" action:@selector(toggleLogin:) keyEquivalent:@""];
    _login.target = self;
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Quit Halo" action:@selector(terminate:) keyEquivalent:@"q"].target = NSApp;
    _status.menu = menu;
}
- (void)menuNeedsUpdate:(NSMenu *)menu {
    SMAppServiceStatus state = SMAppService.mainAppService.status;
    _login.state = state == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    _login.title = state == SMAppServiceStatusRequiresApproval ? @"Approve in Login Items…" : @"Open at Login";
}
- (void)toggleLogin:(id)sender {
    SMAppService *service = SMAppService.mainAppService;
    NSError *error = nil;
    if (service.status == SMAppServiceStatusRequiresApproval) {
        [SMAppService openSystemSettingsLoginItems];
        return;
    }
    if (service.status == SMAppServiceStatusEnabled)
        [service unregisterAndReturnError:&error];
    else
        [service registerAndReturnError:&error];
    if (error)
        [[NSAlert alertWithError:error] runModal];
    else if (service.status == SMAppServiceStatusRequiresApproval)
        [SMAppService openSystemSettingsLoginItems];
}

- (void)buildPanel {
    NSRect initial = NSMakeRect(0, 0, Width, Header);
    _panel =
        [[HaloPanel alloc] initWithContentRect:initial
                                     styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                       backing:NSBackingStoreBuffered
                                         defer:NO];
    _panel.title = @"Halo";
    _panel.delegate = self;
    _panel.releasedWhenClosed = NO;
    _panel.opaque = NO;
    _panel.backgroundColor = NSColor.clearColor;
    _panel.hasShadow = YES;
    _panel.movableByWindowBackground = NO;
    _panel.hidesOnDeactivate = NO;
    _panel.level = NSPopUpMenuWindowLevel;
    _panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                                NSWindowCollectionBehaviorFullScreenAuxiliary |
                                NSWindowCollectionBehaviorTransient | NSWindowCollectionBehaviorIgnoresCycle;
    _panel.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    _panel.animationBehavior = NSWindowAnimationBehaviorNone;
    _canvas = [[Canvas alloc] initWithFrame:initial];
    _canvas.wantsLayer = YES;
    _panel.contentView = _canvas;
    _background = [Glass surface:initial];
    [_canvas addSubview:_background];

    _bar = [[DragBar alloc] initWithFrame:initial];
    [_canvas addSubview:_bar];
    __weak Halo *weakSelf = self;
    _bar.moveBar = ^(NSPoint topLeft, NSPoint pointer, BOOL snap, BOOL finished) {
        NSScreen *screen = ScreenAt(pointer);
        Placement placement = PlaceBar(screen.visibleFrame, topLeft, snap);
        [weakSelf moveTo:placement];
        if (finished) {
            NSPoint fraction = RelativePosition(screen.visibleFrame, placement.anchor);
            [NSUserDefaults.standardUserDefaults
                setObject:@{@"point" : NSStringFromPoint(fraction), @"docked" : @(placement.side != Floating)}
                   forKey:PositionKey(screen)];
        }
    };
    _bar.resetBar = ^{
        NSScreen *screen = ScreenAt(NSEvent.mouseLocation);
        [NSUserDefaults.standardUserDefaults removeObjectForKey:PositionKey(screen)];
        [weakSelf moveTo:DefaultPlacement(screen.visibleFrame)];
    };
    NSImageView *lens = ImageBox(NSMakeRect(19, 15, 28, 28), _bar);
    lens.toolTip = @"Drag to move Halo. Double-click to reset its position.";
    lens.image = Symbol(@"magnifyingglass", 23);
    lens.contentTintColor = Ink(.67);
    _field = [[NSTextField alloc] initWithFrame:NSMakeRect(58, 13, 315, 34)];
    _field.bordered = NO;
    _field.drawsBackground = NO;
    _field.focusRingType = NSFocusRingTypeNone;
    _field.font = [NSFont systemFontOfSize:25 weight:NSFontWeightRegular];
    _field.textColor = Ink(.99);
    _field.usesSingleLineMode = YES;
    _field.lineBreakMode = NSLineBreakByClipping;
    _field.delegate = self;
    _field.automaticTextCompletionEnabled = NO;
    [_field setAccessibilityLabel:@"Halo Search"];
    [_bar addSubview:_field];
    _bar.field = _field;
    _preview = ImageBox(NSMakeRect(Width - 53, 11, 36, 36), _bar);
    _divider = [[NSView alloc] initWithFrame:NSMakeRect(20, Header, Width - 40, 1)];
    _divider.wantsLayer = YES;
    _divider.layer.backgroundColor = Ink(.16).CGColor;
    [_canvas addSubview:_divider];

    _rows = [NSMutableArray array];
    _field.placeholderAttributedString = [[NSAttributedString alloc]
        initWithString:@"Halo Search"
            attributes:@{NSForegroundColorAttributeName : Ink(.64), NSFontAttributeName : _field.font}];
    _message = [NSTextField labelWithString:@""];
    _message.frame = NSMakeRect(20, ResultsY + 17, Width - 40, 22);
    _message.font = [NSFont systemFontOfSize:15 weight:NSFontWeightMedium];
    _message.textColor = Ink(.61);
    _message.alignment = NSTextAlignmentCenter;
    [_canvas addSubview:_message];
    _scroll = [[NSScrollView alloc] initWithFrame:NSZeroRect];
    _scroll.drawsBackground = NO;
    _scroll.wantsLayer = YES;
    _scroll.hasVerticalScroller = YES;
    _scroll.autohidesScrollers = YES;
    _scroll.scrollerStyle = NSScrollerStyleOverlay;
    _scroll.verticalScrollElasticity = NSScrollElasticityNone;
    _scroll.verticalLineScroll = RowHeight;
    _list = [Canvas new];
    _scroll.documentView = _list;
    [_canvas addSubview:_scroll];
    _answerRow = [[AnswerRow alloc] initWithFrame:NSZeroRect];
    _answerRow.wantsLayer = YES;
    _answerRow.bordered = NO;
    _answerRow.refusesFirstResponder = YES;
    _answerRow.target = self;
    _answerRow.action = @selector(copyResult:);
    [_canvas addSubview:_answerRow];
}
- (void)toggle {
    if (_panel.visible && !_closing)
        [self dismiss];
    else
        [self show];
}
- (void)moveTo:(Placement)position {
    BOOL rebuild = _position.above != position.above || _position.rows != position.rows;
    BOOL resized = _position.side != position.side;
    _position = position;
    if (resized || (rebuild && _field.stringValue.length)) {
        [self layoutResults];
    } else {
        NSRect target = PanelFrame(_position, NSHeight(_panel.frame));
        if (!NSEqualPoints(target.origin, _panel.frame.origin))
            [_panel setFrameOrigin:target.origin];
    }
}
- (void)applicationDidChangeScreenParameters:(NSNotification *)notification {
    if (_panel.visible && !_closing)
        [self moveTo:SavedPlacement(_panel.screen ?: NSScreen.mainScreen)];
}
- (void)show {
    _position = SavedPlacement(ScreenAt(NSEvent.mouseLocation));
    _field.stringValue = @"";
    _closing = NO;
    _panel.ignoresMouseEvents = NO;
    BOOL animate = !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion;
    _panel.alphaValue = animate ? 0.12 : 1;
    [self refresh];
    [_panel makeKeyAndOrderFront:nil];
    [_panel makeFirstResponder:_field];
    NSTextView *editor = (NSTextView *)_field.currentEditor;
    editor.automaticTextReplacementEnabled = NO;
    editor.automaticQuoteSubstitutionEnabled = NO;
    editor.automaticDashSubstitutionEnabled = NO;
    editor.continuousSpellCheckingEnabled = NO;
    editor.insertionPointColor = NSColor.whiteColor;
    if (animate) {
        [NSAnimationContext
            runAnimationGroup:^(NSAnimationContext *ctx) {
                ctx.duration = .115;
                ctx.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
                self->_panel.animator.alphaValue = 1;
            }
            completionHandler:nil];
    }
    if (_catalogDate.timeIntervalSinceNow < -10) {
        _catalogDate = [NSDate date];
        dispatch_async(_worker, ^{
            NSArray *apps = InstalledApps();
            dispatch_async(dispatch_get_main_queue(), ^{
                self->_apps = apps;
            });
        });
    }
}
- (void)dismiss {
    if (_closing || !_panel.visible)
        return;
    _closing = YES;
    _pendingOpen = NO;
    NSUInteger token = ++_generation;
    _panel.ignoresMouseEvents = YES;
    void (^finish)(void) = ^{
        if (token != self->_generation)
            return;
        [self->_panel orderOut:nil];
        self->_field.stringValue = @"";
        self->_results = nil;
        self->_recentFiles = nil;
        self->_recentQuery = nil;
        for (Row *row in self->_rows) {
            row.hidden = YES;
            row.match = nil;
        }
        self->_preview.image = nil;
        self->_answerRow.answer = nil;
        self->_panel.answer = nil;
        self->_mathMessage = nil;
        self->_message.stringValue = @"";
        self->_closing = NO;
    };
    if (NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) {
        finish();
        return;
    }
    [NSAnimationContext
        runAnimationGroup:^(NSAnimationContext *ctx) {
            ctx.duration = .075;
            self->_panel.animator.alphaValue = 0;
        }
        completionHandler:finish];
}
- (void)windowDidResignKey:(NSNotification *)note {
    [self dismiss];
}
- (void)controlTextDidChange:(NSNotification *)note {
    [self refresh];
}
- (void)refresh {
    if (_closing)
        return;
    NSUInteger token = ++_generation;
    _pendingOpen = NO;
    _choosing = NO;
    _selected = 0;
    NSString *q =
        [_field.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *message = nil;
    _panel.answer = HaloCalculate(q, &message);
    _mathMessage = message;
    _answerRow.answer = _panel.answer;
    if (_panel.answer || _mathMessage) {
        _waiting = NO;
        _recentFiles = nil;
        _recentQuery = nil;
        _results = @[];
        [self layoutResults];
        return;
    }
    _waiting = q.length > 0;
    // Reuse file hits while narrowing a query instead of flashing an empty list.
    if (!_recentQuery || ![q hasPrefix:_recentQuery]) {
        _recentFiles = nil;
        _recentQuery = nil;
    }
    NSArray *candidates = _recentFiles.count ? [_apps arrayByAddingObjectsFromArray:_recentFiles] : _apps;
    _results = _waiting ? Rank(candidates, q) : @[];
    [self layoutResults];
    if (!_waiting)
        return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (q.length == 1 ? 65 : 26) * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{
                       if (token != self->_generation)
                           return;
                       NSArray *apps = self->_apps;
                       dispatch_async(self->_worker, ^{
                           NSArray *extra = FindFiles(q);
                           NSArray *ranked = Rank([apps arrayByAddingObjectsFromArray:extra], q);
                           dispatch_async(dispatch_get_main_queue(), ^{
                               if (token != self->_generation)
                                   return;
                               self->_waiting = NO;
                               self->_recentQuery = q;
                               self->_recentFiles = ranked;
                               if (ranked.count && [self->_results isEqualToArray:ranked])
                                   return;
                               NSString *keep = self->_choosing && self->_results.count
                                                    ? self->_results[self->_selected].path
                                                    : nil;
                               self->_results = ranked;
                               self->_selected = 0;
                               if (keep)
                                   for (Match *m in ranked)
                                       if ([m.path isEqual:keep]) {
                                           self->_selected = [ranked indexOfObjectIdenticalTo:m];
                                           break;
                                       }
                               [self layoutResults];
                               if (self->_pendingOpen)
                                   [self openSelected:NO];
                           });
                       });
                   });
}
- (void)layoutResults {
    BOOL expanded = _field.stringValue.length > 0;
    NSView *appearing = nil;
    if (_scroll.hidden && _results.count)
        appearing = _scroll;
    else if (_answerRow.hidden && _panel.answer)
        appearing = _answerRow;
    NSInteger n = _results.count;
    CGFloat width = BarWidth(_position), rowHeight = ResultHeight(_position);
    _bar.horizontalInset = HorizontalInset(_position);
    _preview.frame = NSMakeRect(width - 53, 11, 36, 36);
    _scroll.verticalLineScroll = rowHeight;
    CGFloat listHeight = MIN(_position.rows, MAX(1, n)) * rowHeight;
    CGFloat h = expanded ? ResultsY + listHeight + 10 : Header;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    NSRect frame = PanelFrame(_position, h);
    if (!NSEqualRects(frame, _panel.frame))
        [_panel setFrame:frame display:NO];
    _background.frame = NSMakeRect(0, 0, width, h);
    _field.frame = NSMakeRect(58, 13, (n || _panel.answer) ? width - 122 : width - 80, 34);
    CGFloat listY = _position.above ? 10 : ResultsY;
    _bar.frame = NSMakeRect(0, _position.above ? h - Header : 0, width, Header);
    _divider.frame = NSMakeRect(20, _position.above ? h - Header - 1 : Header, width - 40, 1);
    _message.frame = NSMakeRect(20, listY + (rowHeight - 22) / 2, width - 40, 22);
    _divider.hidden = !expanded;
    _answerRow.hidden = !_panel.answer;
    _answerRow.frame = NSMakeRect(9, listY, width - 18, rowHeight);
    _message.hidden = !expanded || n || _panel.answer;
    _message.stringValue = _mathMessage ?: (_waiting ? @"Searching…" : @"No matches found");
    _scroll.hidden = !n;
    _scroll.frame = NSMakeRect(9, listY, width - 18, listHeight);
    _list.frame = NSMakeRect(0, 0, _scroll.contentSize.width, n * rowHeight);
    while (_rows.count < (NSUInteger)n) {
        Row *row = [[Row alloc] initWithFrame:NSZeroRect];
        row.tag = _rows.count;
        row.bordered = NO;
        row.refusesFirstResponder = YES;
        row.target = self;
        row.action = @selector(clickRow:);
        [_list addSubview:row];
        [_rows addObject:row];
    }
    for (Row *row in _rows) {
        row.hidden = row.tag >= n;
        if (!row.hidden) {
            row.frame = NSMakeRect(0, row.tag * rowHeight, _list.frame.size.width, rowHeight);
            row.compact = _position.side != Floating;
            row.match = _results[row.tag];
        }
    }
    if (!_choosing)
        [_list scrollPoint:NSZeroPoint];
    [self showSelection];
    [CATransaction commit];
    [_panel invalidateShadow];
    if (appearing && !NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) {
        CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
        fade.fromValue = @.25;
        fade.toValue = @1;
        CABasicAnimation *lift = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
        lift.fromValue = _position.above ? @(-4) : @4;
        lift.toValue = @0;
        CAAnimationGroup *appear = [CAAnimationGroup animation];
        appear.animations = @[ fade, lift ];
        appear.duration = .105;
        appear.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
        [appearing.layer addAnimation:appear forKey:@"results"];
    }
}
- (void)showSelection {
    for (Row *row in _rows)
        row.chosen = row.tag == _selected;
    _preview.hidden = !_results.count && !_panel.answer;
    if (_panel.answer) {
        _preview.image = IconFor([Match at:@"/System/Applications/Calculator.app" kind:Apps]);
    } else if (_results.count) {
        [_list scrollRectToVisible:_rows[_selected].frame];
        _preview.image = IconFor(_results[_selected]);
    }
}
- (void)copyResult:(id)sender {
    if (!_panel.answer || _closing)
        return;
    [_panel copyAnswer];
    [self dismiss];
}
- (void)clickRow:(Row *)sender {
    _selected = sender.tag;
    [self openSelected:(NSEvent.modifierFlags & NSEventModifierFlagCommand) != 0];
}
- (void)openSelected:(BOOL)reveal {
    if (_closing)
        return;
    if (_panel.answer) {
        [self copyResult:nil];
        return;
    }
    if (!_results.count || (NSUInteger)_selected >= _results.count) {
        _pendingOpen = _waiting && !reveal;
        if (!_waiting)
            NSBeep();
        return;
    }
    Match *selected = _results[_selected];
    NSURL *url = selected.openURL;
    [self dismiss];
    if (reveal && selected.kind != SettingsPane)
        [NSWorkspace.sharedWorkspace activateFileViewerSelectingURLs:@[ url ]];
    else if (![NSWorkspace.sharedWorkspace openURL:url]) {
        NSAlert *alert = [NSAlert new];
        alert.messageText = @"Halo couldn’t open this item";
        alert.informativeText = selected.kind == SettingsPane ? selected.name : selected.path;
        [alert runModal];
    }
}
- (BOOL)control:(NSControl *)control textView:(NSTextView *)editor doCommandBySelector:(SEL)cmd {
    if (cmd == @selector(cancelOperation:)) {
        [self dismiss];
        return YES;
    }
    if (cmd == @selector(insertNewline:) || cmd == @selector(insertNewlineIgnoringFieldEditor:)) {
        [self openSelected:(NSApp.currentEvent.modifierFlags & NSEventModifierFlagCommand) != 0];
        return YES;
    }
    if (cmd == @selector(moveDown:) || cmd == @selector(moveUp:)) {
        if (_results.count) {
            NSInteger n = _results.count;
            _selected = (_selected + n + (cmd == @selector(moveDown:) ? 1 : -1)) % n;
            _choosing = YES;
            [self showSelection];
        }
        return YES;
    }
    if (cmd == @selector(insertTab:) || cmd == @selector(insertBacktab:)) {
        return [self control:control
                       textView:editor
            doCommandBySelector:cmd == @selector(insertTab:) ? @selector(moveDown:) : @selector(moveUp:)];
    }
    return NO;
}
@end

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        Halo *delegate = [Halo new];
        NSApp.delegate = delegate;
        [NSApp run];
        (void)delegate;
    }
    return 0;
}
