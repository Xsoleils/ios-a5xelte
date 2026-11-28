/*
 * libheroapp.dylib, in every application while it is in the drop zone (bsd/dev/herolte_gl.c). Two things:
 *
 * An application killed by an Objective-C exception (Photos) leaves only "abort" in the log: the exception's name and
 * reason go there first.
 *
 * OpenGL ES exists in backboardd alone. Anywhere else EAGLContext is Darwin's, over a Metal that is not there, with no
 * functions behind it, and CoreImage on it jumps to address 0 (Settings and Messages, from MobileIcons). So no context
 * is given, as on a device that cannot make one.
 */
#include <dlfcn.h>
#include <objc/message.h>
#include <objc/runtime.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#define CRASH_LOG_PATH "/private/var/herolte/last-crashes.log"

extern void herodrm_log(const char *format, ...);
extern void NSSetUncaughtExceptionHandler(void (*handler)(id));
extern const char *getprogname(void);

static const char *
text_of(id object)
{
   id string = object ? ((id (*)(id, SEL))objc_msgSend)(object, sel_registerName("description")) : nil;
   const char *text = string ? ((const char *(*)(id, SEL))objc_msgSend)(string, sel_registerName("UTF8String")) : NULL;
   return text ? text : "(none)";
}

static void
append_crash_log(const char *tag, const char *detail)
{
   struct stat st;
   const char *mode = (stat(CRASH_LOG_PATH, &st) == 0 && st.st_size > 32768) ? "w" : "a";
   FILE *f = fopen(CRASH_LOG_PATH, mode);
   if (!f)
      return;
   time_t now = time(NULL);
   struct tm tm_now;
   char ts[32] = "0000-00-00 00:00:00";
   if (localtime_r(&now, &tm_now))
      strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M:%S", &tm_now);
   const char *prog = getprogname();
   fprintf(f, "[%s] %s(%d) [%s]: %s\n", ts, prog ? prog : "?", (int)getpid(),
      tag ? tag : "crash", detail ? detail : "");
   fclose(f);
   chmod(CRASH_LOG_PATH, 0666);
}

static void
uncaught(id exception)
{
   id name = ((id (*)(id, SEL))objc_msgSend)(exception, sel_registerName("name"));
   id reason = ((id (*)(id, SEL))objc_msgSend)(exception, sel_registerName("reason"));
   const char *n = text_of(name);
   const char *r = text_of(reason);
   char buf[512];
   snprintf(buf, sizeof(buf), "%s: %s", n, r);
   append_crash_log("NSException", buf);
   herodrm_log("%s: uncaught %s: %s", getprogname(), n, r);
}

static id
no_context(id self, SEL command, unsigned long api)
{
   (void)self;
   (void)command;
   (void)api;
   herodrm_log("%s: no EAGLContext given", getprogname());
   return nil;
}

static id
no_shared_context(id self, SEL command, unsigned long api, id sharegroup)
{
   (void)sharegroup;
   return no_context(self, command, api);
}

/*
 * CoreImage's default context is CI::GLContext whatever the system has: it fills a table of OpenGL ES's functions, empty
 * here, and calls glDisable(GL_DEPTH_TEST) through it. Every CIContext is asked for CoreImage's software renderer instead.
 */
static id (*ci_init_original)(id, SEL, id);
static id ci_software_key;

static id
merge_sw_options(id options)
{
   id all = ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSMutableDictionary"), sel_registerName("dictionary"));
   if (options != nil) {
      ((void (*)(id, SEL, id))objc_msgSend)(all, sel_registerName("addEntriesFromDictionary:"), options);
   }
   if (ci_software_key != nil) {
      id yes = ((id (*)(id, SEL, signed char))objc_msgSend)((id)objc_getClass("NSNumber"), sel_registerName("numberWithBool:"), 1);
      ((void (*)(id, SEL, id, id))objc_msgSend)(all, sel_registerName("setObject:forKey:"), yes, ci_software_key);
   }
   return all;
}

static id
ci_init(id self, SEL command, id options)
{
   (void)command;
   return ci_init_original(self, sel_registerName("initWithOptions:"), merge_sw_options(options));
}

