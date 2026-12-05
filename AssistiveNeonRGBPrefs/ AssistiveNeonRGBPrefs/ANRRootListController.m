#import "ANRRootListController.h"
#import <notify.h>

@implementation ANRRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)applyChanges {
    notify_post("com.dev.assistiveneonrgb/reload");
}

@end
