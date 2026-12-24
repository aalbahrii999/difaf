// Loaded into scrcpy only. A horizontal two-finger swipe becomes one touch drag, so the page follows the
// fingers and one swipe turns one page. Vertical scrolling is passed through without sideways drift.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <notify.h>

typedef NS_ENUM(int, Mode) { Idle, Undecided, Vertical, Dragging };
static BOOL follow = YES;        // "flipHorizontal" preference: content follows the fingers
static Mode mode = Idle;
static CGFloat sumX, sumY;       // travel before the direction is known
static NSPoint finger;           // where the simulated finger is, in window points
static __weak NSWindow *target;
enum { Ours = 0x6A1A };           // event number that marks simulated events
static BOOL faking;              // one of them is being delivered
static BOOL pressedInside;       // the real button went down on the phone's picture
static BOOL held;                // the simulated finger is down
static NSPoint fakeScreen;       // where it is, in screen points
static BOOL dropX;               // hide the horizontal part of the event being delivered

static void reload(void) {
    CFStringRef app = CFSTR("app.difaf");
    CFPreferencesAppSynchronize(app);
    Boolean valid = false;
    Boolean v = CFPreferencesGetAppBooleanValue(CFSTR("flipHorizontal"), app, &valid);
    follow = valid ? v : YES;
}

static void sendMouse(NSEventType type, NSPoint p) {
    NSWindow *w = target;
    if (!w) return;
    BOOL up = type == NSEventTypeLeftMouseUp || type == NSEventTypeMouseMoved;
    // Queued like real input, so SDL also does its usual focus tracking.
    [NSApp postEvent:[NSEvent mouseEventWithType:type location:p modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime
                                    windowNumber:w.windowNumber context:nil eventNumber:Ours clickCount:1 pressure:up ? 0 : 1] atStart:NO];
}

static NSPoint pointer(void) {
#ifdef GM_TEST
    NSSize z = target.contentView.bounds.size;
    return NSMakePoint(z.width / 2, z.height / 2);
#else
    return target.mouseLocationOutsideOfEventStream;
#endif
}

static void moveFinger(CGFloat dx) {
    CGFloat width = target.contentView.bounds.size.width;
    finger.x = MIN(MAX(finger.x + dx, 2), width - 2);
    sendMouse(NSEventTypeLeftMouseDragged, finger);
}

static void liftFinger(void) {
    if (mode != Dragging) return;
    sendMouse(NSEventTypeLeftMouseUp, finger);
    if (target) sendMouse(NSEventTypeMouseMoved, pointer());
}

// Returns YES when the event was used here and scrcpy should not see it.
static BOOL handle(NSEvent *e, NSWindow *w) {
    if (e.momentumPhase != NSEventPhaseNone) return mode != Vertical;   // the phone adds its own fling
    if (e.phase == NSEventPhaseNone) return NO;                         // ordinary mouse wheel
    CGFloat dx = follow ? e.scrollingDeltaX : -e.scrollingDeltaX, dy = e.scrollingDeltaY;

    if (e.phase & (NSEventPhaseMayBegin | NSEventPhaseBegan)) {
        liftFinger();
        mode = Undecided;
        sumX = sumY = 0;
        target = w;
    }
    if (e.phase & (NSEventPhaseEnded | NSEventPhaseCancelled)) {
        BOOL used = mode != Vertical;
        liftFinger();
        if (mode != Vertical) mode = Idle;   // stay Vertical so its momentum still scrolls
        return used;
    }
    if (mode == Undecided) {
        sumX += dx;
        sumY += dy;
        if (fabs(sumX) < 5 && fabs(sumY) < 5) return YES;
        NSRect b = target.contentView.bounds;
        NSPoint p = pointer();
        if (fabs(sumX) <= fabs(sumY) || !NSPointInRect(p, b)) { mode = Vertical; return NO; }
        // Leave room to travel, and keep clear of the edges where Android has its own gestures.
        CGFloat w1 = b.size.width;
        p.x = sumX > 0 ? MIN(MAX(p.x, w1 * 0.12), w1 * 0.45) : MAX(MIN(p.x, w1 * 0.88), w1 * 0.55);
        finger = p;
        mode = Dragging;
        sendMouse(NSEventTypeMouseMoved, finger);
        sendMouse(NSEventTypeLeftMouseDown, finger);
        moveFinger(sumX > 0 ? 12 : -12);     // past the tap threshold at once, so it is never a long press
        return YES;
    }
    if (mode == Dragging) { if (dx != 0) moveFinger(dx); return YES; }
    return NO;
}

@implementation NSEvent (Difaf)
- (CGFloat)gm_scrollingDeltaX { return dropX ? 0 : [self gm_scrollingDeltaX]; }
+ (NSPoint)gm_mouseLocation { return faking ? fakeScreen : [self gm_mouseLocation]; }
+ (NSUInteger)gm_pressedMouseButtons { return [self gm_pressedMouseButtons] | (held ? 1 : 0); }
@end

