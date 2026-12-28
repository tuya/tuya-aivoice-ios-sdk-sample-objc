//
//  AINoteDetailViewController.m
//  tuya-aivoice-ios-sdk-sample-objc
//
//  High-fidelity Native AI Note Detail page matching the latest mini-app UI:
//  - Floating capsule audio player in nav bar (download / play / seek waveform)
//  - Underline tabs (转写 / 总结 / 思维导图)
//  - Clean JSON -> rich text/markdown/segment parsing (never shows raw JSON)
//  - AI document empty state with primary "生成" button
//  - 3-step Generate & More Templates bottom sheet flow
//  - Grouped "更多" bottom sheet (分享 / 内容管理 / 删除)
//

#import "AINoteDetailViewController.h"
#import "AINoteTheme.h"
#import "AINativeSelectionPopup.h"
#import "AINoteGenerateSheetViewController.h"
#import "AINoteMoreSheetViewController.h"
#import <AVFoundation/AVFoundation.h>
#import <TUniAudioDetectManager/ThingAudioDetectManagerNative.h>
#import <TUniAudioDetectManager/ThingAudioNoteManager.h>
#import <TUniAudioDetectManager/ThingAudioShareManager.h>
#import <TUniAudioDetectManager/ThingAudioConfigurationManager.h>
#import <TUniAudioDetectManager/ThingAudioCloudSyncManager.h>

typedef NS_ENUM(NSInteger, AINoteDetailTab) {
    AINoteDetailTabTranscript = 0,
    AINoteDetailTabSummary = 1,
    AINoteDetailTabMindMap = 2,
};

#pragma mark - Parsed Models

@interface AINoteChapterItem : NSObject
@property (nonatomic, assign) long long startMs;
@property (nonatomic, copy) NSString *title;
@end

@implementation AINoteChapterItem
@end

@interface AINoteParsedSegment : NSObject
@property (nonatomic, assign) NSInteger index;
@property (nonatomic, assign) NSInteger speakerIndex;
@property (nonatomic, copy) NSString *speakerLabel;
@property (nonatomic, assign) long long startMs;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy, nullable) NSString *translation;
@end

@implementation AINoteParsedSegment
@end

#pragma mark - AI Empty State Illustration View (matches Screenshot 1)

@interface AINoteAIEmptyView : UIView
@property (nonatomic, strong) UILabel *messageLabel;
@property (nonatomic, strong) UIButton *generateButton;
@property (nonatomic, copy, nullable) void (^onGenerateTap)(void);
@end

@implementation AINoteAIEmptyView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        // Soft AI document card graphic
        UIView *artBox = [[UIView alloc] init];
        artBox.translatesAutoresizingMaskIntoConstraints = NO;

        // Decorative pastel dots
        NSArray<NSArray<NSNumber *> *> *dots = @[
            @[@18, @36, @7, @0.35],
            @[@26, @82, @5, @0.22],
            @[@124, @28, @6, @0.25],
            @[@130, @68, @8, @0.32],
            @[@116, @102, @5, @0.55],
            @[@28, @116, @4, @0.28],
        ];
        UIColor *dotBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
        for (NSArray<NSNumber *> *d in dots) {
            UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(d[0].doubleValue, d[1].doubleValue, d[2].doubleValue, d[2].doubleValue)];
            dot.backgroundColor = [dotBlue colorWithAlphaComponent:d[3].doubleValue];
            dot.layer.cornerRadius = d[2].doubleValue / 2.0;
            [artBox addSubview:dot];
        }

        // Scroll sheet card
        UIView *docCard = [[UIView alloc] initWithFrame:CGRectMake(36, 18, 78, 96)];
        docCard.backgroundColor = UIColor.whiteColor;
        docCard.layer.cornerRadius = 10;
        docCard.layer.borderWidth = 0.6;
        docCard.layer.borderColor = [UIColor colorWithRed:0xEA/255.0 green:0xEE/255.0 blue:0xF5/255.0 alpha:1.0].CGColor;
        docCard.layer.shadowColor = UIColor.blackColor.CGColor;
        docCard.layer.shadowOpacity = 0.08;
        docCard.layer.shadowOffset = CGSizeMake(0, 8);
        docCard.layer.shadowRadius = 14;
        [artBox addSubview:docCard];

        // Rolled bottom edge hint
        UIView *curlBar = [[UIView alloc] initWithFrame:CGRectMake(28, 102, 74, 14)];
        curlBar.backgroundColor = [UIColor colorWithRed:0xF0/255.0 green:0xF2/255.0 blue:0xF6/255.0 alpha:1.0];
        curlBar.layer.cornerRadius = 7;
        curlBar.layer.borderWidth = 0.5;
        curlBar.layer.borderColor = [UIColor colorWithRed:0xE1/255.0 green:0xE5/255.0 blue:0xEC/255.0 alpha:1.0].CGColor;
        [artBox addSubview:curlBar];

        // Blue "AI" badge circle
        UILabel *aiBadge = [[UILabel alloc] initWithFrame:CGRectMake(12, 14, 28, 28)];
        aiBadge.text = @"AI";
        aiBadge.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
        aiBadge.textColor = UIColor.whiteColor;
        aiBadge.textAlignment = NSTextAlignmentCenter;
        aiBadge.backgroundColor = dotBlue;
        aiBadge.layer.cornerRadius = 14;
        aiBadge.layer.masksToBounds = YES;
        [docCard addSubview:aiBadge];

        // Faux text lines inside doc
        NSArray<NSNumber *> *widths = @[@44, @50, @32];
        for (NSUInteger i = 0; i < widths.count; i++) {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(12, 52 + i * 11, widths[i].doubleValue, 5)];
            line.backgroundColor = [UIColor colorWithRed:0xE5/255.0 green:0xE9/255.0 blue:0xF0/255.0 alpha:1.0];
            line.layer.cornerRadius = 2.5;
            [docCard addSubview:line];
        }

        _messageLabel = [[UILabel alloc] init];
        _messageLabel.text = @"将转写内容生成总结";
        _messageLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        _messageLabel.textColor = [UIColor colorWithRed:0x5B/255.0 green:0x64/255.0 blue:0x72/255.0 alpha:1.0];
        _messageLabel.textAlignment = NSTextAlignmentCenter;
        _messageLabel.translatesAutoresizingMaskIntoConstraints = NO;

        _generateButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _generateButton.backgroundColor = dotBlue;
        _generateButton.layer.cornerRadius = 26;
        [_generateButton setTitle:@"生成" forState:UIControlStateNormal];
        [_generateButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        _generateButton.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [_generateButton addTarget:self action:@selector(handleTapGenerate) forControlEvents:UIControlEventTouchUpInside];
        _generateButton.translatesAutoresizingMaskIntoConstraints = NO;

        [self addSubview:artBox];
        [self addSubview:_messageLabel];
        [self addSubview:_generateButton];

        [NSLayoutConstraint activateConstraints:@[
            [artBox.topAnchor constraintEqualToAnchor:self.topAnchor constant:24],
            [artBox.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [artBox.widthAnchor constraintEqualToConstant:150],
            [artBox.heightAnchor constraintEqualToConstant:130],

            [_messageLabel.topAnchor constraintEqualToAnchor:artBox.bottomAnchor constant:16],
            [_messageLabel.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],

            [_generateButton.topAnchor constraintEqualToAnchor:_messageLabel.bottomAnchor constant:26],
            [_generateButton.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [_generateButton.widthAnchor constraintEqualToConstant:216],
            [_generateButton.heightAnchor constraintEqualToConstant:52],
            [_generateButton.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-24],
        ]];
    }
    return self;
}

- (void)handleTapGenerate {
    if (self.onGenerateTap) {
        self.onGenerateTap();
    }
}

@end

#pragma mark - Nav Capsule Waveform View

@interface AINoteCapsuleWaveformView : UIControl
@property (nonatomic, copy) NSArray<NSNumber *> *bars;
@property (nonatomic, assign) CGFloat progress;
@property (nonatomic, copy, nullable) void (^onSeek)(CGFloat ratio);
@end

@implementation AINoteCapsuleWaveformView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        _bars = @[@0.22, @0.38, @0.55, @0.32, @0.72, @0.48, @0.85, @0.60, @0.35, @0.78,
                  @0.52, @0.40, @0.90, @0.66, @0.42, @0.74, @0.50, @0.30, @0.64, @0.45,
                  @0.82, @0.58, @0.36, @0.68, @0.46, @0.28, @0.54, @0.40, @0.24, @0.32];
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (void)setBars:(NSArray<NSNumber *> *)bars {
    if (bars.count > 0) {
        _bars = [bars copy];
    }
    [self setNeedsDisplay];
}

- (void)setProgress:(CGFloat)progress {
    _progress = MAX(0.0, MIN(1.0, progress));
    [self setNeedsDisplay];
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    CGFloat w = CGRectGetWidth(self.bounds);
    if (w <= 0) { return; }
    CGFloat ratio = MAX(0.0, MIN(1.0, [tap locationInView:self].x / w));
    self.progress = ratio;
    if (self.onSeek) { self.onSeek(ratio); }
}

- (void)drawRect:(CGRect)rect {
    CGFloat w = CGRectGetWidth(rect);
    CGFloat h = CGRectGetHeight(rect);
    if (w <= 0 || h <= 0 || self.bars.count == 0) { return; }

    CGFloat barW = 2.0;
    CGFloat spacing = 2.2;
    NSUInteger maxFit = (NSUInteger)MAX(1, floor((w + spacing) / (barW + spacing)));
    NSUInteger count = MIN(maxFit, self.bars.count);
    CGFloat totalW = count * barW + (count - 1) * spacing;
    CGFloat startX = (w - totalW) / 2.0;
    CGFloat midY = h / 2.0;
    CGFloat maxH = h - 8.0;

    UIColor *activeColor = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *inactiveColor = [UIColor colorWithRed:0xD0/255.0 green:0xD5/255.0 blue:0xDD/255.0 alpha:1.0];

    for (NSUInteger i = 0; i < count; i++) {
        NSUInteger idx = (count == self.bars.count) ? i : (NSUInteger)((double)i / (double)count * (double)self.bars.count);
        CGFloat val = MAX(0.16, MIN(1.0, self.bars[idx].doubleValue));
        CGFloat barH = MAX(4.0, val * maxH);
        CGFloat x = startX + i * (barW + spacing);
        BOOL played = ((CGFloat)i / (CGFloat)MAX(1, count)) <= self.progress && self.progress > 0.001;
        [(played ? activeColor : inactiveColor) setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(x, midY - barH / 2.0, barW, barH) cornerRadius:barW / 2.0] fill];
    }
}

@end

#pragma mark - Speaker Utterance Cell

@interface AINoteDetailUtteranceCell : UITableViewCell
@property (nonatomic, strong) UILabel *speakerPillLabel;
@property (nonatomic, strong) UIButton *timeButton;
@property (nonatomic, strong) UILabel *bodyLabel;
@property (nonatomic, copy, nullable) void (^onTapTime)(void);
- (void)configureWithSpeaker:(NSString *)speaker
               speakerBgColor:(UIColor *)bgColor
             speakerTextColor:(UIColor *)textColor
                    timestamp:(NSString *)timestamp
                         body:(NSString *)body
                  translation:(nullable NSString *)translation;
@end

@implementation AINoteDetailUtteranceCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = UIColor.whiteColor;
        self.contentView.backgroundColor = UIColor.whiteColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;

        _speakerPillLabel = [[UILabel alloc] init];
        _speakerPillLabel.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
        _speakerPillLabel.textAlignment = NSTextAlignmentCenter;
        _speakerPillLabel.layer.cornerRadius = 7;
        _speakerPillLabel.layer.masksToBounds = YES;
        _speakerPillLabel.translatesAutoresizingMaskIntoConstraints = NO;

        _timeButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _timeButton.titleLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
        [_timeButton setTitleColor:[UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0] forState:UIControlStateNormal];
        [_timeButton addTarget:self action:@selector(handleTimeTap) forControlEvents:UIControlEventTouchUpInside];
        _timeButton.translatesAutoresizingMaskIntoConstraints = NO;

        _bodyLabel = [[UILabel alloc] init];
        _bodyLabel.numberOfLines = 0;
        _bodyLabel.translatesAutoresizingMaskIntoConstraints = NO;

        [self.contentView addSubview:_speakerPillLabel];
        [self.contentView addSubview:_timeButton];
        [self.contentView addSubview:_bodyLabel];

        [NSLayoutConstraint activateConstraints:@[
            [_speakerPillLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:12],
            [_speakerPillLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_speakerPillLabel.heightAnchor constraintEqualToConstant:24],

            [_timeButton.centerYAnchor constraintEqualToAnchor:_speakerPillLabel.centerYAnchor],
            [_timeButton.leadingAnchor constraintEqualToAnchor:_speakerPillLabel.trailingAnchor constant:10],

            [_bodyLabel.topAnchor constraintEqualToAnchor:_speakerPillLabel.bottomAnchor constant:8],
            [_bodyLabel.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_bodyLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
            [_bodyLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12],
        ]];
    }
    return self;
}

- (void)handleTimeTap {
    if (self.onTapTime) { self.onTapTime(); }
}

- (void)configureWithSpeaker:(NSString *)speaker
               speakerBgColor:(UIColor *)bgColor
             speakerTextColor:(UIColor *)textColor
                    timestamp:(NSString *)timestamp
                         body:(NSString *)body
                  translation:(nullable NSString *)translation {
    self.speakerPillLabel.text = [NSString stringWithFormat:@"  %@  ", speaker];
    self.speakerPillLabel.backgroundColor = bgColor;
    self.speakerPillLabel.textColor = textColor;
    [self.timeButton setTitle:timestamp forState:UIControlStateNormal];

    NSMutableParagraphStyle *para = [[NSMutableParagraphStyle alloc] init];
    para.lineSpacing = 4.5;

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc]
        initWithString:body ?: @""
            attributes:@{
                NSFontAttributeName: [UIFont systemFontOfSize:16 weight:UIFontWeightRegular],
                NSForegroundColorAttributeName: [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0],
                NSParagraphStyleAttributeName: para,
            }];

    if (translation.length > 0) {
        NSAttributedString *trAttr = [[NSAttributedString alloc]
            initWithString:[NSString stringWithFormat:@"\n%@", translation]
                attributes:@{
                    NSFontAttributeName: [UIFont systemFontOfSize:14 weight:UIFontWeightRegular],
                    NSForegroundColorAttributeName: [UIColor colorWithRed:0x5B/255.0 green:0x64/255.0 blue:0x72/255.0 alpha:1.0],
                    NSParagraphStyleAttributeName: para,
                }];
        [attr appendAttributedString:trAttr];
    }
    self.bodyLabel.attributedText = attr;
}

@end

#pragma mark - Mind Map Models, Parser & Native Interactive View

