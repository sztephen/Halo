// Run in a second process while Halo is running to verify the global registration.
#import <Carbon/Carbon.h>
#import <Cocoa/Cocoa.h>
#import <dlfcn.h>
int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        EventHotKeyRef probe = NULL;
        OSStatus status = RegisterEventHotKey(kVK_Space, cmdKey, (EventHotKeyID){'Test', 1},
                                              GetApplicationEventTarget(), kEventHotKeyExclusive, &probe);
        if (probe)
            UnregisterEventHotKey(probe);
        bool (*enabled)(int) = dlsym(RTLD_DEFAULT, "CGSIsSymbolicHotKeyEnabled");
        printf("Command-Space exclusive registration held: %s. Spotlight shortcut: %s.\n",
               status == eventHotKeyExistsErr ? "yes" : "no",
               enabled ? (enabled(64) ? "on" : "off") : "unknown");
        return status != eventHotKeyExistsErr;
    }
}
