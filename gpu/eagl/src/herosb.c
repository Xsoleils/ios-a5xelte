/*
 * libherosb.dylib, in SpringBoard (boot-arg herosb=1, bsd/dev/herolte_gl.c): PosterBoard has no poster providers on this
 * root, so the wallpaper windows stay black. The picture of the drop zone goes into them, and behind the home screen.
 * DROP_DIR wallpaper.off turns it off.
 */
#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <unistd.h>

#define DROP_DIR "/private/var/herolte/"
#define VIEW_TAG 0x48455230

typedef struct { double x, y, w, h; } rect_t;

extern void herodrm_log(const char *format, ...);

static id
nsstring(const char *text)
{
   return ((id (*)(id, SEL, const char *))objc_msgSend)((id)objc_getClass("NSString"),
      sel_registerName("stringWithUTF8String:"), text);
}

static id
send0(id target, const char *selector)
{
   return ((id (*)(id, SEL))objc_msgSend)(target, sel_registerName(selector));
}

static id picture;
static bool gestures_on;
static int status_bar_kept, status_bar_asked, status_bar_replaced;
static unsigned rounds;
static time_t last_wp_mtime;
static off_t last_wp_size;
static int last_wp_off = -1;
static bool picture_dirty;

static void
remove_picture(id window)
{
   id old = ((id (*)(id, SEL, long))objc_msgSend)(window, sel_registerName("viewWithTag:"), VIEW_TAG);
   if (old)
      ((void (*)(id, SEL))objc_msgSend)(old, sel_registerName("removeFromSuperview"));
}

static void
give_picture(id window, bool behind_all, bool force_replace)
{
   id existing = ((id (*)(id, SEL, long))objc_msgSend)(window, sel_registerName("viewWithTag:"), VIEW_TAG);
   if (existing) {
      if (!force_replace)
         return;
      ((void (*)(id, SEL))objc_msgSend)(existing, sel_registerName("removeFromSuperview"));
   }
   id view = ((id (*)(id, SEL, id))objc_msgSend)(send0((id)objc_getClass("UIImageView"), "alloc"),
      sel_registerName("initWithImage:"), picture);
   rect_t bounds = ((rect_t (*)(id, SEL))objc_msgSend)(window, sel_registerName("bounds"));
   ((void (*)(id, SEL, rect_t))objc_msgSend)(view, sel_registerName("setFrame:"), bounds);
   ((void (*)(id, SEL, long))objc_msgSend)(view, sel_registerName("setContentMode:"), 2);          /* aspect fill */
   ((void (*)(id, SEL, unsigned long))objc_msgSend)(view, sel_registerName("setAutoresizingMask:"), 18);
   ((void (*)(id, SEL, long))objc_msgSend)(view, sel_registerName("setTag:"), VIEW_TAG);
   ((void (*)(id, SEL, BOOL))objc_msgSend)(view, sel_registerName("setUserInteractionEnabled:"), NO);
   if (behind_all)
      ((void (*)(id, SEL, id, long))objc_msgSend)(window, sel_registerName("insertSubview:atIndex:"), view, 0);
   else
      ((void (*)(id, SEL, id))objc_msgSend)(window, sel_registerName("addSubview:"), view);
   ((void (*)(id, SEL))objc_msgSend)(view, sel_registerName("release"));
   if (force_replace || rounds <= 6)
      herodrm_log("herosb: picture in %s, %.0f x %.0f", object_getClassName(window), bounds.w, bounds.h);
}

static id
load_wallpaper_image(const char *path)
{
   Class nsdata = objc_getClass("NSData");
   Class uiimg = objc_getClass("UIImage");
   if (!nsdata || !uiimg)
      return nil;
   id data = ((id (*)(id, SEL, id))objc_msgSend)((id)nsdata, sel_registerName("dataWithContentsOfFile:"), nsstring(path));
   if (!data)
      return nil;
   return ((id (*)(id, SEL, id))objc_msgSend)((id)uiimg, sel_registerName("imageWithData:"), data);
}