static NSString *AINoteStripSummaryTodoBlocks(NSString *summary) {
    if (summary.length == 0) { return @""; }
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\\[//\\]:\\s*#\\s*\\(todo:start\\)[\\s\\S]*?\\[//\\]:\\s*#\\s*\\(todo:end\\)\\n*"
                                                                        options:0
                                                                          error:nil];
    if (!re) { return summary; }
    NSString *stripped = [re stringByReplacingMatchesInString:summary
                                                      options:0
                                                        range:NSMakeRange(0, summary.length)
                                                 withTemplate:@""];
    return [stripped stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

/// Port of AINote miniapp `src/utils/markmap.ts`:
/// converts plain paragraph lines under headings (outside fences) into `- ` list items
/// so they become visible child nodes in the mind map tree.
static NSString *AINoteNormalizeMarkdownForMarkmap(NSString *markdown) {
    if (markdown.length == 0) { return @""; }
    NSRegularExpression *fenceRe = [NSRegularExpression regularExpressionWithPattern:@"^\\s*(```|~~~)" options:0 error:nil];
    NSRegularExpression *nodeLineRe = [NSRegularExpression regularExpressionWithPattern:@"^\\s*(#{1,6}\\s|[-*+]\\s|\\d+[.)]\\s|>|\\||<|(-{3,}|\\*{3,}|_{3,})\\s*$)" options:0 error:nil];

    BOOL inFence = NO;
    NSArray<NSString *> *lines = [markdown componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    NSMutableArray<NSString *> *outLines = [NSMutableArray arrayWithCapacity:lines.count];
    for (NSString *line in lines) {
        NSRange fullRange = NSMakeRange(0, line.length);
        if (fenceRe && [fenceRe firstMatchInString:line options:0 range:fullRange]) {
            inFence = !inFence;
            [outLines addObject:line];
            continue;
        }
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (inFence || trimmed.length == 0 || (nodeLineRe && [nodeLineRe firstMatchInString:line options:0 range:fullRange])) {
            [outLines addObject:line];
            continue;
        }
        NSRange leadWs = [line rangeOfString:@"^\\s*" options:NSRegularExpressionSearch];
        NSString *indent = (leadWs.location != NSNotFound) ? [line substringWithRange:leadWs] : @"";
        [outLines addObject:[NSString stringWithFormat:@"%@- %@", indent, trimmed]];
    }
    return [outLines componentsJoinedByString:@"\n"];
}

static NSString *AINoteCleanMindMapLabel(NSString *raw) {
    if (raw.length == 0) { return @""; }
    NSString *s = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    s = [s stringByReplacingOccurrencesOfString:@"**" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"__" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"`" withString:@""];
    NSRegularExpression *linkRe = [NSRegularExpression regularExpressionWithPattern:@"\\[([^\\]]+)\\]\\([^)]+\\)" options:0 error:nil];
    if (linkRe) {
        s = [linkRe stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"$1"];
    }
    NSRegularExpression *italicRe = [NSRegularExpression regularExpressionWithPattern:@"(?<!\\*)\\*([^*]+)\\*(?!\\*)" options:0 error:nil];
    if (italicRe) {
        s = [italicRe stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"$1"];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

@interface AINoteMindMapNode : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) NSInteger depth;
@property (nonatomic, assign) NSInteger branchIndex;
@property (nonatomic, assign) BOOL collapsed;
@property (nonatomic, strong) NSMutableArray<AINoteMindMapNode *> *children;
// Computed layout geometry in canvas coordinates
@property (nonatomic, assign) CGRect frame;
@property (nonatomic, assign) CGFloat subtreeHeight;
@property (nonatomic, assign) CGPoint toggleCenter;
@property (nonatomic, assign) BOOL hasToggle;
@end

@implementation AINoteMindMapNode
- (instancetype)initWithTitle:(NSString *)title depth:(NSInteger)depth {
    self = [super init];
    if (self) {
        _title = [title copy] ?: @"";
        _depth = depth;
        _children = [NSMutableArray array];
    }
    return self;
}
@end

static AINoteMindMapNode *AINoteBuildMindMapTree(NSString *summaryMarkdown, NSString * _Nullable fallbackTitle) {
    NSString *stripped = AINoteStripSummaryTodoBlocks(summaryMarkdown);
    NSString *normalized = AINoteNormalizeMarkdownForMarkmap(stripped);
    if (normalized.length == 0) {
        return nil;
    }

    NSString *rootTitle = fallbackTitle.length > 0 ? fallbackTitle : @"思维导图";
    AINoteMindMapNode *root = [[AINoteMindMapNode alloc] initWithTitle:rootTitle depth:0];

    NSRegularExpression *headingRe = [NSRegularExpression regularExpressionWithPattern:@"^(#{1,6})\\s+(.*)$" options:0 error:nil];
    NSRegularExpression *listRe = [NSRegularExpression regularExpressionWithPattern:@"^(\\s*)(?:[-*+]|\\d+[.)])\\s+(.*)$" options:0 error:nil];
    NSRegularExpression *quoteRe = [NSRegularExpression regularExpressionWithPattern:@"^\\s*>+\\s*(.*)$" options:0 error:nil];
    NSRegularExpression *hrRe = [NSRegularExpression regularExpressionWithPattern:@"^\\s*(-{3,}|\\*{3,}|_{3,})\\s*$" options:0 error:nil];
    NSRegularExpression *fenceRe = [NSRegularExpression regularExpressionWithPattern:@"^\\s*(```|~~~)" options:0 error:nil];

    // Heading stack stores @{ @"level": @(1..6), @"node": node }
    NSMutableArray<NSDictionary *> *headingStack = [NSMutableArray array];
    // List stack stores @{ @"indent": @(spaces), @"node": node }
    NSMutableArray<NSDictionary *> *listStack = [NSMutableArray array];
    BOOL inFence = NO;
    BOOL usedH1AsRoot = NO;

    NSArray<NSString *> *lines = [normalized componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *line in lines) {
        NSRange full = NSMakeRange(0, line.length);
        if (fenceRe && [fenceRe firstMatchInString:line options:0 range:full]) {
            inFence = !inFence;
            continue;
        }
        if (inFence) { continue; }
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmed.length == 0) { continue; }
        if (hrRe && [hrRe firstMatchInString:line options:0 range:full]) { continue; }

        NSTextCheckingResult *hMatch = headingRe ? [headingRe firstMatchInString:line options:0 range:full] : nil;
        if (hMatch && hMatch.numberOfRanges >= 3) {
            NSInteger level = [line substringWithRange:[hMatch rangeAtIndex:1]].length;
            NSString *title = AINoteCleanMindMapLabel([line substringWithRange:[hMatch rangeAtIndex:2]]);
            if (title.length == 0) { continue; }
            [listStack removeAllObjects];

            if (level == 1 && !usedH1AsRoot && root.children.count == 0) {
                root.title = title;
                usedH1AsRoot = YES;
                [headingStack removeAllObjects];
                [headingStack addObject:@{@"level": @(1), @"node": root}];
                continue;
            }
            while (headingStack.count > 0 && [headingStack.lastObject[@"level"] integerValue] >= level) {
                [headingStack removeLastObject];
            }
            AINoteMindMapNode *parent = headingStack.count > 0 ? headingStack.lastObject[@"node"] : root;
            AINoteMindMapNode *node = [[AINoteMindMapNode alloc] initWithTitle:title depth:parent.depth + 1];
            [parent.children addObject:node];
            [headingStack addObject:@{@"level": @(level), @"node": node}];
            continue;
        }

        NSTextCheckingResult *lMatch = listRe ? [listRe firstMatchInString:line options:0 range:full] : nil;
        if (lMatch && lMatch.numberOfRanges >= 3) {
            NSString *ws = [line substringWithRange:[lMatch rangeAtIndex:1]];
            NSInteger indent = 0;
            for (NSUInteger i = 0; i < ws.length; i++) {
                indent += ([ws characterAtIndex:i] == '\t') ? 2 : 1;
            }
            NSString *title = AINoteCleanMindMapLabel([line substringWithRange:[lMatch rangeAtIndex:2]]);
            if (title.length == 0) { continue; }
            while (listStack.count > 0 && [listStack.lastObject[@"indent"] integerValue] >= indent) {
                [listStack removeLastObject];
            }
            AINoteMindMapNode *parent = listStack.count > 0
                ? listStack.lastObject[@"node"]
                : (headingStack.count > 0 ? headingStack.lastObject[@"node"] : root);
            AINoteMindMapNode *node = [[AINoteMindMapNode alloc] initWithTitle:title depth:parent.depth + 1];
            [parent.children addObject:node];
            [listStack addObject:@{@"indent": @(indent), @"node": node}];
            continue;
        }

        NSTextCheckingResult *qMatch = quoteRe ? [quoteRe firstMatchInString:line options:0 range:full] : nil;
        if (qMatch && qMatch.numberOfRanges >= 2) {
            NSString *title = AINoteCleanMindMapLabel([line substringWithRange:[qMatch rangeAtIndex:1]]);
            if (title.length == 0) { continue; }
            AINoteMindMapNode *parent = headingStack.count > 0 ? headingStack.lastObject[@"node"] : root;
            AINoteMindMapNode *node = [[AINoteMindMapNode alloc] initWithTitle:title depth:parent.depth + 1];
            [parent.children addObject:node];
        }
    }

    // Assign branch colors from top-level children
    for (NSUInteger i = 0; i < root.children.count; i++) {
        NSInteger idx = (NSInteger)i;
        NSMutableArray<AINoteMindMapNode *> *queue = [NSMutableArray arrayWithObject:root.children[i]];
        while (queue.count > 0) {
            AINoteMindMapNode *cur = queue.firstObject;
            [queue removeObjectAtIndex:0];
            cur.branchIndex = idx;
            [queue addObjectsFromArray:cur.children];
        }
    }
    if (root.children.count == 0 && !usedH1AsRoot) {
        return nil;
    }
    return root;
}

static UIColor *AINoteMindMapBranchColor(NSInteger branchIndex) {
    static NSArray<UIColor *> *palette = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        palette = @[
            [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0],
            [UIColor colorWithRed:0x10/255.0 green:0xB9/255.0 blue:0x81/255.0 alpha:1.0],
            [UIColor colorWithRed:0xF5/255.0 green:0x9E/255.0 blue:0x0B/255.0 alpha:1.0],
            [UIColor colorWithRed:0x8B/255.0 green:0x5C/255.0 blue:0xF6/255.0 alpha:1.0],
            [UIColor colorWithRed:0xEF/255.0 green:0x44/255.0 blue:0x44/255.0 alpha:1.0],
            [UIColor colorWithRed:0x06/255.0 green:0xB6/255.0 blue:0xD4/255.0 alpha:1.0],
        ];
    });
    return palette[labs(branchIndex) % palette.count];
}

@interface AINoteMindMapCanvasView : UIView
@property (nonatomic, strong, nullable) AINoteMindMapNode *rootNode;
@property (nonatomic, copy, nullable) void (^onTreeLayoutChanged)(CGSize contentSize);
- (CGSize)relayoutTree;
@end

@implementation AINoteMindMapCanvasView

static const CGFloat kMMMargin = 28.0;
static const CGFloat kMMHorizontalGap = 44.0;
static const CGFloat kMMVerticalGap = 14.0;
static const CGFloat kMMMaxNodeWidth = 220.0;

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.whiteColor;
        self.opaque = YES;
        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleCanvasTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (UIFont *)fontForNode:(AINoteMindMapNode *)node {
    if (node.depth == 0) {
        return [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    }
    if (node.depth == 1) {
        return [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    }
    return [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
}

- (CGSize)measureNode:(AINoteMindMapNode *)node {
    UIFont *font = [self fontForNode:node];
    CGFloat maxTextW = (node.depth == 0) ? 180.0 : kMMMaxNodeWidth;
    CGRect bounds = [node.title boundingRectWithSize:CGSizeMake(maxTextW, CGFLOAT_MAX)
                                             options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                                          attributes:@{NSFontAttributeName: font}
                                             context:nil];
    CGFloat padX = (node.depth == 0) ? 14.0 : 8.0;
    CGFloat padY = (node.depth == 0) ? 8.0 : 5.0;
    CGFloat w = ceil(bounds.size.width) + padX * 2.0;
    CGFloat h = ceil(bounds.size.height) + padY * 2.0;
    return CGSizeMake(MAX(48.0, w), MAX(28.0, h));
}

- (CGFloat)computeSubtreeSize:(AINoteMindMapNode *)node {
    CGSize sz = [self measureNode:node];
    node.frame = CGRectMake(0, 0, sz.width, sz.height);
    if (node.collapsed || node.children.count == 0) {
        node.subtreeHeight = sz.height;
        return node.subtreeHeight;
    }
    CGFloat childrenTotal = 0;
    for (NSUInteger i = 0; i < node.children.count; i++) {
        childrenTotal += [self computeSubtreeSize:node.children[i]];
        if (i + 1 < node.children.count) {
            childrenTotal += kMMVerticalGap;
        }
    }
    node.subtreeHeight = MAX(sz.height, childrenTotal);
    return node.subtreeHeight;
}

- (CGFloat)assignPositions:(AINoteMindMapNode *)node originX:(CGFloat)x topY:(CGFloat)topY {
    CGFloat nodeY = topY + (node.subtreeHeight - node.frame.size.height) / 2.0;
    node.frame = CGRectMake(x, nodeY, node.frame.size.width, node.frame.size.height);
    node.hasToggle = (node.children.count > 0);
    node.toggleCenter = CGPointMake(CGRectGetMaxX(node.frame) + 7.0,
                                    node.depth == 0 ? CGRectGetMidY(node.frame) : CGRectGetMaxY(node.frame));

    CGFloat maxX = CGRectGetMaxX(node.frame) + (node.hasToggle ? 18.0 : 0.0);
    if (!node.collapsed && node.children.count > 0) {
        CGFloat childX = CGRectGetMaxX(node.frame) + kMMHorizontalGap;
        CGFloat childrenHeight = 0;
        for (NSUInteger i = 0; i < node.children.count; i++) {
            childrenHeight += node.children[i].subtreeHeight;
            if (i + 1 < node.children.count) {
                childrenHeight += kMMVerticalGap;
            }
        }
        CGFloat curY = topY + (node.subtreeHeight - childrenHeight) / 2.0;
        for (AINoteMindMapNode *child in node.children) {
            CGFloat childMaxX = [self assignPositions:child originX:childX topY:curY];
            maxX = MAX(maxX, childMaxX);
            curY += child.subtreeHeight + kMMVerticalGap;
        }
    }
    return maxX;
}

- (CGSize)relayoutTree {
    if (!self.rootNode) {
        return CGSizeMake(320, 260);
    }
    CGFloat totalH = [self computeSubtreeSize:self.rootNode];
    CGFloat maxX = [self assignPositions:self.rootNode originX:kMMMargin topY:kMMMargin];
    CGSize size = CGSizeMake(ceil(maxX + kMMMargin), ceil(totalH + kMMMargin * 2.0));
    if (CGAffineTransformIsIdentity(self.transform)) {
        self.frame = CGRectMake(0, 0, size.width, size.height);
    } else {
        self.bounds = CGRectMake(0, 0, size.width, size.height);
        self.center = CGPointMake(size.width * self.transform.a * 0.5, size.height * self.transform.d * 0.5);
    }
    [self setNeedsDisplay];
    return size;
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx || !self.rootNode) { return; }
    [[UIColor whiteColor] setFill];
    CGContextFillRect(ctx, rect);
    [self drawEdgesFromNode:self.rootNode context:ctx];
    [self drawNode:self.rootNode context:ctx];
}

- (void)drawEdgesFromNode:(AINoteMindMapNode *)node context:(CGContextRef)ctx {
    if (node.collapsed || node.children.count == 0) { return; }
    CGFloat startX = CGRectGetMaxX(node.frame);
    CGFloat startY = (node.depth == 0) ? CGRectGetMidY(node.frame) : CGRectGetMaxY(node.frame);

    for (AINoteMindMapNode *child in node.children) {
        UIColor *branchColor = AINoteMindMapBranchColor(child.branchIndex);
        CGFloat endX = CGRectGetMinX(child.frame);
        CGFloat endY = CGRectGetMaxY(child.frame);
        CGFloat cpOffset = (endX - startX) * 0.5;

        CGContextSaveGState(ctx);
        CGContextSetStrokeColorWithColor(ctx, branchColor.CGColor);
        CGContextSetLineWidth(ctx, node.depth == 0 ? 2.2 : 1.6);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextMoveToPoint(ctx, startX, startY);
        CGContextAddCurveToPoint(ctx,
                                 startX + cpOffset, startY,
                                 endX - cpOffset, endY,
                                 endX, endY);
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);

        [self drawEdgesFromNode:child context:ctx];
    }
}

- (void)drawNode:(AINoteMindMapNode *)node context:(CGContextRef)ctx {
    UIColor *color = (node.depth == 0)
        ? [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0]
        : AINoteMindMapBranchColor(node.branchIndex);

    if (node.depth == 0) {
        UIBezierPath *pill = [UIBezierPath bezierPathWithRoundedRect:node.frame cornerRadius:10.0];
        [[UIColor colorWithRed:0xEF/255.0 green:0xF5/255.0 blue:0xFF/255.0 alpha:1.0] setFill];
        [pill fill];
        [color setStroke];
        pill.lineWidth = 1.6;
        [pill stroke];
    } else {
        CGContextSaveGState(ctx);
        CGContextSetStrokeColorWithColor(ctx, color.CGColor);
        CGContextSetLineWidth(ctx, node.depth == 1 ? 2.0 : 1.5);
        CGContextMoveToPoint(ctx, CGRectGetMinX(node.frame), CGRectGetMaxY(node.frame));
        CGContextAddLineToPoint(ctx, CGRectGetMaxX(node.frame), CGRectGetMaxY(node.frame));
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);
    }

    UIFont *font = [self fontForNode:node];
    UIColor *textColor = (node.depth == 0)
        ? [UIColor colorWithRed:0x1E/255.0 green:0x3A/255.0 blue:0x8A/255.0 alpha:1.0]
        : [UIColor colorWithRed:0x1F/255.0 green:0x29/255.0 blue:0x37/255.0 alpha:1.0];
    CGFloat padX = (node.depth == 0) ? 14.0 : 8.0;
    CGFloat padY = (node.depth == 0) ? 8.0 : 5.0;
    CGRect textRect = CGRectInset(node.frame, padX, padY);
    [node.title drawInRect:textRect withAttributes:@{
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: textColor,
    }];

    if (node.hasToggle) {
        CGFloat r = 6.0;
        CGRect dotRect = CGRectMake(node.toggleCenter.x - r, node.toggleCenter.y - r, r * 2.0, r * 2.0);
        UIBezierPath *dot = [UIBezierPath bezierPathWithOvalInRect:dotRect];
        [(node.collapsed ? color : UIColor.whiteColor) setFill];
        [dot fill];
        [color setStroke];
        dot.lineWidth = 1.4;
        [dot stroke];

        // Draw minus/plus sign
        CGContextSaveGState(ctx);
        CGContextSetStrokeColorWithColor(ctx, (node.collapsed ? UIColor.whiteColor : color).CGColor);
        CGContextSetLineWidth(ctx, 1.3);
        CGContextMoveToPoint(ctx, node.toggleCenter.x - 3.0, node.toggleCenter.y);
        CGContextAddLineToPoint(ctx, node.toggleCenter.x + 3.0, node.toggleCenter.y);
        if (node.collapsed) {
            CGContextMoveToPoint(ctx, node.toggleCenter.x, node.toggleCenter.y - 3.0);
            CGContextAddLineToPoint(ctx, node.toggleCenter.x, node.toggleCenter.y + 3.0);
        }
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);
    }

    if (!node.collapsed) {
        for (AINoteMindMapNode *child in node.children) {
            [self drawNode:child context:ctx];
        }
    }
}