static id
ci_init_noopts(id self, SEL command)
{
   (void)command;
   return ci_init_original(self, sel_registerName("initWithOptions:"), merge_sw_options(nil));
}

static id
ci_init_obj(id self, SEL command, id unused_obj)
{
   (void)command;
   (void)unused_obj;
   return ci_init_original(self, sel_registerName("initWithOptions:"), merge_sw_options(nil));
}

static id
ci_init_obj_opts(id self, SEL command, id unused_obj, id options)
{
   (void)command;
   (void)unused_obj;
   return ci_init_original(self, sel_registerName("initWithOptions:"), merge_sw_options(options));
}

static id
ci_ctx_new(id cls, id options)
{
   if (!ci_init_original)
      return nil;
   id inst = ((id (*)(id, SEL))objc_msgSend)(cls, sel_registerName("alloc"));
   inst = ci_init_original(inst, sel_registerName("initWithOptions:"), merge_sw_options(options));
   return inst ? ((id (*)(id, SEL))objc_msgSend)(inst, sel_registerName("autorelease")) : nil;
}

static id ci_ctx(id cls, SEL cmd) { (void)cmd; return ci_ctx_new(cls, nil); }
static id ci_ctx_opts(id cls, SEL cmd, id opts) { (void)cmd; return ci_ctx_new(cls, opts); }
static id ci_ctx_obj(id cls, SEL cmd, id obj) { (void)cmd; (void)obj; return ci_ctx_new(cls, nil); }
static id ci_ctx_obj_opts(id cls, SEL cmd, id obj, id opts) { (void)cmd; (void)obj; return ci_ctx_new(cls, opts); }

/*
 * Photos asserts that its data source has one section, and with no library it has none. Only that failure is let by, as a
 * test of what comes after it; every other goes on to the original, with its text already made.
 */
static void (*assert_original)(id, SEL, SEL, id, id, long, id, ...);

static void
assert_failed(id self, SEL command, SEL method, id object, id file, long line, id format, ...)
{
   va_list arguments;
   va_start(arguments, format);
   id text = ((id (*)(id, SEL, id, va_list))objc_msgSend)(
      ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSString"), sel_registerName("alloc")),
      sel_registerName("initWithFormat:arguments:"), format, arguments);
   va_end(arguments);
   if (strstr(text_of(text), "numberOfSections == 1") != NULL) {
      herodrm_log("%s: assertion let by: %s", getprogname(), text_of(text));
      return;
   }
   append_crash_log("NSAssertion", text_of(text));
   id percent = ((id (*)(id, SEL, const char *))objc_msgSend)((id)objc_getClass("NSString"),
      sel_registerName("stringWithUTF8String:"), "%@");
   assert_original(self, command, method, object, file, line, percent, text);
}

/*
 * PosterBoard's previews of the home screen use CARenderer with a Metal queue, and there is none: drawn into a bitmap
 * instead (as FiiO JM21's libhakios.poster, MIT, by the same way).
 */
typedef struct { double x, y, w, h; } hero_rect;
typedef struct { double w, h; } hero_size;
extern void UIGraphicsBeginImageContextWithOptions(hero_size size, bool opaque, double scale);
extern void *UIGraphicsGetCurrentContext(void);
extern id UIGraphicsGetImageFromCurrentImageContext(void);
extern void UIGraphicsEndImageContext(void);
extern void CGContextTranslateCTM(void *context, double x, double y);

static id
preview_for_view(id self, SEL command, id view)
{
   (void)self;
   (void)command;
   if (view == nil)
      return nil;
   hero_rect bounds = ((hero_rect (*)(id, SEL))objc_msgSend)(view, sel_registerName("bounds"));
   if (bounds.w <= 0 || bounds.h <= 0)
      return nil;
   UIGraphicsBeginImageContextWithOptions((hero_size){ bounds.w, bounds.h }, false, 2.0);
   void *context = UIGraphicsGetCurrentContext();
   if (context != NULL) {
      CGContextTranslateCTM(context, -bounds.x, -bounds.y);
      id layer = ((id (*)(id, SEL))objc_msgSend)(view, sel_registerName("layer"));
      ((void (*)(id, SEL, void *))objc_msgSend)(layer, sel_registerName("renderInContext:"), context);
   }
   id image = UIGraphicsGetImageFromCurrentImageContext();
   UIGraphicsEndImageContext();
   return image;
}