@implementation NSWindow (Difaf)
- (void)gm_sendEvent:(NSEvent *)e {
    if (e.type == NSEventTypeScrollWheel) {
        if (handle(e, self)) return;
        dropX = e.phase != NSEventPhaseNone || e.momentumPhase != NSEventPhaseNone;
        [self gm_sendEvent:e];
        dropX = NO;
        return;
    }
    if (e.type == NSEventTypeLeftMouseDown && e.eventNumber != Ours) pressedInside = NSPointInRect(e.locationInWindow, self.contentView.frame);
    if (pressedInside && (e.type == NSEventTypeLeftMouseDragged || e.type == NSEventTypeLeftMouseUp) && e.eventNumber != Ours) {
        // Dragging out of the window holds at its edge, where the phone app's strip takes files for the Mac.
        NSRect b = NSInsetRect(self.contentView.frame, 6, 6);
        NSPoint p = e.locationInWindow, q = NSMakePoint(MIN(MAX(p.x, NSMinX(b)), NSMaxX(b)), MIN(MAX(p.y, NSMinY(b)), NSMaxY(b)));
        if (!NSPointInRect(p, self.contentView.frame)) {
            fakeScreen = [self convertPointToScreen:q];
            faking = YES;
            [self gm_sendEvent:e];
            faking = NO;
            return;
        }
    }
    BOOL button = e.type == NSEventTypeLeftMouseDown || e.type == NSEventTypeLeftMouseUp;
    if ((button || e.type == NSEventTypeLeftMouseDragged || e.type == NSEventTypeMouseMoved) && e.eventNumber == Ours) {
        // On macOS 26 and later SDL ignores an event's own position and asks for the real pointer's instead.
        fakeScreen = [self convertPointToScreen:e.locationInWindow];
        faking = YES;
        if (e.type == NSEventTypeLeftMouseDown) held = YES;
        [self gm_sendEvent:e];
        if (e.type == NSEventTypeLeftMouseUp) held = NO;
        faking = NO;
        return;
    }
    [self gm_sendEvent:e];
}
@end

static void swap(Class c, SEL a, SEL b) {
    method_exchangeImplementations(class_getInstanceMethod(c, a), class_getInstanceMethod(c, b));
}

static NSString *T(NSString *s) {
    const char *app = getenv("DIFAF_APP");
    return app ? [[NSBundle bundleWithPath:@(app)] localizedStringForKey:s value:nil table:nil] : s;
}

// scrcpy installs a dropped APK at once; ask first.
static BOOL (*dropOriginal)(id, SEL, id<NSDraggingInfo>);
static BOOL dropAsking(id self, SEL cmd, id<NSDraggingInfo> info) {
    NSArray<NSURL *> *urls = [info.draggingPasteboard readObjectsForClasses:@[NSURL.class] options:@{NSPasteboardURLReadingFileURLsOnlyKey: @YES}];
    for (NSURL *u in urls) {
        if ([u.pathExtension caseInsensitiveCompare:@"apk"] != NSOrderedSame) continue;
        NSAlert *a = [NSAlert new];
        a.messageText = T(@"تثبيت هذا التطبيق على الهاتف؟");
        a.informativeText = [NSString stringWithFormat:@"%@\n%@", u.lastPathComponent, T(@"ثبّت التطبيقات من مصادر تثق بها فقط.")];
        [a addButtonWithTitle:T(@"إلغاء")];
        [a addButtonWithTitle:T(@"تثبيت")];
        if ([a runModal] != NSAlertSecondButtonReturn) return NO;
    }
    return dropOriginal(self, cmd, info);
}

#ifdef GM_TEST
// Test build only: replays trackpad swipes through the same path when asked by notification.
static void swipe(CGFloat total) {
    NSWindow *w = nil;
    for (NSWindow *x in NSApp.windows) if (x.visible && x.contentView.bounds.size.height > 300) w = x;
    int steps = 14;
    for (int i = 0; i <= steps + 8; i++) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i * 12 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            CGEventRef c = CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 2, 0, (int)(total / steps));
            BOOL momentum = i > steps;
            CGEventSetIntegerValueField(c, 99, momentum ? 0 : i == 0 ? 1 : i == steps ? 4 : 2);
            CGEventSetIntegerValueField(c, 123, !momentum ? 0 : i == steps + 1 ? 1 : i == steps + 8 ? 3 : 2);
            NSEvent *e = [NSEvent eventWithCGEvent:c];
            [w sendEvent:e];
            if (i == 0 || i == 3 || i == steps) NSLog(@"GMTEST i=%d phase=%lu mode=%d finger=%.0f", i, (unsigned long)e.phase, mode, finger.x);
            CFRelease(c);
        });
    }
}
#endif

__attribute__((constructor)) static void setup(void) {
    reload();
    int token;
    notify_register_dispatch("app.difaf.prefs", &token, dispatch_get_main_queue(), ^(int t) { reload(); });
    swap(NSEvent.class, @selector(scrollingDeltaX), @selector(gm_scrollingDeltaX));
    swap(object_getClass(NSEvent.class), @selector(mouseLocation), @selector(gm_mouseLocation));
    swap(object_getClass(NSEvent.class), @selector(pressedMouseButtons), @selector(gm_pressedMouseButtons));
    swap(NSWindow.class, @selector(sendEvent:), @selector(gm_sendEvent:));
    Method drop = class_getInstanceMethod(objc_getClass("SDL3Window"), @selector(performDragOperation:));
    if (drop) dropOriginal = (void *)method_setImplementation(drop, (IMP)dropAsking);
#ifdef GM_TEST
    int a, b;
    notify_register_dispatch("app.difaf.test.right", &a, dispatch_get_main_queue(), ^(int t) { swipe(170); });
    notify_register_dispatch("app.difaf.test.left", &b, dispatch_get_main_queue(), ^(int t) { swipe(-170); });
#endif
}