- (nullable AINoteMindMapNode *)hitTestToggle:(CGPoint)pt node:(AINoteMindMapNode *)node {
    if (!node) { return nil; }
    if (node.hasToggle) {
        CGFloat dx = pt.x - node.toggleCenter.x;
        CGFloat dy = pt.y - node.toggleCenter.y;
        if (dx * dx + dy * dy <= 18.0 * 18.0) {
            return node;
        }
    }
    if (!node.collapsed) {
        for (AINoteMindMapNode *child in node.children) {
            AINoteMindMapNode *hit = [self hitTestToggle:pt node:child];
            if (hit) { return hit; }
        }
    }
    return nil;
}

- (void)handleCanvasTap:(UITapGestureRecognizer *)tap {
    CGPoint pt = [tap locationInView:self];
    AINoteMindMapNode *hit = [self hitTestToggle:pt node:self.rootNode];
    if (!hit) { return; }
    hit.collapsed = !hit.collapsed;
    CGSize newSize = [self relayoutTree];
    if (self.onTreeLayoutChanged) {
        self.onTreeLayoutChanged(newSize);
    }
}

@end

@interface AINoteMindMapView : UIView <UIScrollViewDelegate>
@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) AINoteMindMapCanvasView *canvasView;
@property (nonatomic, strong) UIButton *fitButton;
@property (nonatomic, copy) NSString *renderedMarkdown;
@property (nonatomic, copy) NSString *renderedTitle;
@property (nonatomic, assign) BOOL needsInitialFit;
- (void)updateWithSummaryMarkdown:(NSString *)markdown fallbackTitle:(nullable NSString *)title;
@end

@implementation AINoteMindMapView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.whiteColor;
        _scrollView = [[UIScrollView alloc] init];
        _scrollView.backgroundColor = UIColor.whiteColor;
        _scrollView.delegate = self;
        _scrollView.minimumZoomScale = 0.25;
        _scrollView.maximumZoomScale = 2.8;
        _scrollView.bouncesZoom = YES;
        _scrollView.showsHorizontalScrollIndicator = NO;
        _scrollView.showsVerticalScrollIndicator = NO;
        _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_scrollView];

        _canvasView = [[AINoteMindMapCanvasView alloc] initWithFrame:CGRectMake(0, 0, 320, 260)];
        __weak typeof(self) weakSelf = self;
        _canvasView.onTreeLayoutChanged = ^(CGSize contentSize) {
            CGFloat z = MAX(0.01, weakSelf.scrollView.zoomScale);
            weakSelf.scrollView.contentSize = CGSizeMake(contentSize.width * z, contentSize.height * z);
            [weakSelf centerCanvasIfSmaller];
        };
        [_scrollView addSubview:_canvasView];

        _fitButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _fitButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.95];
        _fitButton.layer.cornerRadius = 18;
        _fitButton.layer.borderWidth = 0.6;
        _fitButton.layer.borderColor = [UIColor colorWithRed:0xE5/255.0 green:0xE7/255.0 blue:0xEB/255.0 alpha:1.0].CGColor;
        _fitButton.layer.shadowColor = UIColor.blackColor.CGColor;
        _fitButton.layer.shadowOpacity = 0.08;
        _fitButton.layer.shadowOffset = CGSizeMake(0, 2);
        _fitButton.layer.shadowRadius = 6;
        UIImageSymbolConfiguration *fitCfg = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightMedium];
        [_fitButton setImage:[UIImage systemImageNamed:@"viewfinder" withConfiguration:fitCfg] forState:UIControlStateNormal];
        _fitButton.tintColor = [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
        _fitButton.accessibilityLabel = @"适应屏幕";
        [_fitButton addTarget:self action:@selector(fitTreeAnimated) forControlEvents:UIControlEventTouchUpInside];
        _fitButton.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_fitButton];

        UILabel *hintLbl = [[UILabel alloc] init];
        hintLbl.text = @"双指缩放 · 点击圆点展开/收起";
        hintLbl.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
        hintLbl.textColor = [UIColor colorWithRed:0x9C/255.0 green:0xA3/255.0 blue:0xAF/255.0 alpha:1.0];
        hintLbl.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:hintLbl];

        [NSLayoutConstraint activateConstraints:@[
            [_scrollView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_scrollView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_scrollView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_scrollView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],

            [_fitButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
            [_fitButton.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-16],
            [_fitButton.widthAnchor constraintEqualToConstant:36],
            [_fitButton.heightAnchor constraintEqualToConstant:36],

            [hintLbl.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
            [hintLbl.centerYAnchor constraintEqualToAnchor:_fitButton.centerYAnchor],
        ]];
    }
    return self;
}

- (void)updateWithSummaryMarkdown:(NSString *)markdown fallbackTitle:(nullable NSString *)title {
    NSString *md = markdown ?: @"";
    NSString *t = title ?: @"";
    if ([self.renderedMarkdown isEqualToString:md] && [self.renderedTitle isEqualToString:t] && self.canvasView.rootNode) {
        return;
    }
    self.renderedMarkdown = md;
    self.renderedTitle = t;
    self.scrollView.zoomScale = 1.0;
    self.canvasView.rootNode = AINoteBuildMindMapTree(md, t);
    CGSize contentSize = [self.canvasView relayoutTree];
    self.scrollView.contentSize = contentSize;
    self.needsInitialFit = YES;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.needsInitialFit && CGRectGetWidth(self.scrollView.bounds) > 40 && CGRectGetHeight(self.scrollView.bounds) > 40) {
        self.needsInitialFit = NO;
        [self fitTreeWithAnimated:NO];
    }
}

- (void)fitTreeAnimated {
    [self fitTreeWithAnimated:YES];
}

- (void)fitTreeWithAnimated:(BOOL)animated {
    CGSize content = self.canvasView.bounds.size;
    CGSize vp = self.scrollView.bounds.size;
    if (content.width <= 0 || content.height <= 0 || vp.width <= 0 || vp.height <= 0) {
        return;
    }
    CGFloat scaleX = (vp.width - 16.0) / content.width;
    CGFloat scaleY = (vp.height - 48.0) / content.height;
    CGFloat fitScale = MIN(1.0, MIN(scaleX, scaleY));
    fitScale = MAX(0.25, fitScale);
    self.scrollView.minimumZoomScale = MIN(0.25, fitScale * 0.7);
    [self.scrollView setZoomScale:fitScale animated:animated];
    [self centerCanvasIfSmaller];
}

- (void)centerCanvasIfSmaller {
    CGSize boundsSize = self.scrollView.bounds.size;
    CGSize contentSize = self.scrollView.contentSize;
    CGFloat offsetX = MAX(0, (boundsSize.width - contentSize.width) * 0.5);
    CGFloat offsetY = MAX(0, (boundsSize.height - contentSize.height) * 0.5);
    self.scrollView.contentInset = UIEdgeInsetsMake(offsetY, offsetX, offsetY, offsetX);
}

- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView {
    return self.canvasView;
}

- (void)scrollViewDidZoom:(UIScrollView *)scrollView {
    [self centerCanvasIfSmaller];
}

@end

#pragma mark - JSON / Markdown Parsing Helpers

static id _Nullable AINoteParseJSONRecursive(NSString * _Nullable raw) {
    if (raw.length == 0) { return nil; }
    NSString *trimmed = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) { return nil; }
    NSData *data = [trimmed dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) { return nil; }
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSString class]]) {
        return AINoteParseJSONRecursive((NSString *)obj);
    }
    return obj;
}

static long long AINoteParseTimeOffsetMs(id _Nullable val) {
    if ([val isKindOfClass:[NSNumber class]]) {
        double n = [(NSNumber *)val doubleValue];
        return n > 100000 ? (long long)n : (long long)(n);
    }
    if ([val isKindOfClass:[NSString class]]) {
        NSString *s = [(NSString *)val stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if ([s hasSuffix:@"s"] || [s hasSuffix:@"S"]) {
            return (long long)([s doubleValue] * 1000.0);
        }
        return (long long)[s doubleValue];
    }
    return 0;
}

static NSAttributedString *AINoteRenderMarkdownAttributed(NSString *markdown) {
    UIColor *ink = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *bodyColor = [UIColor colorWithRed:0x2D/255.0 green:0x37/255.0 blue:0x48/255.0 alpha:1.0];
    UIColor *bulletBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSArray<NSString *> *lines = [markdown componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];

    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *line = [lines[i] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (line.length == 0) {
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:6]}]];
            continue;
        }

        UIFont *font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightRegular];
        UIColor *color = bodyColor;
        CGFloat spacingBefore = 2;
        CGFloat spacingAfter = 6;
        NSString *display = line;
        NSString *prefix = nil;

        if ([line hasPrefix:@"### "]) {
            display = [line substringFromIndex:4];
            font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
            color = ink;
            spacingBefore = 10;
            spacingAfter = 4;
        } else if ([line hasPrefix:@"## "]) {
            display = [line substringFromIndex:3];
            font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
            color = ink;
            spacingBefore = 14;
            spacingAfter = 6;
        } else if ([line hasPrefix:@"# "]) {
            display = [line substringFromIndex:2];
            font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
            color = ink;
            spacingBefore = 14;
            spacingAfter = 8;
        } else if ([line hasPrefix:@"- "] || [line hasPrefix:@"* "] || [line hasPrefix:@"• "]) {
            display = [line substringFromIndex:2];
            prefix = @"•  ";
        }

        NSMutableParagraphStyle *para = [[NSMutableParagraphStyle alloc] init];
        para.lineSpacing = 5.0;
        para.paragraphSpacingBefore = spacingBefore;
        para.paragraphSpacing = spacingAfter;
        if (prefix) {
            para.headIndent = 16;
            para.firstLineHeadIndent = 4;
        }

        if (prefix) {
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:prefix attributes:@{
                NSFontAttributeName: [UIFont systemFontOfSize:15.5 weight:UIFontWeightBold],
                NSForegroundColorAttributeName: bulletBlue,
                NSParagraphStyleAttributeName: para,
            }]];
        }

        // Parse inline **bold** segments
        NSMutableString *clean = [display mutableCopy];
        NSRegularExpression *boldRegex = [NSRegularExpression regularExpressionWithPattern:@"\\*\\*(.+?)\\*\\*" options:0 error:nil];
        NSUInteger cursor = 0;
        NSArray<NSTextCheckingResult *> *matches = [boldRegex matchesInString:clean options:0 range:NSMakeRange(0, clean.length)];
        UIFont *boldFont = [UIFont systemFontOfSize:font.pointSize weight:UIFontWeightSemibold];

        for (NSTextCheckingResult *m in matches) {
            if (m.range.location > cursor) {
                NSString *plain = [clean substringWithRange:NSMakeRange(cursor, m.range.location - cursor)];
                [out appendAttributedString:[[NSAttributedString alloc] initWithString:plain attributes:@{
                    NSFontAttributeName: font,
                    NSForegroundColorAttributeName: color,
                    NSParagraphStyleAttributeName: para,
                }]];
            }
            NSString *inner = [clean substringWithRange:[m rangeAtIndex:1]];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:@{
                NSFontAttributeName: boldFont,
                NSForegroundColorAttributeName: ink,
                NSParagraphStyleAttributeName: para,
            }]];
            cursor = NSMaxRange(m.range);
        }
        if (cursor < clean.length) {
            NSString *tail = [clean substringFromIndex:cursor];
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:tail attributes:@{
                NSFontAttributeName: font,
                NSForegroundColorAttributeName: color,
                NSParagraphStyleAttributeName: para,
            }]];
        }
        if (i + 1 < lines.count) {
            [out appendAttributedString:[[NSAttributedString alloc] initWithString:@"\n" attributes:@{NSFontAttributeName: font}]];
        }
    }
    return out;
}

