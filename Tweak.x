#import <UIKit/UIKit.h>
#import <Contacts/Contacts.h>
#import <ContactsUI/ContactsUI.h>
#import <PhotosUI/PhotosUI.h>
#import <objc/runtime.h>
#import <rootless.h>

@interface PHAudioCallViewController : UIViewController
- (id)call;
@end

static NSString *cleanPhoneNumber(NSString *raw) {
    if (![raw isKindOfClass:[NSString class]] || raw.length == 0) return nil;
    NSString *digits = [[raw componentsSeparatedByCharactersInSet:[[NSCharacterSet decimalDigitCharacterSet] invertedSet]] componentsJoinedByString:@""];
    if (digits.length >= 7) {
        return [digits substringFromIndex:digits.length - 7];
    }
    return digits;
}

static NSString *storageFolder(void) {
    NSString *folder = ROOT_PATH_NS(@"/var/mobile/Library/Preferences/CallBG_Images");
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:folder]) {
        [fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
    }
    return folder;
}

static UIImage *imageForNumber(NSString *number) {
    NSString *folder = storageFolder();
    NSString *clean = cleanPhoneNumber(number);
    NSFileManager *fm = [NSFileManager defaultManager];
    if (clean.length > 0) {
        NSString *path = [NSString stringWithFormat:@"%@/%@.jpg", folder, clean];
        if ([fm fileExistsAtPath:path]) {
            return [UIImage imageWithContentsOfFile:path];
        }
    }
    NSString *defaultPath = [NSString stringWithFormat:@"%@/default.jpg", folder];
    if ([fm fileExistsAtPath:defaultPath]) {
        return [UIImage imageWithContentsOfFile:defaultPath];
    }
    return nil;
}

static void addPosterGradient(UIView *targetView) {
    if ([targetView viewWithTag:998878]) return;
    UIView *gradContainer = [[UIView alloc] initWithFrame:targetView.bounds];
    gradContainer.tag = 998878;
    gradContainer.userInteractionEnabled = NO;
    gradContainer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    CAGradientLayer *gradient = [CAGradientLayer layer];
    gradient.frame = gradContainer.bounds;
    gradient.colors = @[
        (id)[[UIColor blackColor] colorWithAlphaComponent:0.55].CGColor,
        (id)[[UIColor clearColor] colorWithAlphaComponent:0.0].CGColor,
        (id)[[UIColor clearColor] colorWithAlphaComponent:0.0].CGColor,
        (id)[[UIColor blackColor] colorWithAlphaComponent:0.65].CGColor
    ];
    gradient.locations = @[@0.0, @0.28, @0.65, @1.0];
    [gradContainer.layer addSublayer:gradient];
    [targetView addSubview:gradContainer];
}

static void hideBackgroundBlurViews(UIView *view) {
    for (UIView *sub in view.subviews) {
        if ([sub isKindOfClass:[UIVisualEffectView class]] && sub.bounds.size.height > 300) {
            sub.hidden = YES;
        }
        hideBackgroundBlurViews(sub);
    }
}

%hook PHAudioCallViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    NSString *callerID = nil;
    if ([self respondsToSelector:@selector(call)]) {
        id tuCall = [self call];
        if ([tuCall respondsToSelector:@selector(handle)]) {
            id handle = [tuCall performSelector:@selector(handle)];
            if ([handle respondsToSelector:@selector(value)]) {
                callerID = [handle performSelector:@selector(value)];
            }
        }
    }
    UIImage *bgImage = imageForNumber(callerID);
    UIImageView *existingBg = (UIImageView *)[self.view viewWithTag:998877];
    if (bgImage) {
        hideBackgroundBlurViews(self.view);
        if (!existingBg) {
            existingBg = [[UIImageView alloc] initWithFrame:self.view.bounds];
            existingBg.contentMode = UIViewContentModeScaleAspectFill;
            existingBg.clipsToBounds = YES;
            existingBg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            existingBg.tag = 998877;
            addPosterGradient(existingBg);
            [self.view insertSubview:existingBg atIndex:0];
            self.view.backgroundColor = [UIColor blackColor];
        }
        existingBg.image = bgImage;
    }
}

%end
@interface CallBGPreviewEditorVC : UIViewController <UIScrollViewDelegate>
@property (nonatomic, strong) UIImage *sourceImage;
@property (nonatomic, copy) NSString *contactName;
@property (nonatomic, copy) void (^onSave)(UIImage *croppedImage);
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIImageView *imageView;
@end