static void
look_at_windows(void *unused)
{
   (void)unused;
   rounds++;
   Class windows_class = objc_getClass("UIWindow");
   SEL all = sel_registerName("allWindowsIncludingInternalWindows:onlyVisibleWindows:");
   id windows = windows_class && class_respondsToSelector(object_getClass((id)windows_class), all) ?
      ((id (*)(id, SEL, BOOL, BOOL))objc_msgSend)((id)windows_class, all, YES, NO) : nil;
   size_t count = windows ? ((size_t (*)(id, SEL))objc_msgSend)(windows, sel_registerName("count")) : 0;

   int wp_off = (access(DROP_DIR "wallpaper.off", F_OK) == 0);
   if (wp_off) {
      if (last_wp_off != 1) {
         for (size_t i = 0; i < count; i++) {
            id window = ((id (*)(id, SEL, size_t))objc_msgSend)(windows, sel_registerName("objectAtIndex:"), i);
            const char *name = object_getClassName(window);
            if (strstr(name, "Wallpaper") || strcmp(name, "SBHomeScreenWindow") == 0)
               remove_picture(window);
         }
         if (picture) {
            ((void (*)(id, SEL))objc_msgSend)(picture, sel_registerName("release"));
            picture = nil;
         }
         last_wp_off = 1;
         last_wp_mtime = 0;
         last_wp_size = 0;
         picture_dirty = false;
         herodrm_log("herosb: wallpaper hidden (wallpaper.off)");
      }
      dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, look_at_windows);
      return;
   }

   struct stat st;
   bool have_file = (stat(DROP_DIR "wallpaper.png", &st) == 0 && st.st_size > 0);
   bool need_reload = (last_wp_off == 1) ||
      (have_file && (!picture || st.st_mtime != last_wp_mtime || st.st_size != last_wp_size));
   if (need_reload && have_file) {
      id next_pic = load_wallpaper_image(DROP_DIR "wallpaper.png");
      if (next_pic) {
         if (picture)
            ((void (*)(id, SEL))objc_msgSend)(picture, sel_registerName("release"));
         picture = send0(next_pic, "retain");
         if (last_wp_mtime != 0 || last_wp_off == 1)
            herodrm_log("herosb: wallpaper reloaded (%lld bytes, mtime=%lld)",
               (long long)st.st_size, (long long)st.st_mtime);
         last_wp_mtime = st.st_mtime;
         last_wp_size = st.st_size;
         picture_dirty = true;
      }
   }
   last_wp_off = 0;

   if (rounds == 1 || rounds == 6)
      herodrm_log("herosb: round %u, %zu windows, picture %d, gestures %d, status bar hooks %d asked %d replaced %d", rounds, count, picture != nil, gestures_on, status_bar_kept, status_bar_asked, status_bar_replaced);
   for (size_t i = 0; picture && i < count; i++) {
      id window = ((id (*)(id, SEL, size_t))objc_msgSend)(windows, sel_registerName("objectAtIndex:"), i);
      const char *name = object_getClassName(window);
      if (rounds == 6)
         herodrm_log("herosb: window %s", name);
      if (strstr(name, "Wallpaper"))
         give_picture(window, false, picture_dirty);
      else if (strcmp(name, "SBHomeScreenWindow") == 0)
         give_picture(window, true, picture_dirty);
   }
   picture_dirty = false;
   long long delay_s = (rounds < 10) ? 2 : 3;
   dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, delay_s * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, look_at_windows);
}

/*
 * The ADT says "home button" (home-button-type 1): UIKit then has a status bar for this 750x1334 screen, where type 2
 * gets the red rdar:45025538 one. SpringBoard alone is told type 2, which is where the home gestures are decided, as
 * the old home-gesture tweaks did. DROP_DIR gestures.off turns it off.
 */
static long
says_gestures(id self, SEL cmd)
{
   return 2;
}

static BOOL
says_yes(id self, SEL cmd)
{
   return YES;
}

/*
 * ...but told type 2, UIKit in SpringBoard asks each provider class in turn, none takes a 750x1334 screen and it ends on
 * the red rdar:45025538 fallback. Returning the abstract base class _UIStatusBarVisualProvider_Phone crashed SpringBoard;
 * pick a concrete visual provider subclass matching the active framebuffer geometry (and publish it via
 * UIStatusBarVisualProviderClassName in global defaults, as Scion does, so apps also avoid the red fallback strip).
 */
static const char *status_bar_class_name = "_UIStatusBarVisualProvider_LegacyPhone";

static long
sb_boot_arg(const char *args, const char *name)
{
   size_t len = strlen(name);
   for (const char *at = args; (at = strstr(at, name)) != NULL; at += len) {
      if ((at == args || at[-1] == ' ') && at[len] == '=')
         return strtol(at + len + 1, NULL, 0);
   }
   return -1;
}

static void
pick_status_bar_class(void)
{
   char args[1024] = "";
   size_t size = sizeof(args) - 1;
   if (sysctlbyname("kern.bootargs", args, &size, NULL, 0) != 0)
      args[0] = 0;
   long scaled = sb_boot_arg(args, "sweetfb_scale");
   long w = sb_boot_arg(args, "sweetfb_lw");
   long h = sb_boot_arg(args, "sweetfb_lh");
   if (scaled > 0 && w == 828 && h == 1792)
      status_bar_class_name = "_UIStatusBarVisualProvider_Split828";
   else if (scaled > 0 && w == 1242 && h == 2208)
      status_bar_class_name = "_UIStatusBarVisualProvider_Split1242";
   else if (scaled > 0 && w == 1125 && h == 2436)
      status_bar_class_name = "_UIStatusBarVisualProvider_Split1125";
   else
      status_bar_class_name = "_UIStatusBarVisualProvider_LegacyPhone";
}