#pragma mark - AINoteDetailViewController

@interface AINoteDetailViewController () <
    UITableViewDataSource,
    UITableViewDelegate,
    AVAudioPlayerDelegate,
    ThingAudioRecordSyncManagerDelegate
>

@property (nonatomic, copy) NSString *recordId;
@property (nonatomic, strong, nullable) ThingAudioRecordFile *file;
@property (nonatomic, assign) AINoteDetailTab currentTab;

// Nav capsule player
@property (nonatomic, strong) UIButton *capsuleActionButton;
@property (nonatomic, strong) AINoteCapsuleWaveformView *capsuleWaveform;
@property (nonatomic, strong, nullable) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong, nullable) NSTimer *playTimer;
@property (nonatomic, assign) float playbackRate;
@property (nonatomic, copy, nullable) NSString *safeAudioPath;
@property (nonatomic, assign) BOOL audioReady;

// Underline tabs
@property (nonatomic, copy) NSArray<UIButton *> *tabButtons;
@property (nonatomic, strong) UIView *tabIndicator;
@property (nonatomic, strong) NSLayoutConstraint *indicatorLeadingConstraint;
@property (nonatomic, strong) NSLayoutConstraint *indicatorWidthConstraint;

// Table & rich header
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIView *detailHeaderView;
@property (nonatomic, strong) UILabel *noteTitleLabel;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UIImageView *sourceIconView;
@property (nonatomic, strong) UIImageView *cloudIconView;
@property (nonatomic, strong) UIStackView *tagsStack;
@property (nonatomic, assign) BOOL tagsExpanded;

// Smart Chapters card
@property (nonatomic, strong) UIView *chaptersCard;
@property (nonatomic, strong) UIStackView *chaptersListStack;
@property (nonatomic, strong) UIButton *chaptersExpandButton;
@property (nonatomic, assign) BOOL chaptersExpanded;
@property (nonatomic, copy) NSArray<AINoteChapterItem *> *chapters;

// Parsed data
@property (nonatomic, copy) NSArray<AINoteParsedSegment *> *parsedSegments;
@property (nonatomic, copy) NSArray<ThingAudioRecordAsrResult *> *realtimeUtterances;
@property (nonatomic, copy) NSString *rawTranscriptText;
@property (nonatomic, copy) NSString *plainTranscriptFallback;
@property (nonatomic, copy) NSString *summaryMarkdownText;
@property (nonatomic, copy) NSString *rawSummaryJSONText;
@property (nonatomic, copy) NSArray<ThingAudioActionItem *> *actionItems;
@property (nonatomic, copy) NSArray<ThingAudioSummaryTemplateCategory *> *templateCategories;
@property (nonatomic, copy) NSArray<NSString *> *tagHistory;

@end

@implementation AINoteDetailViewController

#pragma mark - Init & Lifecycle

- (instancetype)initWithRecordId:(NSString *)recordId
                            file:(nullable ThingAudioRecordFile *)file {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _recordId = [recordId copy];
        _file = file;
        _playbackRate = 1.0f;
        _parsedSegments = @[];
        _realtimeUtterances = @[];
        _plainTranscriptFallback = @"";
        _summaryMarkdownText = @"";
        _rawSummaryJSONText = @"";
        _actionItems = @[];
        _chapters = @[];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.whiteColor;

    [self setupUI];
    [[ThingAudioDetectManagerNative sharedInstance] addSyncListener:self];
    [self renderHeaderMetadata];
    [self loadAllDetailData];
    [self loadTemplatesAndTags];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    [self stopPlayTimer];
    [self.audioPlayer stop];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self updateHeaderViewHeightIfNeeded];
    [self updateTabIndicatorAnimated:NO];
}

static BOOL AINoteIsTemporaryAudioPath(NSString * _Nullable path) {
    if (path.length == 0) {
        return NO;
    }
    NSString *stdPath = path.stringByStandardizingPath;
    NSString *stdTmp = NSTemporaryDirectory().stringByStandardizingPath;
    if (![stdTmp hasSuffix:@"/"]) {
        stdTmp = [stdTmp stringByAppendingString:@"/"];
    }
    return [stdPath hasPrefix:stdTmp];
}

- (void)dealloc {
    [self stopPlayTimer];
    self.audioPlayer.delegate = nil;
    [self.audioPlayer stop];
    self.audioPlayer = nil;
    [[ThingAudioDetectManagerNative sharedInstance] removeSyncListener:self];
    if (AINoteIsTemporaryAudioPath(self.safeAudioPath)) {
        [[ThingAudioShareManager sharedInstance] cleanupPlayableAudioSafePath:self.safeAudioPath
                                                                     recordId:self.recordId
                                                                      success:nil
                                                                      failure:nil];
    }
}

#pragma mark - UI Setup

- (void)setupUI {
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *brandBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];
    UIColor *topTint = [UIColor colorWithRed:0xF7/255.0 green:0xF8/255.0 blue:0xFA/255.0 alpha:1.0];

    UIView *navBar = [[UIView alloc] init];
    navBar.backgroundColor = topTint;
    navBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:navBar];

    UIView *statusBg = [[UIView alloc] init];
    statusBg.backgroundColor = topTint;
    statusBg.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view insertSubview:statusBg belowSubview:navBar];

    UIButton *backBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *backCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
    [backBtn setImage:[UIImage systemImageNamed:@"chevron.left" withConfiguration:backCfg] forState:UIControlStateNormal];
    backBtn.tintColor = inkColor;
    [backBtn addTarget:self action:@selector(handleBack) forControlEvents:UIControlEventTouchUpInside];
    backBtn.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *playerCapsule = [[UIView alloc] init];
    playerCapsule.backgroundColor = UIColor.whiteColor;
    playerCapsule.layer.cornerRadius = 21;
    playerCapsule.layer.borderWidth = 0.5;
    playerCapsule.layer.borderColor = [UIColor colorWithRed:0xE5/255.0 green:0xE7/255.0 blue:0xEB/255.0 alpha:1.0].CGColor;
    playerCapsule.layer.shadowColor = UIColor.blackColor.CGColor;
    playerCapsule.layer.shadowOpacity = 0.05;
    playerCapsule.layer.shadowOffset = CGSizeMake(0, 2);
    playerCapsule.layer.shadowRadius = 8;
    playerCapsule.translatesAutoresizingMaskIntoConstraints = NO;

    self.capsuleActionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.capsuleActionButton.backgroundColor = [UIColor colorWithRed:0xEB/255.0 green:0xF2/255.0 blue:0xFF/255.0 alpha:1.0];
    self.capsuleActionButton.layer.cornerRadius = 15;
    UIImageSymbolConfiguration *capIconCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    [self.capsuleActionButton setImage:[UIImage systemImageNamed:@"icloud.and.arrow.down" withConfiguration:capIconCfg] forState:UIControlStateNormal];
    self.capsuleActionButton.tintColor = brandBlue;
    [self.capsuleActionButton addTarget:self action:@selector(handleCapsuleAction) forControlEvents:UIControlEventTouchUpInside];
    self.capsuleActionButton.translatesAutoresizingMaskIntoConstraints = NO;

    self.capsuleWaveform = [[AINoteCapsuleWaveformView alloc] init];
    __weak typeof(self) weakSelf = self;
    self.capsuleWaveform.onSeek = ^(CGFloat ratio) {
        [weakSelf seekAudioToRatio:ratio];
    };
    self.capsuleWaveform.translatesAutoresizingMaskIntoConstraints = NO;

    [playerCapsule addSubview:self.capsuleActionButton];
    [playerCapsule addSubview:self.capsuleWaveform];

    UIButton *moreBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *moreCfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightBold];
    [moreBtn setImage:[UIImage systemImageNamed:@"ellipsis" withConfiguration:moreCfg] forState:UIControlStateNormal];
    moreBtn.tintColor = inkColor;
    [moreBtn addTarget:self action:@selector(handleMoreMenu) forControlEvents:UIControlEventTouchUpInside];
    moreBtn.translatesAutoresizingMaskIntoConstraints = NO;

    [navBar addSubview:backBtn];
    [navBar addSubview:playerCapsule];
    [navBar addSubview:moreBtn];

    // Underline Tab Bar
    UIView *tabBar = [[UIView alloc] init];
    tabBar.backgroundColor = topTint;
    tabBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tabBar];

    NSArray<NSString *> *titles = @[@"转写", @"总结", @"思维导图"];
    NSMutableArray<UIButton *> *btns = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)titles.count; i++) {
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
        btn.tag = i;
        [btn setTitle:titles[i] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:16 weight:(i == 0 ? UIFontWeightSemibold : UIFontWeightRegular)];
        [btn setTitleColor:(i == 0 ? inkColor : [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0]) forState:UIControlStateNormal];
        [btn addTarget:self action:@selector(handleTabButtonTap:) forControlEvents:UIControlEventTouchUpInside];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        [tabBar addSubview:btn];
        [btns addObject:btn];
    }
    self.tabButtons = btns;

    self.tabIndicator = [[UIView alloc] init];
    self.tabIndicator.backgroundColor = brandBlue;
    self.tabIndicator.layer.cornerRadius = 1.5;
    self.tabIndicator.translatesAutoresizingMaskIntoConstraints = NO;
    [tabBar addSubview:self.tabIndicator];

    UIView *tabDivider = [[UIView alloc] init];
    tabDivider.backgroundColor = [UIColor colorWithRed:0xED/255.0 green:0xF0/255.0 blue:0xF5/255.0 alpha:1.0];
    tabDivider.translatesAutoresizingMaskIntoConstraints = NO;
    [tabBar addSubview:tabDivider];

    // Table View
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.backgroundColor = UIColor.whiteColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 36, 0);
    [self.tableView registerClass:[AINoteDetailUtteranceCell class] forCellReuseIdentifier:@"DetailUtteranceCell"];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tableView];

    self.detailHeaderView = [self buildDetailHeaderView];
    self.tableView.tableHeaderView = self.detailHeaderView;

    self.indicatorLeadingConstraint = [self.tabIndicator.leadingAnchor constraintEqualToAnchor:tabBar.leadingAnchor constant:24];
    self.indicatorWidthConstraint = [self.tabIndicator.widthAnchor constraintEqualToConstant:18];

    [NSLayoutConstraint activateConstraints:@[
        [statusBg.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [statusBg.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [statusBg.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [statusBg.bottomAnchor constraintEqualToAnchor:navBar.topAnchor],

        [navBar.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [navBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [navBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [navBar.heightAnchor constraintEqualToConstant:52],

        [backBtn.leadingAnchor constraintEqualToAnchor:navBar.leadingAnchor constant:10],
        [backBtn.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],
        [backBtn.widthAnchor constraintEqualToConstant:40],
        [backBtn.heightAnchor constraintEqualToConstant:40],

        [playerCapsule.centerXAnchor constraintEqualToAnchor:navBar.centerXAnchor],
        [playerCapsule.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],
        [playerCapsule.widthAnchor constraintEqualToConstant:216],
        [playerCapsule.heightAnchor constraintEqualToConstant:42],

        [self.capsuleActionButton.leadingAnchor constraintEqualToAnchor:playerCapsule.leadingAnchor constant:6],
        [self.capsuleActionButton.centerYAnchor constraintEqualToAnchor:playerCapsule.centerYAnchor],
        [self.capsuleActionButton.widthAnchor constraintEqualToConstant:30],
        [self.capsuleActionButton.heightAnchor constraintEqualToConstant:30],

        [self.capsuleWaveform.leadingAnchor constraintEqualToAnchor:self.capsuleActionButton.trailingAnchor constant:8],
        [self.capsuleWaveform.trailingAnchor constraintEqualToAnchor:playerCapsule.trailingAnchor constant:-12],
        [self.capsuleWaveform.centerYAnchor constraintEqualToAnchor:playerCapsule.centerYAnchor],
        [self.capsuleWaveform.heightAnchor constraintEqualToConstant:28],

        [moreBtn.trailingAnchor constraintEqualToAnchor:navBar.trailingAnchor constant:-12],
        [moreBtn.centerYAnchor constraintEqualToAnchor:navBar.centerYAnchor],
        [moreBtn.widthAnchor constraintEqualToConstant:40],
        [moreBtn.heightAnchor constraintEqualToConstant:40],

        [tabBar.topAnchor constraintEqualToAnchor:navBar.bottomAnchor],
        [tabBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tabBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [tabBar.heightAnchor constraintEqualToConstant:42],

        [self.tabButtons[0].leadingAnchor constraintEqualToAnchor:tabBar.leadingAnchor constant:16],
        [self.tabButtons[0].centerYAnchor constraintEqualToAnchor:tabBar.centerYAnchor],
        [self.tabButtons[1].leadingAnchor constraintEqualToAnchor:self.tabButtons[0].trailingAnchor constant:24],
        [self.tabButtons[1].centerYAnchor constraintEqualToAnchor:tabBar.centerYAnchor],
        [self.tabButtons[2].leadingAnchor constraintEqualToAnchor:self.tabButtons[1].trailingAnchor constant:24],
        [self.tabButtons[2].centerYAnchor constraintEqualToAnchor:tabBar.centerYAnchor],

        self.indicatorLeadingConstraint,
        self.indicatorWidthConstraint,
        [self.tabIndicator.heightAnchor constraintEqualToConstant:2.5],
        [self.tabIndicator.bottomAnchor constraintEqualToAnchor:tabDivider.topAnchor],

        [tabDivider.leadingAnchor constraintEqualToAnchor:tabBar.leadingAnchor],
        [tabDivider.trailingAnchor constraintEqualToAnchor:tabBar.trailingAnchor],
        [tabDivider.bottomAnchor constraintEqualToAnchor:tabBar.bottomAnchor],
        [tabDivider.heightAnchor constraintEqualToConstant:0.5],

        [self.tableView.topAnchor constraintEqualToAnchor:tabBar.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ]];
}

- (UIView *)buildDetailHeaderView {
    CGFloat w = self.view.bounds.size.width > 0 ? self.view.bounds.size.width : 375;
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 200)];
    container.backgroundColor = UIColor.whiteColor;

    self.noteTitleLabel = [[UILabel alloc] init];
    self.noteTitleLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
    self.noteTitleLabel.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    self.noteTitleLabel.numberOfLines = 0;
    self.noteTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIColor *metaColor = [UIColor colorWithRed:0x8A/255.0 green:0x94/255.0 blue:0xA6/255.0 alpha:1.0];
    self.metaLabel = [[UILabel alloc] init];
    self.metaLabel.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightRegular];
    self.metaLabel.textColor = metaColor;
    self.metaLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightRegular];
    self.sourceIconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"iphone" withConfiguration:iconCfg]];
    self.sourceIconView.tintColor = metaColor;
    self.sourceIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.sourceIconView.translatesAutoresizingMaskIntoConstraints = NO;

    self.cloudIconView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"cloud" withConfiguration:iconCfg]];
    self.cloudIconView.tintColor = metaColor;
    self.cloudIconView.contentMode = UIViewContentModeScaleAspectFit;
    self.cloudIconView.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[self.metaLabel, self.sourceIconView, self.cloudIconView]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 8;
    metaRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIScrollView *tagsScroll = [[UIScrollView alloc] init];
    tagsScroll.showsHorizontalScrollIndicator = NO;
    tagsScroll.translatesAutoresizingMaskIntoConstraints = NO;

    self.tagsStack = [[UIStackView alloc] init];
    self.tagsStack.axis = UILayoutConstraintAxisHorizontal;
    self.tagsStack.alignment = UIStackViewAlignmentCenter;
    self.tagsStack.spacing = 7;
    self.tagsStack.translatesAutoresizingMaskIntoConstraints = NO;
    [tagsScroll addSubview:self.tagsStack];

    self.chaptersCard = [[UIView alloc] init];
    self.chaptersCard.backgroundColor = UIColor.whiteColor;
    self.chaptersCard.layer.cornerRadius = 16;
    self.chaptersCard.layer.borderWidth = 0.6;
    self.chaptersCard.layer.borderColor = [UIColor colorWithRed:0xEC/255.0 green:0xEF/255.0 blue:0xF3/255.0 alpha:1.0].CGColor;
    self.chaptersCard.layer.shadowColor = UIColor.blackColor.CGColor;
    self.chaptersCard.layer.shadowOpacity = 0.03;
    self.chaptersCard.layer.shadowOffset = CGSizeMake(0, 2);
    self.chaptersCard.layer.shadowRadius = 8;
    self.chaptersCard.hidden = YES;
    self.chaptersCard.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *chIconCfg = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold];
    UIImageView *chIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"text.badge.star" withConfiguration:chIconCfg]];
    chIcon.tintColor = [UIColor colorWithRed:0x63/255.0 green:0x66/255.0 blue:0xF1/255.0 alpha:1.0];
    chIcon.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *chTitle = [[UILabel alloc] init];
    chTitle.text = @"智能章节";
    chTitle.font = [UIFont systemFontOfSize:16 weight:UIFontWeightBold];
    chTitle.textColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    chTitle.translatesAutoresizingMaskIntoConstraints = NO;

    self.chaptersListStack = [[UIStackView alloc] init];
    self.chaptersListStack.axis = UILayoutConstraintAxisVertical;
    self.chaptersListStack.spacing = 14;
    self.chaptersListStack.translatesAutoresizingMaskIntoConstraints = NO;

    self.chaptersExpandButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.chaptersExpandButton setTitle:@"展开" forState:UIControlStateNormal];
    [self.chaptersExpandButton setTitleColor:[UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0] forState:UIControlStateNormal];
    self.chaptersExpandButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightRegular];
    [self.chaptersExpandButton addTarget:self action:@selector(handleToggleChaptersExpand) forControlEvents:UIControlEventTouchUpInside];
    self.chaptersExpandButton.translatesAutoresizingMaskIntoConstraints = NO;

    [self.chaptersCard addSubview:chIcon];
    [self.chaptersCard addSubview:chTitle];
    [self.chaptersCard addSubview:self.chaptersListStack];
    [self.chaptersCard addSubview:self.chaptersExpandButton];

    UIStackView *headerStack = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.noteTitleLabel, metaRow, tagsScroll, self.chaptersCard
    ]];
    headerStack.axis = UILayoutConstraintAxisVertical;
    headerStack.spacing = 10;
    headerStack.translatesAutoresizingMaskIntoConstraints = NO;
    [headerStack setCustomSpacing:14 afterView:tagsScroll];
    [container addSubview:headerStack];

    [NSLayoutConstraint activateConstraints:@[
        [headerStack.topAnchor constraintEqualToAnchor:container.topAnchor constant:18],
        [headerStack.leadingAnchor constraintEqualToAnchor:container.leadingAnchor constant:16],
        [headerStack.trailingAnchor constraintEqualToAnchor:container.trailingAnchor constant:-16],
        [headerStack.bottomAnchor constraintEqualToAnchor:container.bottomAnchor constant:-10],

        [self.sourceIconView.widthAnchor constraintEqualToConstant:15],
        [self.sourceIconView.heightAnchor constraintEqualToConstant:15],
        [self.cloudIconView.widthAnchor constraintEqualToConstant:16],
        [self.cloudIconView.heightAnchor constraintEqualToConstant:16],

        [tagsScroll.heightAnchor constraintEqualToConstant:28],
        [self.tagsStack.topAnchor constraintEqualToAnchor:tagsScroll.topAnchor],
        [self.tagsStack.bottomAnchor constraintEqualToAnchor:tagsScroll.bottomAnchor],
        [self.tagsStack.leadingAnchor constraintEqualToAnchor:tagsScroll.leadingAnchor],
        [self.tagsStack.trailingAnchor constraintEqualToAnchor:tagsScroll.trailingAnchor],
        [self.tagsStack.heightAnchor constraintEqualToAnchor:tagsScroll.heightAnchor],

        [chIcon.topAnchor constraintEqualToAnchor:self.chaptersCard.topAnchor constant:16],
        [chIcon.leadingAnchor constraintEqualToAnchor:self.chaptersCard.leadingAnchor constant:16],
        [chIcon.widthAnchor constraintEqualToConstant:20],
        [chIcon.heightAnchor constraintEqualToConstant:20],
        [chTitle.centerYAnchor constraintEqualToAnchor:chIcon.centerYAnchor],
        [chTitle.leadingAnchor constraintEqualToAnchor:chIcon.trailingAnchor constant:8],

        [self.chaptersListStack.topAnchor constraintEqualToAnchor:chTitle.bottomAnchor constant:14],
        [self.chaptersListStack.leadingAnchor constraintEqualToAnchor:self.chaptersCard.leadingAnchor constant:16],
        [self.chaptersListStack.trailingAnchor constraintEqualToAnchor:self.chaptersCard.trailingAnchor constant:-16],

        [self.chaptersExpandButton.topAnchor constraintEqualToAnchor:self.chaptersListStack.bottomAnchor constant:12],
        [self.chaptersExpandButton.centerXAnchor constraintEqualToAnchor:self.chaptersCard.centerXAnchor],
        [self.chaptersExpandButton.heightAnchor constraintEqualToConstant:26],
        [self.chaptersExpandButton.bottomAnchor constraintEqualToAnchor:self.chaptersCard.bottomAnchor constant:-10],
    ]];

    return container;
}

