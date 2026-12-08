#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
int main(void) {
 @autoreleasepool {
  for (NSScreen *screen in NSScreen.screens) {
   CGDirectDisplayID identifier = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
   printf("%u\t%d\t%s\n", identifier, identifier == CGMainDisplayID(), screen.localizedName.UTF8String);
  }
  return NSScreen.screens.count ? 0 : 1;
 }
}