__attribute__((constructor)) static void
install(void)
{
   setenv("CI_USE_SOFTWARE_RENDERER", "1", 1);
   if (strcmp(getprogname(), "PosterBoard") == 0) {
      dlopen("/System/Library/PrivateFrameworks/PosterBoard.framework/PosterBoard", RTLD_LAZY);
      Method preview = class_getInstanceMethod(objc_getClass("PBFHomeScreenPreviewImageBuilder"), sel_registerName("_imageForView:"));
      if (preview != NULL) {
         method_setImplementation(preview, (IMP)preview_for_view);
      }
      herodrm_log("PosterBoard: home preview in a bitmap: %d", preview != NULL);
   }
   NSSetUncaughtExceptionHandler(uncaught);
   dlopen("/System/Library/Frameworks/OpenGLES.framework/OpenGLES", RTLD_LAZY);
   Class context = objc_getClass("EAGLContext");
   if (context != Nil) {
      method_setImplementation(class_getInstanceMethod(context, sel_registerName("initWithAPI:")), (IMP)no_context);
      method_setImplementation(class_getInstanceMethod(context, sel_registerName("initWithAPI:sharegroup:")),
                               (IMP)no_shared_context);
   }
   Method properties = context != Nil ? class_getInstanceMethod(context, sel_registerName("initWithAPI:properties:")) : NULL;
   if (properties != NULL) {
      method_setImplementation(properties, (IMP)no_shared_context);
   }
   void *core_image = dlopen("/System/Library/Frameworks/CoreImage.framework/CoreImage", RTLD_LAZY);
   id *key = core_image ? dlsym(core_image, "kCIContextUseSoftwareRenderer") : NULL;
   Class ci_cls = objc_getClass("CIContext");
   Method init = ci_cls ? class_getInstanceMethod(ci_cls, sel_registerName("initWithOptions:")) : NULL;
   int ci_hooks = 0;
   if (key != NULL && init != NULL) {
      ci_software_key = *key;
      ci_init_original = (id (*)(id, SEL, id))method_setImplementation(init, (IMP)ci_init);
      ci_hooks++;
      Method m;
      if ((m = class_getInstanceMethod(ci_cls, sel_registerName("init")))) {
         method_setImplementation(m, (IMP)ci_init_noopts);
         ci_hooks++;
      }
      if ((m = class_getInstanceMethod(ci_cls, sel_registerName("initWithEAGLContext:")))) {
         method_setImplementation(m, (IMP)ci_init_obj);
         ci_hooks++;
      }
      if ((m = class_getInstanceMethod(ci_cls, sel_registerName("initWithEAGLContext:options:")))) {
         method_setImplementation(m, (IMP)ci_init_obj_opts);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("context")))) {
         method_setImplementation(m, (IMP)ci_ctx);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("contextWithOptions:")))) {
         method_setImplementation(m, (IMP)ci_ctx_opts);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("contextWithEAGLContext:")))) {
         method_setImplementation(m, (IMP)ci_ctx_obj);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("contextWithEAGLContext:options:")))) {
         method_setImplementation(m, (IMP)ci_ctx_obj_opts);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("contextWithMTLDevice:")))) {
         method_setImplementation(m, (IMP)ci_ctx_obj);
         ci_hooks++;
      }
      if ((m = class_getClassMethod(ci_cls, sel_registerName("contextWithMTLDevice:options:")))) {
         method_setImplementation(m, (IMP)ci_ctx_obj_opts);
         ci_hooks++;
      }
   }
   herodrm_log("%s: libheroapp: CoreImage %s (hooks=%d)", getprogname(),
      ci_init_original ? "in software" : "as it was", ci_hooks);
   Method assertion = class_getInstanceMethod(objc_getClass("NSAssertionHandler"),
      sel_registerName("handleFailureInMethod:object:file:lineNumber:description:"));
   if (assertion != NULL) {
      assert_original = (void (*)(id, SEL, SEL, id, id, long, id, ...))method_setImplementation(assertion, (IMP)assert_failed);
   }
}