- (void)updateHeaderViewHeightIfNeeded {
    CGFloat w = CGRectGetWidth(self.tableView.bounds);
    if (w <= 0 || !self.detailHeaderView) { return; }
    CGSize fit = [self.detailHeaderView systemLayoutSizeFittingSize:CGSizeMake(w, UILayoutFittingCompressedSize.height)
                                      withHorizontalFittingPriority:UILayoutPriorityRequired
                                            verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGFloat h = ceil(fit.height);
    if (h > 0 && (fabs(self.detailHeaderView.frame.size.width - w) > 0.5 || fabs(self.detailHeaderView.frame.size.height - h) > 0.5)) {
        CGRect f = self.detailHeaderView.frame;
        f.size.width = w;
        f.size.height = h;
        self.detailHeaderView.frame = f;
        self.tableView.tableHeaderView = self.detailHeaderView;
    }
}

- (void)updateTabIndicatorAnimated:(BOOL)animated {
    if (self.currentTab >= (NSInteger)self.tabButtons.count) { return; }
    UIButton *active = self.tabButtons[self.currentTab];
    UIColor *inkColor = [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0];
    UIColor *mutedColor = [UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0];

    for (NSInteger i = 0; i < (NSInteger)self.tabButtons.count; i++) {
        UIButton *b = self.tabButtons[i];
        BOOL sel = (i == self.currentTab);
        b.titleLabel.font = [UIFont systemFontOfSize:16 weight:(sel ? UIFontWeightSemibold : UIFontWeightRegular)];
        [b setTitleColor:(sel ? inkColor : mutedColor) forState:UIControlStateNormal];
    }

    CGFloat targetW = 18.0;
    CGFloat targetX = CGRectGetMidX(active.frame) - targetW / 2.0;
    if (targetX <= 0) { return; }
    self.indicatorLeadingConstraint.constant = targetX;
    self.indicatorWidthConstraint.constant = targetW;
    if (animated) {
        [UIView animateWithDuration:0.2 animations:^{
            [self.view layoutIfNeeded];
        }];
    }
}

#pragma mark - Header Rendering

- (void)renderHeaderMetadata {
    self.noteTitleLabel.text = self.file.name.length > 0 ? self.file.name : @"录音详情";
    if (self.file) {
        NSString *dt = [AINoteTheme formatFullDateTimeTimestamp:self.file.recordTime];
        NSString *dur = [AINoteTheme formatCompactDurationMs:self.file.duration];
        self.metaLabel.text = [NSString stringWithFormat:@"%@  |  %@", dt, dur];

        UIImageSymbolConfiguration *iconCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightRegular];
        NSString *srcTitle = [AINoteTheme sourceTitleForFile:self.file];
        NSString *srcSymbol = @"iphone";
        if ([srcTitle isEqualToString:@"耳机"]) { srcSymbol = @"headphones"; }
        else if ([srcTitle isEqualToString:@"录音卡"]) { srcSymbol = @"rectangle.portrait"; }
        else if ([srcTitle isEqualToString:@"导入"]) { srcSymbol = @"square.and.arrow.down"; }
        else if ([srcTitle isEqualToString:@"PC"]) { srcSymbol = @"desktopcomputer"; }
        self.sourceIconView.image = [UIImage systemImageNamed:srcSymbol withConfiguration:iconCfg];
        self.cloudIconView.hidden = !(self.file.isFromCloud || self.file.status == 2 || self.file.cloudSyncStatus != 0);
    } else {
        self.metaLabel.text = @"--";
    }

    for (UIView *v in [self.tagsStack.arrangedSubviews copy]) {
        [self.tagsStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    UIButton *addTagBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [addTagBtn setTitle:@"+ 添加" forState:UIControlStateNormal];
    [addTagBtn setTitleColor:[UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0] forState:UIControlStateNormal];
    addTagBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    addTagBtn.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
    addTagBtn.layer.cornerRadius = 6;
    addTagBtn.contentEdgeInsets = UIEdgeInsetsMake(4, 9, 4, 9);
    [addTagBtn addTarget:self action:@selector(presentTagManager) forControlEvents:UIControlEventTouchUpInside];
    [self.tagsStack addArrangedSubview:addTagBtn];

    NSArray<NSString *> *tags = [AINoteTheme parseTagsJSON:self.file.tags];
    NSUInteger showCount = self.tagsExpanded ? tags.count : MIN(4, tags.count);
    for (NSUInteger i = 0; i < showCount; i++) {
        UILabel *tagLbl = [[UILabel alloc] init];
        tagLbl.text = [NSString stringWithFormat:@"  %@  ", tags[i]];
        tagLbl.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        tagLbl.textColor = [UIColor colorWithRed:0x4B/255.0 green:0x55/255.0 blue:0x63/255.0 alpha:1.0];
        tagLbl.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
        tagLbl.layer.cornerRadius = 6;
        tagLbl.layer.masksToBounds = YES;
        [tagLbl.heightAnchor constraintEqualToConstant:24].active = YES;
        [self.tagsStack addArrangedSubview:tagLbl];
    }

    if (!self.tagsExpanded && tags.count > 4) {
        UIButton *moreTagBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        [moreTagBtn setTitle:[NSString stringWithFormat:@"+%lu", (unsigned long)(tags.count - 4)] forState:UIControlStateNormal];
        [moreTagBtn setTitleColor:[UIColor colorWithRed:0x6B/255.0 green:0x72/255.0 blue:0x80/255.0 alpha:1.0] forState:UIControlStateNormal];
        moreTagBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        moreTagBtn.backgroundColor = [UIColor colorWithRed:0xF3/255.0 green:0xF4/255.0 blue:0xF6/255.0 alpha:1.0];
        moreTagBtn.layer.cornerRadius = 6;
        moreTagBtn.contentEdgeInsets = UIEdgeInsetsMake(4, 8, 4, 8);
        [moreTagBtn addTarget:self action:@selector(handleExpandTags) forControlEvents:UIControlEventTouchUpInside];
        [self.tagsStack addArrangedSubview:moreTagBtn];
    }

    [self renderChaptersCard];
    [self updateHeaderViewHeightIfNeeded];
}

- (void)renderChaptersCard {
    BOOL showCard = (self.currentTab == AINoteDetailTabTranscript && self.chapters.count > 0);
    self.chaptersCard.hidden = !showCard;
    if (!showCard) { return; }

    for (UIView *v in [self.chaptersListStack.arrangedSubviews copy]) {
        [self.chaptersListStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    NSUInteger showCount = self.chaptersExpanded ? self.chapters.count : MIN(3, self.chapters.count);
    UIColor *linkBlue = [UIColor colorWithRed:0x2D/255.0 green:0x73/255.0 blue:0xF5/255.0 alpha:1.0];

    for (NSUInteger i = 0; i < showCount; i++) {
        AINoteChapterItem *ch = self.chapters[i];
        UIView *row = [[UIView alloc] init];
        row.translatesAutoresizingMaskIntoConstraints = NO;

        NSString *ts = [self formatChapterTimestampMs:ch.startMs];
        NSAttributedString *tsAttr = [[NSAttributedString alloc]
            initWithString:ts
                attributes:@{
                    NSFontAttributeName: [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular],
                    NSForegroundColorAttributeName: linkBlue,
                    NSUnderlineStyleAttributeName: @(NSUnderlineStyleSingle),
                }];
        UIButton *tsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        tsBtn.tag = (NSInteger)i;
        [tsBtn setAttributedTitle:tsAttr forState:UIControlStateNormal];
        [tsBtn addTarget:self action:@selector(handleChapterTimestampTap:) forControlEvents:UIControlEventTouchUpInside];
        tsBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        tsBtn.translatesAutoresizingMaskIntoConstraints = NO;

        UILabel *lbl = [[UILabel alloc] init];
        lbl.text = ch.title;
        lbl.numberOfLines = 0;
        lbl.font = [UIFont systemFontOfSize:15 weight:(i == 0 ? UIFontWeightSemibold : UIFontWeightRegular)];
        lbl.textColor = (i == 0)
            ? [UIColor colorWithRed:0x11/255.0 green:0x18/255.0 blue:0x27/255.0 alpha:1.0]
            : [UIColor colorWithRed:0x37/255.0 green:0x41/255.0 blue:0x51/255.0 alpha:1.0];
        lbl.translatesAutoresizingMaskIntoConstraints = NO;

        [row addSubview:tsBtn];
        [row addSubview:lbl];

        [NSLayoutConstraint activateConstraints:@[
            [tsBtn.topAnchor constraintEqualToAnchor:row.topAnchor],
            [tsBtn.leadingAnchor constraintEqualToAnchor:row.leadingAnchor],
            [tsBtn.widthAnchor constraintEqualToConstant:64],
            [lbl.topAnchor constraintEqualToAnchor:row.topAnchor],
            [lbl.leadingAnchor constraintEqualToAnchor:tsBtn.trailingAnchor constant:10],
            [lbl.trailingAnchor constraintEqualToAnchor:row.trailingAnchor],
            [lbl.bottomAnchor constraintEqualToAnchor:row.bottomAnchor],
        ]];
        [self.chaptersListStack addArrangedSubview:row];
    }

    self.chaptersExpandButton.hidden = (self.chapters.count <= 3);
    [self.chaptersExpandButton setTitle:(self.chaptersExpanded ? @"收起" : @"展开") forState:UIControlStateNormal];
}

#pragma mark - JSON Decoders (Transcription & Summary)

- (void)applyRawTranscriptionPayload:(nullable id)payload {
    NSArray *rawList = nil;
    NSString *rawString = nil;

    if ([payload isKindOfClass:[NSArray class]]) {
        rawList = (NSArray *)payload;
    } else if ([payload isKindOfClass:[NSDictionary class]]) {
        NSDictionary *dict = (NSDictionary *)payload;
        if ([dict[@"text"] isKindOfClass:[NSString class]]) {
            rawString = dict[@"text"];
            id nested = AINoteParseJSONRecursive(rawString);
            if ([nested isKindOfClass:[NSArray class]]) { rawList = nested; }
        } else if ([dict[@"list"] isKindOfClass:[NSArray class]]) {
            rawList = dict[@"list"];
        } else if ([dict[@"segments"] isKindOfClass:[NSArray class]]) {
            rawList = dict[@"segments"];
        }
    } else if ([payload isKindOfClass:[NSString class]]) {
        rawString = (NSString *)payload;
        id parsed = AINoteParseJSONRecursive(rawString);
        if ([parsed isKindOfClass:[NSArray class]]) {
            rawList = parsed;
        } else if ([parsed isKindOfClass:[NSDictionary class]]) {
            [self applyRawTranscriptionPayload:parsed];
            return;
        }
    }

    if (rawList.count > 0) {
        NSMutableArray<AINoteParsedSegment *> *segments = [NSMutableArray array];
        for (NSUInteger i = 0; i < rawList.count; i++) {
            id entry = rawList[i];
            if (![entry isKindOfClass:[NSDictionary class]]) { continue; }
            NSDictionary *item = (NSDictionary *)entry;
            NSString *txt = item[@"transcript"] ?: item[@"text"] ?: item[@"asr"] ?: @"";
            if (![txt isKindOfClass:[NSString class]] || txt.length == 0) { continue; }

            AINoteParsedSegment *seg = [[AINoteParsedSegment alloc] init];
            seg.index = (NSInteger)i;
            seg.text = txt;
            id tr = item[@"translation"] ?: item[@"translate"];
            seg.translation = ([tr isKindOfClass:[NSString class]] && [(NSString *)tr length] > 0) ? tr : nil;
            seg.startMs = AINoteParseTimeOffsetMs(item[@"timeOffset"] ?: item[@"beginOffset"] ?: item[@"beginTime"] ?: item[@"start"]);

            id spk = item[@"speaker"] ?: item[@"speakerId"] ?: item[@"channel"];
            if ([spk isKindOfClass:[NSNumber class]]) {
                seg.speakerIndex = [spk integerValue];
                seg.speakerLabel = [NSString stringWithFormat:@"说话人%ld", (long)(seg.speakerIndex + 1)];
            } else if ([spk isKindOfClass:[NSString class]] && [(NSString *)spk length] > 0) {
                NSString *s = (NSString *)spk;
                seg.speakerLabel = s;
                NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
                NSString *digits = [[s componentsSeparatedByCharactersInSet:nonDigits] componentsJoinedByString:@""];
                seg.speakerIndex = digits.length > 0 ? MAX(0, digits.integerValue - 1) : (NSInteger)i % 4;
            } else {
                seg.speakerIndex = 0;
                seg.speakerLabel = @"说话人1";
            }
            [segments addObject:seg];
        }
        if (segments.count > 0) {
            self.parsedSegments = segments;
            self.rawTranscriptText = rawString;
            self.plainTranscriptFallback = @"";
            [self rebuildChapters];
            return;
        }
    }

    // Never display raw JSON brackets to user
    NSString *trimmed = [rawString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if (trimmed.length > 0 && ![trimmed hasPrefix:@"["] && ![trimmed hasPrefix:@"{"]) {
        self.plainTranscriptFallback = trimmed;
    }
}

- (void)applyRawSummaryPayload:(nullable id)payload {
    NSString *rawString = nil;
    NSDictionary *dict = nil;

    if ([payload isKindOfClass:[NSDictionary class]]) {
        dict = (NSDictionary *)payload;
    } else if ([payload isKindOfClass:[NSString class]]) {
        rawString = (NSString *)payload;
        id parsed = AINoteParseJSONRecursive(rawString);
        if ([parsed isKindOfClass:[NSDictionary class]]) {
            dict = (NSDictionary *)parsed;
        }
    }

    if (dict) {
        self.rawSummaryJSONText = rawString ?: @"";
        id summaryField = dict[@"summary"] ?: dict[@"content"] ?: dict[@"markdown"];
        if ([summaryField isKindOfClass:[NSString class]] && [(NSString *)summaryField length] > 0) {
            self.summaryMarkdownText = (NSString *)summaryField;
        }

        // Parse outline / chapters
        id outlineRaw = dict[@"outline"] ?: dict[@"chapters"];
        NSArray *outlineArr = nil;
        if ([outlineRaw isKindOfClass:[NSArray class]]) {
            outlineArr = outlineRaw;
        } else if ([outlineRaw isKindOfClass:[NSString class]]) {
            id parsedOutline = AINoteParseJSONRecursive((NSString *)outlineRaw);
            if ([parsedOutline isKindOfClass:[NSArray class]]) {
                outlineArr = parsedOutline;
            }
        }
        if (outlineArr.count > 0) {
            NSMutableArray<AINoteChapterItem *> *chs = [NSMutableArray array];
            for (id entry in outlineArr) {
                if (![entry isKindOfClass:[NSDictionary class]]) { continue; }
                NSDictionary *c = (NSDictionary *)entry;
                NSString *t = c[@"headline"] ?: c[@"title"] ?: c[@"summary"] ?: c[@"topic"] ?: c[@"name"] ?: @"";
                if (![t isKindOfClass:[NSString class]] || t.length == 0) { continue; }
                AINoteChapterItem *item = [[AINoteChapterItem alloc] init];
                item.startMs = AINoteParseTimeOffsetMs(c[@"start"] ?: c[@"timeOffset"] ?: c[@"beginTime"] ?: c[@"time"]);
                item.title = t;
                [chs addObject:item];
            }
            self.chapters = chs;
        }
        [self renderChaptersCard];
        [self updateHeaderViewHeightIfNeeded];
        return;
    }

    NSString *trimmed = [rawString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    if (trimmed.length > 0 && ![trimmed hasPrefix:@"{"] && ![trimmed hasPrefix:@"["]) {
        self.summaryMarkdownText = trimmed;
    }
    [self rebuildChapters];
}

- (void)rebuildChapters {
    // Only render chapters that came from summary outline JSON;
    // never fabricate fake chapters/mind-map nodes from raw transcript segments.
    [self renderChaptersCard];
    [self updateHeaderViewHeightIfNeeded];
}

- (NSArray<AINoteParsedSegment *> *)activeSegments {
    if (self.parsedSegments.count > 0) {
        return self.parsedSegments;
    }
    if (self.realtimeUtterances.count > 0) {
        NSMutableArray<AINoteParsedSegment *> *list = [NSMutableArray array];
        for (NSUInteger i = 0; i < self.realtimeUtterances.count; i++) {
            ThingAudioRecordAsrResult *u = self.realtimeUtterances[i];
            NSString *txt = u.text.length > 0 ? u.text : (u.asr ?: @"");
            if (txt.length == 0) { continue; }
            AINoteParsedSegment *seg = [[AINoteParsedSegment alloc] init];
            seg.index = (NSInteger)i;
            seg.speakerIndex = u.channel;
            seg.speakerLabel = [NSString stringWithFormat:@"说话人%d", u.channel + 1];
            seg.startMs = u.beginTime;
            seg.text = txt;
            seg.translation = u.translate.length > 0 ? u.translate : nil;
            [list addObject:seg];
        }
        return list;
    }
    return @[];
}

#pragma mark - Data Loading

- (void)loadAllDetailData {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] getRecordTransferResultDetail:self.recordId
                                                                amplitudeMaxCount:120
                                                                          success:^(ThingAudioRecordFile * _Nonnull file) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.file = file;
            NSArray<NSNumber *> *bars = [AINoteTheme parseAmplitudes:file.amplitudes maxBars:36];
            if (bars.count > 0) {
                weakSelf.capsuleWaveform.bars = bars;
            }
            [weakSelf renderHeaderMetadata];
            if (file.fileId > 0) {
                [weakSelf loadLocalContentForFileId:file.fileId];
            }
            [weakSelf prepareAudioPlayer];
        });
    } failure:^(NSError * _Nonnull error) {
        // Keep cached file model
    }];

    [[ThingAudioNoteManager sharedInstance] getActionItemsWithRecordId:self.recordId success:^(NSArray<ThingAudioActionItem *> * _Nonnull items) {
        weakSelf.actionItems = items ?: @[];
        if (weakSelf.currentTab == AINoteDetailTabSummary) {
            [weakSelf.tableView reloadData];
        }
    } failure:^(NSError * _Nonnull error) {
        // Optional action items
    }];

    [[ThingAudioNoteManager sharedInstance] getTranscriptionWithRecordId:self.recordId deviceId:self.file.deviceId success:^(id _Nullable result) {
        if (weakSelf.parsedSegments.count == 0) {
            [weakSelf applyRawTranscriptionPayload:result];
            if (weakSelf.currentTab == AINoteDetailTabTranscript) { [weakSelf.tableView reloadData]; }
        }
    } failure:^(NSError * _Nonnull error) {
        // Optional cloud fallback
    }];

    [[ThingAudioNoteManager sharedInstance] getSummaryWithRecordId:self.recordId deviceId:self.file.deviceId success:^(id _Nullable result) {
        if (weakSelf.summaryMarkdownText.length == 0) {
            [weakSelf applyRawSummaryPayload:result];
            if (weakSelf.currentTab != AINoteDetailTabTranscript) { [weakSelf.tableView reloadData]; }
        }
    } failure:^(NSError * _Nonnull error) {
        // Optional cloud fallback
    }];
}

- (void)loadLocalContentForFileId:(long long)fileId {
    __weak typeof(self) weakSelf = self;
    ThingAudioDetectManagerNative *native = [ThingAudioDetectManagerNative sharedInstance];

    ThingAudioRecordAsrsParams *asrParams = [[ThingAudioRecordAsrsParams alloc] init];
    asrParams.fileId = @(fileId);
    [native getRecordTransferRealTimeResult:asrParams success:^(NSArray<ThingAudioRecordAsrResult *> * _Nonnull list) {
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.realtimeUtterances = list ?: @[];
            [weakSelf rebuildChapters];
            [weakSelf.tableView reloadData];
        });
    } failure:^(NSError * _Nonnull error) {
        // Ignore
    }];

    [native getRecordTransferRecognizeResult:fileId success:^(NSString * _Nonnull text) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (text.length > 0) {
                [weakSelf applyRawTranscriptionPayload:text];
                [weakSelf.tableView reloadData];
            }
        });
    } failure:^(NSError * _Nonnull error) {
        // Ignore
    }];

    [native getRecordTransferSummaryResult:fileId success:^(NSString * _Nonnull text) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (text.length > 0) {
                [weakSelf applyRawSummaryPayload:text];
                [weakSelf.tableView reloadData];
            }
        });
    } failure:^(NSError * _Nonnull error) {
        // Ignore
    }];
}