@implementation CallBGPreviewEditorVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    
    self.scrollView = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scrollView.delegate = self;
    self.scrollView.minimumZoomScale = 1.0;
    self.scrollView.maximumZoomScale = 5.0;
    self.scrollView.showsHorizontalScrollIndicator = NO;
    self.scrollView.showsVerticalScrollIndicator = NO;
    self.scrollView.bouncesZoom = YES;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:self.scrollView];
    
    self.imageView = [[UIImageView alloc] initWithImage:self.sourceImage];
    [self.scrollView addSubview:self.imageView];
    
    [self setupInitialZoom];
    
    UIView *overlay = [[UIView alloc] initWithFrame:self.view.bounds];
    overlay.userInteractionEnabled = NO;
    addPosterGradient(overlay);
    [self.view addSubview:overlay];
    
    UILabel *subLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 65, self.view.bounds.size.width - 40, 22)];
    subLabel.text = @"входящий вызов...";
    subLabel.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.8];
    subLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    subLabel.textAlignment = NSTextAlignmentCenter;
    [overlay addSubview:subLabel];
    
    UILabel *nameLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, 88, self.view.bounds.size.width - 40, 44)];
    nameLabel.text = self.contactName.length > 0 ? self.contactName : @"Контакт";
    nameLabel.textColor = [UIColor whiteColor];
    nameLabel.font = [UIFont systemFontOfSize:34 weight:UIFontWeightBold];
    nameLabel.textAlignment = NSTextAlignmentCenter;
    nameLabel.adjustsFontSizeToFitWidth = YES;
    [overlay addSubview:nameLabel];
    
    CGFloat btnSize = 68;
    CGFloat bottomY = self.view.bounds.size.height - 135;
    
    UIView *declineMock = [[UIView alloc] initWithFrame:CGRectMake(55, bottomY, btnSize, btnSize)];
    declineMock.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.85];
    declineMock.layer.cornerRadius = btnSize / 2.0;
    [overlay addSubview:declineMock];
    
    UIView *acceptMock = [[UIView alloc] initWithFrame:CGRectMake(self.view.bounds.size.width - 55 - btnSize, bottomY, btnSize, btnSize)];
    acceptMock.backgroundColor = [[UIColor systemGreenColor] colorWithAlphaComponent:0.85];
    acceptMock.layer.cornerRadius = btnSize / 2.0;
    [overlay addSubview:acceptMock];
    
    UILabel *hintLabel = [[UILabel alloc] initWithFrame:CGRectMake(20, self.view.bounds.size.height - 185, self.view.bounds.size.width - 40, 24)];
    hintLabel.text = @"Сведите или разведите пальцы для масштаба";
    hintLabel.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.75];
    hintLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    hintLabel.textAlignment = NSTextAlignmentCenter;
    [overlay addSubview:hintLabel];
    
    UIButton *cancelBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    cancelBtn.frame = CGRectMake(16, 20, 90, 36);
    [cancelBtn setTitle:@"Отмена" forState:UIControlStateNormal];
    [cancelBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    cancelBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    cancelBtn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.45];
    cancelBtn.layer.cornerRadius = 18;
    [cancelBtn addTarget:self action:@selector(cancelTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:cancelBtn];
    
    UIButton *doneBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    doneBtn.frame = CGRectMake(self.view.bounds.size.width - 106, 20, 90, 36);
    [doneBtn setTitle:@"Готово" forState:UIControlStateNormal];
    [doneBtn setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
    doneBtn.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    doneBtn.backgroundColor = [UIColor whiteColor];
    doneBtn.layer.cornerRadius = 18;
    [doneBtn addTarget:self action:@selector(doneTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:doneBtn];
}

- (void)setupInitialZoom {
    CGSize screenSize = self.view.bounds.size;
    CGSize imgSize = self.sourceImage.size;
    if (imgSize.width <= 0 || imgSize.height <= 0) return;
    CGFloat minScale = MAX(screenSize.width / imgSize.width, screenSize.height / imgSize.height);
    self.imageView.frame = CGRectMake(0, 0, imgSize.width, imgSize.height);
    self.scrollView.contentSize = imgSize;
    self.scrollView.minimumZoomScale = minScale;
    self.scrollView.maximumZoomScale = minScale * 4.5;
    self.scrollView.zoomScale = minScale;
    CGFloat offsetX = MAX((self.scrollView.contentSize.width - screenSize.width) * 0.5, 0);
    CGFloat offsetY = MAX((self.scrollView.contentSize.height - screenSize.height) * 0.5, 0);
    self.scrollView.contentOffset = CGPointMake(offsetX, offsetY);
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return self.imageView;
}

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)doneTapped {
    UIGraphicsBeginImageContextWithOptions(self.scrollView.bounds.size, YES, [UIScreen mainScreen].scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextTranslateCTM(ctx, -self.scrollView.contentOffset.x, -self.scrollView.contentOffset.y);
    [self.scrollView.layer renderInContext:ctx];
    UIImage *cropped = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    [self dismissViewControllerAnimated:YES completion:^{
        if (self.onSave && cropped) self.onSave(cropped);
    }];
}

@end