static Class
concrete_status_bar_class(void)
{
   Class cls = objc_getClass(status_bar_class_name);
   if (!cls)
      cls = objc_getClass("_UIStatusBarVisualProvider_LegacyPhone");
   if (!cls)
      cls = objc_getClass("_UIStatusBarVisualProvider_Split828");
   return cls;
}

static Class
phone_takes_it(id self, SEL cmd, id screen, id info)
{
   status_bar_asked++;
   Class cls = concrete_status_bar_class();
   return cls ? cls : objc_getClass("_UIStatusBarVisualProvider_Fallback");
}

static void (*set_provider_was)(id, SEL, Class);

static void
set_provider(id self, SEL cmd, Class provider)
{
   if (provider == objc_getClass("_UIStatusBarVisualProvider_Fallback")) {
      Class concrete = concrete_status_bar_class();
      if (concrete) {
         status_bar_replaced++;
         provider = concrete;
      }
   }
   set_provider_was(self, cmd, provider);
}

static void
keep_status_bar(void)
{
   pick_status_bar_class();
   CFStringRef key = CFSTR("UIStatusBarVisualProviderClassName");
   CFStringRef val = CFStringCreateWithCString(NULL, status_bar_class_name, kCFStringEncodingUTF8);
   if (val) {
      CFPreferencesSetValue(key, val, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
      CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
      CFRelease(val);
   }
   static const char *const providers[] = { "_UIStatusBarVisualProvider_iOS", "_UIStatusBarVisualProvider_Split",
      "_UIStatusBarVisualProvider_Fallback" };
   SEL pick = sel_registerName("visualProviderSubclassForScreen:visualProviderInfo:");
   for (size_t i = 0; i < sizeof(providers) / sizeof(providers[0]); i++) {
      Class provider = objc_getClass(providers[i]);
      Method method = provider ? class_getClassMethod(provider, pick) : NULL;
      if (method) {
         method_setImplementation(method, (IMP)phone_takes_it);
         status_bar_kept++;
      }
   }
   Class bar = objc_getClass("_UIStatusBar");
   Method setter = bar ? class_getInstanceMethod(bar, sel_registerName("setVisualProviderClass:")) : NULL;
   if (setter) {
      set_provider_was = (void (*)(id, SEL, Class))method_setImplementation(setter, (IMP)set_provider);
      status_bar_kept += 10;
   }
   herodrm_log("herosb: status bar provider set to %s (hooks %d)", status_bar_class_name, status_bar_kept);
}

static void
ask_for_gestures(void)
{
   keep_status_bar();
   Class platform = objc_getClass("BSPlatform");
   Method type = platform ? class_getInstanceMethod(platform, sel_registerName("homeButtonType")) : NULL;
   if (type) {
      method_setImplementation(type, (IMP)says_gestures);
      gestures_on = true;
   }
   Class settings = objc_getClass("SBHomeGestureSettings");
   Method enabled = settings ? class_getInstanceMethod(settings, sel_registerName("isHomeGestureEnabled")) : NULL;
   if (enabled)
      method_setImplementation(enabled, (IMP)says_yes);
}

/*
 * SpringBoard's own frame rate caps (from Scion's inject_sb.c, Galaxy S9). Some of its animations ask for fewer frames
 * than the panel has: the crossfade of the page dots and the search pill after every page's slide is
 * CAFrameRateRangeMake(20, 30, 0), and CoreAnimation gives SpringBoard 30 a second for as long as it runs -- on the S9
 * half of all the refreshes missed while swiping. A range whose most is under 60 gets 60 as its most and preferred.
 * DROP_DIR fps.off leaves them as Apple set them.
 */
typedef struct { float minimum, maximum, preferred; } frame_rate_range_t;
static void (*fluid_set_range_was)(id, SEL, frame_rate_range_t, unsigned);
static void (*animation_set_range_was)(id, SEL, frame_rate_range_t, unsigned);
static unsigned ranges_raised;

static frame_rate_range_t
raise_range(frame_rate_range_t range)
{
   if (range.maximum > 0.0f && range.maximum < 60.0f) {
      range.maximum = 60.0f;
      range.preferred = 60.0f;
      ranges_raised++;
   }
   return range;
}

static void
fluid_set_range(id self, SEL cmd, frame_rate_range_t range, unsigned reason)
{
   fluid_set_range_was(self, cmd, raise_range(range), reason);
}

static void
animation_set_range(id self, SEL cmd, frame_rate_range_t range, unsigned reason)
{
   animation_set_range_was(self, cmd, raise_range(range), reason);
}

static void
raise_frame_rates(void)
{
   SEL set = sel_registerName("setFrameRateRange:highFrameRateReason:");
   Class fluid = objc_getClass("SBFFluidBehaviorSettings"), animation = objc_getClass("SBFAnimationSettings");
   Method m = fluid && !fluid_set_range_was ? class_getInstanceMethod(fluid, set) : NULL;
   if (m)
      fluid_set_range_was = (void (*)(id, SEL, frame_rate_range_t, unsigned))method_setImplementation(m, (IMP)fluid_set_range);
   m = animation && !animation_set_range_was ? class_getInstanceMethod(animation, set) : NULL;
   if (m)
      animation_set_range_was = (void (*)(id, SEL, frame_rate_range_t, unsigned))method_setImplementation(m, (IMP)animation_set_range);
   herodrm_log("herosb: frame rate caps raised to 60: fluid settings %s, animation settings %s",
      fluid_set_range_was ? "yes" : "NO", animation_set_range_was ? "yes" : "NO");
}

/*
 * Daily-use SpringBoard hooks (adapted from Scion's inject_sb.c using runtime method lookup, no DSC offsets):
 * 1) App snapshots saved as JPEG (opaque) or PNG (translucent) instead of ATX/ASTC, avoiding multi-second CPU
 *    ASTC encoding stalls, backgrounding watchdog kills, and CPU ASTC decode in the app switcher.
 *    DROP_DIR snapshots.astc leaves Apple's default format.
 * 2) Lock-screen long-press poster switcher disabled so an accidental long press does not open a stuck black screen.
 *    DROP_DIR poster_switcher.on restores it.
 */
#define SNAPSHOT_FORMAT_PNG  0
#define SNAPSHOT_FORMAT_JPEG 3

static bool snapshot_hooked, poster_hooked;

static long
snapshot_output_format(id self, SEL cmd, id snapshot)
{
   (void)self;
   (void)cmd;
   SEL opaque = sel_registerName("isImageOpaque");
   if (snapshot != nil && class_getInstanceMethod(object_getClass(snapshot), opaque) != NULL &&
       ((BOOL (*)(id, SEL))objc_msgSend)(snapshot, opaque)) {
      return SNAPSHOT_FORMAT_JPEG;
   }
   return SNAPSHOT_FORMAT_PNG;
}

static BOOL
poster_switcher_allowed(id self, SEL cmd, id *explanation)
{
   (void)self;
   (void)cmd;
   if (explanation != NULL)
      *explanation = (id)CFSTR("poster switcher disabled on herolte");
   return NO;
}

static void
install_daily_hooks(void *unused)
{
   (void)unused;
   if (!snapshot_hooked && access(DROP_DIR "snapshots.astc", F_OK) != 0) {
      Class cls = objc_getClass("XBApplicationSnapshotManifestImpl");
      Method m = cls ? class_getClassMethod(cls, sel_registerName("_outputFormatForSnapshot:")) : NULL;
      if (m) {
         method_setImplementation(m, (IMP)snapshot_output_format);
         snapshot_hooked = true;
         herodrm_log("herosb: app snapshots switched to JPEG/PNG (no ASTC stall)");
      }
   }
   if (!poster_hooked && access(DROP_DIR "poster_switcher.on", F_OK) != 0) {
      Class cls = objc_getClass("SBMainDisplayPolicyAggregator");
      Method m = cls ? class_getInstanceMethod(cls, sel_registerName("_allowsCapabilityPosterSwitcherWithExplanation:")) : NULL;
      if (m) {
         method_setImplementation(m, (IMP)poster_switcher_allowed);
         poster_hooked = true;
         herodrm_log("herosb: lock screen poster switcher disabled");
      }
   }
}

static void
report_ranges(void *unused)
{
   herodrm_log("herosb: %u frame rate ranges raised to 60 so far (snapshots=%d poster_off=%d)",
      ranges_raised, snapshot_hooked, poster_hooked);
}

static void
clear_status_bar_override(void)
{
   CFStringRef key = CFSTR("UIStatusBarVisualProviderClassName");
   CFPreferencesSetValue(key, NULL, kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
   CFPreferencesSynchronize(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
}

__attribute__((constructor)) static void
herosb_start(void)
{
   install_daily_hooks(NULL);
   dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, install_daily_hooks);
   dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, install_daily_hooks);
   if (access(DROP_DIR "fps.off", F_OK) != 0) {
      raise_frame_rates();
      dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, 120 * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, report_ranges);
   }
   if (access(DROP_DIR "gestures.off", F_OK) != 0)
      ask_for_gestures();
   else
      clear_status_bar_override();
   dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), NULL, look_at_windows);
}