- (void)loadTemplatesAndTags {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioConfigurationManager sharedInstance] getRecommendedSummaryTemplatesWithSuccess:^(NSArray<ThingAudioSummaryTemplateCategory *> * _Nonnull categories) {
        weakSelf.templateCategories = categories ?: @[];
    } failure:^(NSError * _Nonnull error) {
        // Optional templates
    }];
    [[ThingAudioNoteManager sharedInstance] getTagHistoryWithSuccess:^(NSArray<NSString *> * _Nonnull tags) {
        weakSelf.tagHistory = tags ?: @[];
    } failure:^(NSError * _Nonnull error) {
        // Optional tag history
    }];
}

#pragma mark - Audio Player

- (void)prepareAudioPlayer {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioShareManager sharedInstance] getPlayableAudioURLWithRecordId:self.recordId success:^(NSURL * _Nonnull audioURL) {
        if (AINoteIsTemporaryAudioPath(audioURL.path)) {
            weakSelf.safeAudioPath = audioURL.path;
        } else {
            weakSelf.safeAudioPath = nil;
        }
        [weakSelf initPlayerWithURL:audioURL];
    } failure:^(NSError * _Nonnull error) {
        if (weakSelf.file.filePath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:weakSelf.file.filePath]) {
            [weakSelf initPlayerWithURL:[NSURL fileURLWithPath:weakSelf.file.filePath]];
        } else {
            weakSelf.audioReady = NO;
            [weakSelf updateCapsuleIcon];
        }
    }];
}

- (void)initPlayerWithURL:(NSURL *)url {
    [self stopPlayTimer];
    self.audioPlayer.delegate = nil;
    [self.audioPlayer stop];
    self.audioPlayer = nil;
    NSError *err = nil;
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:&err];
    if (!player || err) {
        self.audioReady = NO;
        [self updateCapsuleIcon];
        return;
    }
    player.enableRate = YES;
    player.rate = self.playbackRate;
    player.delegate = self;
    [player prepareToPlay];
    self.audioPlayer = player;
    self.audioReady = YES;
    [self updateCapsuleIcon];
}

- (void)updateCapsuleIcon {
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightSemibold];
    NSString *name = @"icloud.and.arrow.down";
    if (self.audioReady) {
        name = self.audioPlayer.isPlaying ? @"pause.fill" : @"play.fill";
    }
    [self.capsuleActionButton setImage:[UIImage systemImageNamed:name withConfiguration:cfg] forState:UIControlStateNormal];
}

