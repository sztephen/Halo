#import "Shortcut.h"
#import <Carbon/Carbon.h>
#import <dlfcn.h>

// A session-only override. Don't write to the user's symbolic hotkey defaults.
// Look up these optional WindowServer functions dynamically for OS compatibility.
typedef bool (*IsEnabled)(int);
typedef int (*ReadKey)(int, UniChar *, unsigned short *, uint32_t *);
typedef int (*EnableKey)(int, bool);
static const int SpotlightSearch = 64;

@interface Shortcut ()
@property(nonatomic, copy) void (^action)(void);
@end
static OSStatus ShortcutPressed(EventHandlerCallRef handler, EventRef event, void *context) {
    EventHotKeyID key;
    if (GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof(key), NULL, &key) !=
            noErr ||
        key.signature != 'Halo')
        return eventNotHandledErr;
    Shortcut *shortcut = (__bridge Shortcut *)context;
    shortcut.action();
    return noErr;
}
@implementation Shortcut {
    EventHandlerRef _handler;
    EventHotKeyRef _hotKey;
    EnableKey _enable;
    BOOL _restore;
}
- (instancetype)initWithAction:(void (^)(void))action {
    if (!(self = [super init]))
        return nil;
    self.action = action;
    EventTypeSpec press = {kEventClassKeyboard, kEventHotKeyPressed};
    if (InstallApplicationEventHandler(ShortcutPressed, 1, &press, (__bridge void *)self, &_handler) != noErr)
        return self;

    ReadKey readKey = (ReadKey)dlsym(RTLD_DEFAULT, "CGSGetSymbolicHotKeyValue");
    IsEnabled enabled = (IsEnabled)dlsym(RTLD_DEFAULT, "CGSIsSymbolicHotKeyEnabled");
    _enable = (EnableKey)dlsym(RTLD_DEFAULT, "CGSSetSymbolicHotKeyEnabled");
    UniChar character = 0;
    unsigned short code = 0;
    uint32_t flags = 0;
    if (readKey && enabled && _enable && enabled(SpotlightSearch) &&
        !readKey(SpotlightSearch, &character, &code, &flags) && code == kVK_Space &&
        flags == NSEventModifierFlagCommand) {
        _enable(SpotlightSearch, false);
        _restore = !enabled(SpotlightSearch);
    }
    EventHotKeyID hotID = {'Halo', 1};
    if (RegisterEventHotKey(kVK_Space, cmdKey, hotID, GetApplicationEventTarget(), kEventHotKeyExclusive,
                            &_hotKey) == noErr) {
        _label = @"⌘Space";
    } else {
        [self restore];
        if (RegisterEventHotKey(kVK_Space, controlKey | optionKey, hotID, GetApplicationEventTarget(), 0,
                                &_hotKey) == noErr)
            _label = @"⌃⌥Space";
    }
    return self;
}
- (void)restore {
    if (_restore)
        _enable(SpotlightSearch, true);
    _restore = NO;
}
- (void)stop {
    if (_hotKey) {
        UnregisterEventHotKey(_hotKey);
        _hotKey = NULL;
    }
    if (_handler) {
        RemoveEventHandler(_handler);
        _handler = NULL;
    }
    [self restore];
}
- (void)dealloc {
    [self stop];
}
@end