- (void)handleCapsuleAction {
    if (!self.audioReady || !self.audioPlayer) {
        [[ThingAudioCloudSyncManager sharedInstance] downloadAudioWithRecordId:self.recordId];
        [self showToast:@"已开始下载云端音频"];
        [self prepareAudioPlayer];
        return;
    }
    if (self.audioPlayer.isPlaying) {
        [self.audioPlayer pause];
        [self stopPlayTimer];
    } else {
        [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
        [self.audioPlayer play];
        [self startPlayTimer];
    }
    [self updateCapsuleIcon];
}

- (void)seekAudioToRatio:(CGFloat)ratio {
    if (!self.audioPlayer || self.audioPlayer.duration <= 0) { return; }
    self.audioPlayer.currentTime = self.audioPlayer.duration * ratio;
    self.capsuleWaveform.progress = ratio;
}

- (void)seekAudioToMs:(long long)startMs {
    if (!self.audioPlayer || self.audioPlayer.duration <= 0) {
        [self showToast:@"音频尚未就绪，请先点击顶部下载"];
        return;
    }
    NSTimeInterval target = MIN(self.audioPlayer.duration, MAX(0, startMs / 1000.0));
    self.audioPlayer.currentTime = target;
    self.capsuleWaveform.progress = (CGFloat)(target / self.audioPlayer.duration);
    if (!self.audioPlayer.isPlaying) {
        [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
        [self.audioPlayer play];
        [self startPlayTimer];
        [self updateCapsuleIcon];
    }
}

- (void)startPlayTimer {
    if (self.playTimer) { return; }
    __weak typeof(self) weakSelf = self;
    self.playTimer = [NSTimer scheduledTimerWithTimeInterval:0.15 repeats:YES block:^(NSTimer * _Nonnull timer) {
        if (!weakSelf.audioPlayer || weakSelf.audioPlayer.duration <= 0) { return; }
        weakSelf.capsuleWaveform.progress = (CGFloat)(weakSelf.audioPlayer.currentTime / weakSelf.audioPlayer.duration);
    }];
}

- (void)stopPlayTimer {
    [self.playTimer invalidate];
    self.playTimer = nil;
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    [self stopPlayTimer];
    self.capsuleWaveform.progress = 0;
    [self updateCapsuleIcon];
}

#pragma mark - Actions & Bottom Sheets

- (void)handleBack {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)handleTabButtonTap:(UIButton *)sender {
    self.currentTab = (AINoteDetailTab)sender.tag;
    [self updateTabIndicatorAnimated:YES];
    [self renderChaptersCard];
    [self updateHeaderViewHeightIfNeeded];
    [self.tableView reloadData];
}

- (void)handleExpandTags {
    self.tagsExpanded = YES;
    [self renderHeaderMetadata];
}

- (void)handleToggleChaptersExpand {
    self.chaptersExpanded = !self.chaptersExpanded;
    [self renderChaptersCard];
    [self updateHeaderViewHeightIfNeeded];
}

- (void)handleChapterTimestampTap:(UIButton *)sender {
    NSInteger idx = sender.tag;
    if (idx >= 0 && idx < (NSInteger)self.chapters.count) {
        [self seekAudioToMs:self.chapters[idx].startMs];
    }
}

- (void)presentGenerateSheetWithTemplateStep:(BOOL)openTemplateStep taskType:(NSInteger)taskType {
    __weak typeof(self) weakSelf = self;
    [AINoteGenerateSheetViewController presentFromViewController:self
                                             initialTemplateStep:openTemplateStep
                                              templateCategories:self.templateCategories
                                                       onConfirm:^(AINoteGenerateOptions * _Nonnull options) {
        [weakSelf triggerProcessTaskType:taskType options:options];
    }];
}

- (void)handleMoreMenu {
    BOOL hasTranscript = ([self activeSegments].count > 0 || self.plainTranscriptFallback.length > 0);
    __weak typeof(self) weakSelf = self;
    [AINoteMoreSheetViewController presentFromViewController:self
                                                canTranslate:hasTranscript
                                              onSelectAction:^(AINoteMoreAction action) {
        switch (action) {
            case AINoteMoreActionShareLink:
                [weakSelf createShareLink];
                break;
            case AINoteMoreActionExport:
                [weakSelf presentExportSheet];
                break;
            case AINoteMoreActionMoveFolder:
                [weakSelf presentMoveFolderSheet];
                break;
            case AINoteMoreActionEdit:
                if (weakSelf.currentTab == AINoteDetailTabSummary) {
                    [weakSelf presentEditSummaryDialog];
                } else {
                    [weakSelf presentEditTranscriptDialogAtIndex:-1];
                }
                break;
            case AINoteMoreActionFindReplace:
                [weakSelf presentFindReplaceDialog];
                break;
            case AINoteMoreActionTranslate:
                if (hasTranscript) {
                    [weakSelf triggerProcessTaskType:2 options:nil];
                } else {
                    [weakSelf showToast:@"请先生成转写内容"];
                }
                break;
            case AINoteMoreActionRetranscribe:
                [weakSelf presentGenerateSheetWithTemplateStep:NO taskType:0];
                break;
            case AINoteMoreActionResummarize:
                [weakSelf presentGenerateSheetWithTemplateStep:YES taskType:1];
                break;
            case AINoteMoreActionRemoveLocalAudio:
                [weakSelf confirmRemoveLocalAudio];
                break;
            case AINoteMoreActionDelete:
                [weakSelf confirmDeleteRecord];
                break;
        }
    }];
}

- (void)triggerProcessTaskType:(NSInteger)taskType options:(nullable AINoteGenerateOptions *)options {
    if (!self.file || self.file.fileId <= 0) {
        [self showToast:@"文件尚未就绪"];
        return;
    }
    ThingAudioRecordUploadFileParams *params = [[ThingAudioRecordUploadFileParams alloc] init];
    params.fileId = self.file.fileId;
    params.recordId = self.recordId;
    if (options.templateCode.length > 0) {
        params.templateCode = options.templateCode;
    }
    __weak typeof(self) weakSelf = self;
    [[ThingAudioDetectManagerNative sharedInstance] processRecordTransferResult:params
                                                                       taskType:taskType
                                                                       progress:nil
                                                                        success:^{
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:@"已提交 AI 生成任务"];
            [weakSelf loadAllDetailData];
        });
    } failure:^(NSError * _Nonnull error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf showToast:error.localizedDescription ?: @"任务提交失败"];
        });
    }];
}

- (void)presentFindReplaceDialog {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"查找替换"
                                                                   message:(self.currentTab == AINoteDetailTabSummary ? @"在总结中查找并替换文本" : @"在转写中查找并替换文本")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"查找内容";
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"替换为";
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"全部替换" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *findText = alert.textFields[0].text ?: @"";
        NSString *replaceText = alert.textFields[1].text ?: @"";
        if (findText.length == 0) { return; }

        if (weakSelf.currentTab == AINoteDetailTabSummary && weakSelf.summaryMarkdownText.length > 0) {
            NSString *updated = [weakSelf.summaryMarkdownText stringByReplacingOccurrencesOfString:findText withString:replaceText];
            weakSelf.summaryMarkdownText = updated;
            ThingAudioSummaryEditRequest *req = [[ThingAudioSummaryEditRequest alloc] init];
            req.recordId = weakSelf.recordId;
            req.fileId = weakSelf.file.fileId;
            req.content = updated;
            req.scope = ThingAudioSaveScopeLocalAndCloud;
            [[ThingAudioNoteManager sharedInstance] updateSummaryWithRequest:req completion:^(ThingAudioSaveResult * _Nonnull result) {
                [weakSelf.tableView reloadData];
                [weakSelf showToast:@"已替换并保存"];
            }];
        } else {
            NSInteger count = 0;
            NSMutableArray<AINoteParsedSegment *> *mut = [[weakSelf activeSegments] mutableCopy];
            for (AINoteParsedSegment *s in mut) {
                if ([s.text containsString:findText]) {
                    s.text = [s.text stringByReplacingOccurrencesOfString:findText withString:replaceText];
                    count++;
                }
            }
            weakSelf.parsedSegments = mut;
            [weakSelf.tableView reloadData];
            [weakSelf showToast:count > 0 ? [NSString stringWithFormat:@"已替换 %ld 处", (long)count] : @"未找到匹配内容"];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirmRemoveLocalAudio {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"移除本地音频"
                                                                   message:@"仅清除本地缓存音频，云端录音与转写内容仍会保留。"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"移除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        if (AINoteIsTemporaryAudioPath(weakSelf.safeAudioPath)) {
            [[ThingAudioShareManager sharedInstance] cleanupPlayableAudioSafePath:weakSelf.safeAudioPath
                                                                         recordId:weakSelf.recordId
                                                                          success:nil
                                                                          failure:nil];
            weakSelf.safeAudioPath = nil;
        }
        [weakSelf.audioPlayer stop];
        weakSelf.audioPlayer = nil;
        weakSelf.audioReady = NO;
        [weakSelf updateCapsuleIcon];
        [weakSelf showToast:@"已移除本地缓存音频"];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)confirmDeleteRecord {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"删除录音"
                                                                   message:@"确定将该录音移至回收站吗？"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        if (weakSelf.recordId.length > 0) {
            [[ThingAudioNoteManager sharedInstance] moveFilesToRecycleBinWithRecordIds:@[weakSelf.recordId]
                                                                               success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
                [weakSelf.navigationController popViewControllerAnimated:YES];
            } failure:^(NSError * _Nonnull error) {
                [weakSelf showToast:error.localizedDescription ?: @"删除失败"];
            }];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentEditTranscriptDialogAtIndex:(NSInteger)index {
    NSArray<AINoteParsedSegment *> *segs = [self activeSegments];
    NSString *initial = @"";
    if (index >= 0 && index < (NSInteger)segs.count) {
        initial = segs[index].text ?: @"";
    } else {
        initial = self.plainTranscriptFallback ?: @"";
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:index >= 0 ? @"编辑单句转写" : @"编辑转写内容"
                                                                   message:@"保存后将同步到本地与云端"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.text = initial;
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *text = alert.textFields.firstObject.text ?: @"";
        ThingAudioTranscriptionEditItem *item = [[ThingAudioTranscriptionEditItem alloc] init];
        item.index = MAX(0, index);
        item.transcript = text;
        ThingAudioTranscriptionEditRequest *req = [[ThingAudioTranscriptionEditRequest alloc] init];
        req.recordId = weakSelf.recordId;
        req.fileId = weakSelf.file.fileId;
        req.deviceId = weakSelf.file.deviceId;
        req.items = @[item];
        req.fullLocalText = (index < 0) ? text : nil;
        req.scope = ThingAudioSaveScopeLocalAndCloud;
        [[ThingAudioNoteManager sharedInstance] updateTranscriptionWithRequest:req completion:^(ThingAudioSaveResult * _Nonnull result) {
            if (index >= 0 && index < (NSInteger)segs.count) {
                NSMutableArray *mut = [segs mutableCopy];
                AINoteParsedSegment *s = mut[index];
                s.text = text;
                weakSelf.parsedSegments = mut;
            } else {
                weakSelf.plainTranscriptFallback = text;
            }
            [weakSelf.tableView reloadData];
            [weakSelf showToast:result.cloudSaved ? @"已保存到本地和云端" : @"已保存到本地（待云端同步）"];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentEditSummaryDialog {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"编辑 AI 总结"
                                                                   message:@"保存后将同步到本地与云端"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.text = self.summaryMarkdownText ?: @"";
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *content = alert.textFields.firstObject.text ?: @"";
        ThingAudioSummaryEditRequest *req = [[ThingAudioSummaryEditRequest alloc] init];
        req.recordId = weakSelf.recordId;
        req.fileId = weakSelf.file.fileId;
        req.content = content;
        req.scope = ThingAudioSaveScopeLocalAndCloud;
        [[ThingAudioNoteManager sharedInstance] updateSummaryWithRequest:req completion:^(ThingAudioSaveResult * _Nonnull result) {
            weakSelf.summaryMarkdownText = content;
            [weakSelf.tableView reloadData];
            [weakSelf showToast:result.cloudSaved ? @"总结已保存到本地和云端" : @"总结已保存到本地（待云端同步）"];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentTagManager {
    NSArray<NSString *> *currentTags = [AINoteTheme parseTagsJSON:self.file.tags];
    NSString *hint = self.tagHistory.count > 0
        ? [NSString stringWithFormat:@"常用：%@", [self.tagHistory componentsJoinedByString:@"、"]]
        : @"输入新标签名称";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"标签管理"
                                                                   message:[NSString stringWithFormat:@"当前标签：%@\n%@", currentTags.count ? [currentTags componentsJoinedByString:@" "] : @"无", hint]
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull tf) {
        tf.placeholder = @"输入要添加的标签";
    }];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"添加" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        NSString *tag = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (tag.length == 0) { return; }
        ThingAudioRecordUpdateRecordTagsParams *params = [[ThingAudioRecordUpdateRecordTagsParams alloc] init];
        params.recordId = weakSelf.recordId;
        params.bizType = 0;
        params.tags = @[tag];
        [[ThingAudioDetectManagerNative sharedInstance] updateRecordTagResult:params success:^{
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf showToast:@"标签已添加"];
                [weakSelf loadAllDetailData];
            });
        } failure:^(NSError * _Nonnull error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [weakSelf showToast:error.localizedDescription ?: @"添加失败"];
            });
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)createShareLink {
    ThingAudioLinkShareConfig *cfg = [[ThingAudioLinkShareConfig alloc] init];
    cfg.recordId = self.recordId;
    cfg.shareTypes = @[@"summary", @"transcript"];
    cfg.expireTime = 7 * 86400;
    cfg.shareStatus = 1;
    __weak typeof(self) weakSelf = self;
    [[ThingAudioShareManager sharedInstance] createOrUpdateShareLinkWithConfig:cfg success:^(ThingAudioShareLinkResult * _Nonnull result) {
        [UIPasteboard generalPasteboard].string = result.link;
        [weakSelf showToast:@"分享链接已复制"];
    } failure:^(NSError * _Nonnull error) {
        [weakSelf showToast:error.localizedDescription ?: @"创建分享链接失败"];
    }];
}

- (void)presentExportSheet {
    __weak typeof(self) weakSelf = self;
    NSArray<NSDictionary *> *formats = @[
        @{@"title": @"PDF 文档", @"icon": @"doc.richtext", @"format": @(ThingAudioExportFormatPDF)},
        @{@"title": @"Word (DOCX)", @"icon": @"doc.text", @"format": @(ThingAudioExportFormatDOCX)},
        @{@"title": @"Markdown (MD)", @"icon": @"doc.plaintext", @"format": @(ThingAudioExportFormatMarkdown)},
        @{@"title": @"长图 (JPG)", @"icon": @"photo", @"format": @(ThingAudioExportFormatJPG)},
    ];
    NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
    for (NSDictionary *f in formats) {
        [items addObject:[AINativeSelectionItem itemWithTitle:f[@"title"] iconName:f[@"icon"] selected:NO handler:^{
            ThingAudioExportRequest *req = [[ThingAudioExportRequest alloc] init];
            req.recordId = weakSelf.recordId;
            req.deviceId = weakSelf.file.deviceId;
            req.exportType = (weakSelf.currentTab == AINoteDetailTabSummary)
                ? ThingAudioExportContentTypeSummary
                : ThingAudioExportContentTypeTranscription;
            req.format = (ThingAudioExportFormat)[f[@"format"] integerValue];
            req.speakerLabel = YES;
            req.paragraphTime = YES;
            [[ThingAudioShareManager sharedInstance] exportDocumentWithRequest:req success:^(ThingAudioExportResult * _Nonnull result) {
                if (result.downloadUrl.length > 0) {
                    [UIPasteboard generalPasteboard].string = result.downloadUrl;
                    [weakSelf showToast:@"导出下载链接已复制"];
                } else {
                    [weakSelf showToast:@"导出任务已提交"];
                }
            } failure:^(NSError * _Nonnull error) {
                [weakSelf showToast:error.localizedDescription ?: @"导出失败"];
            }];
        }]];
    }
    [AINativeSelectionPopup presentSheetFromViewController:self title:@"导出文档格式" subtitle:nil items:items];
}

- (void)presentMoveFolderSheet {
    __weak typeof(self) weakSelf = self;
    [[ThingAudioNoteManager sharedInstance] getCategoryOverviewWithSuccess:^(ThingAudioRecordCategoryOverviewResult * _Nonnull overview) {
        NSMutableArray<AINativeSelectionItem *> *items = [NSMutableArray array];
        [items addObject:[AINativeSelectionItem itemWithTitle:@"未分类" iconName:@"folder" selected:NO handler:^{
            [[ThingAudioNoteManager sharedInstance] moveFilesToFolderWithRecordIds:@[weakSelf.recordId] targetFolderId:nil success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
                [weakSelf showToast:@"已移至未分类"];
            } failure:^(NSError * _Nonnull error) {
                [weakSelf showToast:error.localizedDescription ?: @"移动失败"];
            }];
        }]];
        for (ThingAudioRecordCategoryOverviewFolderCountItem *f in overview.folders) {
            if ([f.folderId isEqualToString:ThingAudioRecordFolderIdUnfiled] ||
                [f.folderId isEqualToString:ThingAudioRecordFolderIdRecycleBin]) { continue; }
            [items addObject:[AINativeSelectionItem itemWithTitle:(f.folderName ?: @"文件夹") iconName:@"folder" selected:NO handler:^{
                [[ThingAudioNoteManager sharedInstance] moveFilesToFolderWithRecordIds:@[weakSelf.recordId] targetFolderId:f.folderId success:^(ThingAudioRecordFolderOperateResult * _Nonnull result) {
                    [weakSelf showToast:[NSString stringWithFormat:@"已移至 %@", f.folderName ?: @"文件夹"]];
                } failure:^(NSError * _Nonnull error) {
                    [weakSelf showToast:error.localizedDescription ?: @"移动失败"];
                }];
            }]];
        }
        [AINativeSelectionPopup presentSheetFromViewController:weakSelf title:@"移动到文件夹" subtitle:nil items:items];
    } failure:^(NSError * _Nonnull error) {
        [weakSelf showToast:error.localizedDescription ?: @"获取文件夹失败"];
    }];
}

#pragma mark - Speaker Palette & Formatting

- (void)speakerColorsForIndex:(NSInteger)index bg:(UIColor * _Nonnull * _Nonnull)outBg text:(UIColor * _Nonnull * _Nonnull)outText {
    static NSArray<NSArray<UIColor *> *> *pairs = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        pairs = @[
            @[[UIColor colorWithRed:0xFF/255.0 green:0xF0/255.0 blue:0xDC/255.0 alpha:1.0], [UIColor colorWithRed:0xE0/255.0 green:0x7B/255.0 blue:0x20/255.0 alpha:1.0]],
            @[[UIColor colorWithRed:0xE4/255.0 green:0xF7/255.0 blue:0xE8/255.0 alpha:1.0], [UIColor colorWithRed:0x2F/255.0 green:0xA8/255.0 blue:0x4F/255.0 alpha:1.0]],
            @[[UIColor colorWithRed:0xEA/255.0 green:0xF0/255.0 blue:0xFF/255.0 alpha:1.0], [UIColor colorWithRed:0x3B/255.0 green:0x6B/255.0 blue:0xF5/255.0 alpha:1.0]],
            @[[UIColor colorWithRed:0xF4/255.0 green:0xEC/255.0 blue:0xFF/255.0 alpha:1.0], [UIColor colorWithRed:0x82/255.0 green:0x47/255.0 blue:0xE5/255.0 alpha:1.0]],
        ];
    });
    NSArray<UIColor *> *pair = pairs[labs(index) % pairs.count];
    *outBg = pair[0];
    *outText = pair[1];
}

- (NSString *)formatChapterTimestampMs:(long long)ms {
    if (ms < 0) { ms = 0; }
    long long s = ms / 1000;
    return [NSString stringWithFormat:@"%lld:%02lld:%02lld", s / 3600, (s % 3600) / 60, s % 60];
}

- (NSString *)formatUtteranceTimestampMs:(long long)ms {
    if (ms < 0) { ms = 0; }
    long long s = ms / 1000;
    return [NSString stringWithFormat:@"%02lld:%02lld:%02lld", s / 3600, (s % 3600) / 60, s % 60];
}

- (BOOL)hasMindMapContent {
    if (self.summaryMarkdownText.length == 0) {
        return NO;
    }
    if (self.file && self.file.summary != 3 && self.file.summary != 0) {
        // Only show mind map once summary is completed (or legacy summary=0 with existing content).
        return NO;
    }
    return (AINoteBuildMindMapTree(self.summaryMarkdownText, self.file.name) != nil);
}

- (BOOL)isCurrentTabEmpty {
    if (self.currentTab == AINoteDetailTabTranscript) {
        return ([self activeSegments].count == 0 && self.plainTranscriptFallback.length == 0);
    }
    if (self.currentTab == AINoteDetailTabSummary) {
        return (self.summaryMarkdownText.length == 0 && self.actionItems.count == 0);
    }
    return ![self hasMindMapContent];
}

#pragma mark - UITableViewDataSource / Delegate

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    if (self.currentTab == AINoteDetailTabSummary && ![self isCurrentTabEmpty]) {
        return self.actionItems.count > 0 ? 2 : 1;
    }
    return 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if ([self isCurrentTabEmpty]) {
        return 1;
    }
    if (self.currentTab == AINoteDetailTabTranscript) {
        NSArray *segs = [self activeSegments];
        return segs.count > 0 ? (NSInteger)segs.count : 1;
    }
    if (self.currentTab == AINoteDetailTabSummary) {
        return (section == 0) ? 1 : (NSInteger)self.actionItems.count;
    }
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.currentTab == AINoteDetailTabSummary && section == 1 && ![self isCurrentTabEmpty]) {
        return @"行动项";
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isCurrentTabEmpty]) {
        UITableViewCell *emptyCell = [tableView dequeueReusableCellWithIdentifier:@"AIEmptyCell"];
        AINoteAIEmptyView *emptyView = nil;
        if (!emptyCell) {
            emptyCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"AIEmptyCell"];
            emptyCell.backgroundColor = UIColor.whiteColor;
            emptyCell.selectionStyle = UITableViewCellSelectionStyleNone;
            emptyView = [[AINoteAIEmptyView alloc] init];
            emptyView.tag = 9001;
            emptyView.translatesAutoresizingMaskIntoConstraints = NO;
            [emptyCell.contentView addSubview:emptyView];
            [NSLayoutConstraint activateConstraints:@[
                [emptyView.topAnchor constraintEqualToAnchor:emptyCell.contentView.topAnchor constant:24],
                [emptyView.bottomAnchor constraintEqualToAnchor:emptyCell.contentView.bottomAnchor constant:-24],
                [emptyView.leadingAnchor constraintEqualToAnchor:emptyCell.contentView.leadingAnchor],
                [emptyView.trailingAnchor constraintEqualToAnchor:emptyCell.contentView.trailingAnchor],
            ]];
        } else {
            emptyView = [emptyCell.contentView viewWithTag:9001];
        }

        __weak typeof(self) weakSelf = self;
        if (self.currentTab == AINoteDetailTabTranscript) {
            emptyView.messageLabel.text = @"将录音内容转写为文字";
            emptyView.generateButton.hidden = NO;
            [emptyView.generateButton setTitle:@"生成" forState:UIControlStateNormal];
            emptyView.onGenerateTap = ^{
                [weakSelf presentGenerateSheetWithTemplateStep:NO taskType:0];
            };
        } else if (self.currentTab == AINoteDetailTabSummary) {
            emptyView.messageLabel.text = @"将转写内容生成总结";
            emptyView.generateButton.hidden = NO;
            [emptyView.generateButton setTitle:@"生成" forState:UIControlStateNormal];
            emptyView.onGenerateTap = ^{
                [weakSelf presentGenerateSheetWithTemplateStep:NO taskType:1];
            };
        } else {
            int summaryStatus = self.file ? self.file.summary : 1;
            int transferStatus = self.file ? self.file.transfer : 0;
            if (summaryStatus == 2 || transferStatus == 1) {
                emptyView.messageLabel.text = @"正在生成思维导图…";
                emptyView.generateButton.hidden = YES;
                emptyView.onGenerateTap = nil;
            } else if (summaryStatus == 4) {
                emptyView.messageLabel.text = @"生成思维导图失败请重试";
                emptyView.generateButton.hidden = NO;
                [emptyView.generateButton setTitle:@"重新生成" forState:UIControlStateNormal];
                emptyView.onGenerateTap = ^{
                    [weakSelf presentGenerateSheetWithTemplateStep:YES taskType:1];
                };
            } else if (summaryStatus == 3 && self.summaryMarkdownText.length == 0) {
                emptyView.messageLabel.text = @"思维导图内容为空，请重新总结";
                emptyView.generateButton.hidden = NO;
                [emptyView.generateButton setTitle:@"重新总结" forState:UIControlStateNormal];
                emptyView.onGenerateTap = ^{
                    [weakSelf presentGenerateSheetWithTemplateStep:YES taskType:1];
                };
            } else {
                emptyView.messageLabel.text = @"将总结内容生成思维导图";
                emptyView.generateButton.hidden = NO;
                [emptyView.generateButton setTitle:@"生成" forState:UIControlStateNormal];
                emptyView.onGenerateTap = ^{
                    [weakSelf presentGenerateSheetWithTemplateStep:YES taskType:1];
                };
            }
        }
        return emptyCell;
    }

    if (self.currentTab == AINoteDetailTabTranscript) {
        NSArray<AINoteParsedSegment *> *segs = [self activeSegments];
        if (segs.count > 0) {
            AINoteDetailUtteranceCell *cell = [tableView dequeueReusableCellWithIdentifier:@"DetailUtteranceCell" forIndexPath:indexPath];
            AINoteParsedSegment *s = segs[indexPath.row];
            UIColor *bg = nil, *fg = nil;
            [self speakerColorsForIndex:s.speakerIndex bg:&bg text:&fg];
            [cell configureWithSpeaker:s.speakerLabel
                        speakerBgColor:bg
                      speakerTextColor:fg
                             timestamp:[self formatUtteranceTimestampMs:s.startMs]
                                  body:s.text
                           translation:s.translation];
            __weak typeof(self) weakSelf = self;
            cell.onTapTime = ^{
                [weakSelf seekAudioToMs:s.startMs];
            };
            return cell;
        }
    }

    if (self.currentTab == AINoteDetailTabSummary && indexPath.section == 1) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ActionItemCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ActionItemCell"];
            cell.backgroundColor = UIColor.whiteColor;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.numberOfLines = 0;
            cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
        }
        ThingAudioActionItem *item = self.actionItems[indexPath.row];
        BOOL done = (item.taskStatus == ThingAudioActionItemTaskStatusCompleted);
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
        cell.imageView.image = [UIImage systemImageNamed:done ? @"checkmark.circle.fill" : @"circle" withConfiguration:cfg];
        cell.imageView.tintColor = done ? [AINoteTheme successColor] : [AINoteTheme primaryColor];
        cell.textLabel.text = item.title;
        cell.textLabel.textColor = done ? [AINoteTheme textDisabledColor] : [AINoteTheme textPrimaryColor];
        cell.detailTextLabel.text = item.bindStatus == ThingAudioActionItemBindStatusBound ? @"已关联 AI 待办" : nil;
        return cell;
    }

    if (self.currentTab == AINoteDetailTabMindMap) {
        UITableViewCell *mapCell = [tableView dequeueReusableCellWithIdentifier:@"MindMapCanvasCell"];
        AINoteMindMapView *mapView = nil;
        if (!mapCell) {
            mapCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"MindMapCanvasCell"];
            mapCell.backgroundColor = UIColor.whiteColor;
            mapCell.selectionStyle = UITableViewCellSelectionStyleNone;
            mapView = [[AINoteMindMapView alloc] init];
            mapView.tag = 9002;
            mapView.translatesAutoresizingMaskIntoConstraints = NO;
            [mapCell.contentView addSubview:mapView];
            CGFloat mapH = MAX(420.0, CGRectGetHeight(self.view.bounds) - 240.0);
            NSLayoutConstraint *heightConstraint = [mapView.heightAnchor constraintEqualToConstant:mapH];
            heightConstraint.priority = UILayoutPriorityDefaultHigh;
            [NSLayoutConstraint activateConstraints:@[
                [mapView.topAnchor constraintEqualToAnchor:mapCell.contentView.topAnchor],
                [mapView.bottomAnchor constraintEqualToAnchor:mapCell.contentView.bottomAnchor],
                [mapView.leadingAnchor constraintEqualToAnchor:mapCell.contentView.leadingAnchor],
                [mapView.trailingAnchor constraintEqualToAnchor:mapCell.contentView.trailingAnchor],
                heightConstraint,
            ]];
        } else {
            mapView = [mapCell.contentView viewWithTag:9002];
        }
        [mapView updateWithSummaryMarkdown:self.summaryMarkdownText fallbackTitle:self.file.name];
        return mapCell;
    }

    // Rendered Markdown Summary or Plain Transcript fallback
    UITableViewCell *textCell = [tableView dequeueReusableCellWithIdentifier:@"MarkdownBodyCell"];
    if (!textCell) {
        textCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"MarkdownBodyCell"];
        textCell.backgroundColor = UIColor.whiteColor;
        textCell.selectionStyle = UITableViewCellSelectionStyleNone;
        textCell.textLabel.numberOfLines = 0;
    }
    if (self.currentTab == AINoteDetailTabSummary) {
        textCell.textLabel.attributedText = AINoteRenderMarkdownAttributed(self.summaryMarkdownText);
    } else {
        textCell.textLabel.attributedText = AINoteRenderMarkdownAttributed(self.plainTranscriptFallback);
    }
    return textCell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if ([self isCurrentTabEmpty]) { return; }
    if (self.currentTab == AINoteDetailTabTranscript && [self activeSegments].count > 0) {
        [self presentEditTranscriptDialogAtIndex:indexPath.row];
    } else if (self.currentTab == AINoteDetailTabSummary && indexPath.section == 1) {
        ThingAudioActionItem *item = self.actionItems[indexPath.row];
        ThingAudioActionItemTaskStatus next = (item.taskStatus == ThingAudioActionItemTaskStatusCompleted)
            ? ThingAudioActionItemTaskStatusNotStarted
            : ThingAudioActionItemTaskStatusCompleted;
        ThingAudioUpdateActionItemStatusRequest *req = [[ThingAudioUpdateActionItemStatusRequest alloc] init];
        req.recordId = self.recordId;
        req.actionItemId = item.actionItemId;
        req.taskStatus = next;
        __weak typeof(self) weakSelf = self;
        [[ThingAudioNoteManager sharedInstance] updateActionItemStatusWithRequest:req success:^(BOOL succeeded) {
            item.taskStatus = next;
            [weakSelf.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        } failure:^(NSError * _Nonnull error) {
            [weakSelf showToast:error.localizedDescription ?: @"更新失败"];
        }];
    }
}

#pragma mark - ThingAudioRecordSyncManagerDelegate

- (void)uploadStatusResult:(ThingFileUpdateStatusResult *)result {
    for (ThingFileUpdateStatusItem *item in result.items) {
        if ([item.recordId isEqualToString:self.recordId]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self loadAllDetailData];
            });
            break;
        }
    }
}

#pragma mark - Helpers

- (void)showToast:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:alert animated:YES completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [alert dismissViewControllerAnimated:YES completion:nil];
    });
}

@end
