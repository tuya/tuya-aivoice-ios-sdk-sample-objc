//
//  AITranslateHistoryDetailViewController.m
//  AIVoiceDemo
//

#import "AITranslateHistoryDetailViewController.h"
#import "AITranslateStyle.h"
#import "AITranslateService.h"
#import "NativeAudioWaveformView.h"
#import <AVFAudio/AVFAudio.h>

@interface AITranslateHistoryDetailViewController () <AVAudioPlayerDelegate>

@property (nonatomic, strong) UIScrollView *scrollView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) UIView *playerCard;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UISlider *scrubber;
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) NativeAudioWaveformView *waveformView;
@property (nonatomic, strong) UIStackView *transcriptStack;
@property (nonatomic, strong) UIButton *sendToNoteButton;

@property (nonatomic, strong, nullable) ThingAudioRecordTranslateFile *detailFile;
@property (nonatomic, copy) NSArray<ThingAudioRecordAsrResult *> *sentences;
@property (nonatomic, strong, nullable) AVAudioPlayer *audioPlayer;
@property (nonatomic, strong, nullable) NSTimer *progressTimer;

@end

@implementation AITranslateHistoryDetailViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [AITranslateStyle recordTypeDisplayName:self.translateFile.recordType];
    self.view.backgroundColor = [AITranslateStyle backgroundColor];
    self.detailFile = self.translateFile;
    self.sentences = @[];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"doc.on.doc"]
                                                                              style:UIBarButtonItemStylePlain
                                                                             target:self
                                                                             action:@selector(copyAllTapped)];

    [self setupUI];
    [self loadDetail];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self stopAudio];
}

- (void)dealloc {
    [self stopAudio];
}

#pragma mark - UI

- (void)setupUI {
    self.scrollView = [[UIScrollView alloc] init];
    self.scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scrollView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 14;
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.scrollView addSubview:self.contentStack];

    // Bottom action bar
    UIView *bottomBar = [[UIView alloc] init];
    bottomBar.backgroundColor = [AITranslateStyle cardColor];
    bottomBar.layer.shadowColor = UIColor.blackColor.CGColor;
    bottomBar.layer.shadowOpacity = 0.06;
    bottomBar.layer.shadowRadius = 10;
    bottomBar.layer.shadowOffset = CGSizeMake(0, -2);
    bottomBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:bottomBar];

    self.sendToNoteButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.sendToNoteButton setTitle:@"发送到 AI 笔记" forState:UIControlStateNormal];
    [self.sendToNoteButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    self.sendToNoteButton.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    self.sendToNoteButton.backgroundColor = [AITranslateStyle primaryColor];
    self.sendToNoteButton.layer.cornerRadius = 22;
    [self.sendToNoteButton.heightAnchor constraintEqualToConstant:44].active = YES;
    [self.sendToNoteButton addTarget:self action:@selector(sendToNoteTapped) forControlEvents:UIControlEventTouchUpInside];
    self.sendToNoteButton.translatesAutoresizingMaskIntoConstraints = NO;
    [bottomBar addSubview:self.sendToNoteButton];

    [NSLayoutConstraint activateConstraints:@[
        [bottomBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [bottomBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [bottomBar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.sendToNoteButton.topAnchor constraintEqualToAnchor:bottomBar.topAnchor constant:12],
        [self.sendToNoteButton.leadingAnchor constraintEqualToAnchor:bottomBar.leadingAnchor constant:20],
        [self.sendToNoteButton.trailingAnchor constraintEqualToAnchor:bottomBar.trailingAnchor constant:-20],
        [self.sendToNoteButton.bottomAnchor constraintEqualToAnchor:bottomBar.safeAreaLayoutGuide.bottomAnchor constant:-10],

        [self.scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:bottomBar.topAnchor],

        [self.contentStack.topAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.topAnchor constant:14],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.scrollView.frameLayoutGuide.trailingAnchor constant:-16],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.scrollView.contentLayoutGuide.bottomAnchor constant:-24],
    ]];

    [self.contentStack addArrangedSubview:[self buildMetaCard]];
    self.playerCard = [self buildPlayerCard];
    self.playerCard.hidden = (self.translateFile.recordType == AITranslateRecordTypeText);
    [self.contentStack addArrangedSubview:self.playerCard];

    self.transcriptStack = [[UIStackView alloc] init];
    self.transcriptStack.axis = UILayoutConstraintAxisVertical;
    self.transcriptStack.spacing = 12;
    [self.contentStack addArrangedSubview:self.transcriptStack];

    [self updateSendToNoteState];
}

- (UIView *)buildMetaCard {
    UIView *card = [[UIView alloc] init];
    [AITranslateStyle applyCardStyle:card cornerRadius:16];

    UIColor *tint = [AITranslateStyle recordTypeTintColor:self.translateFile.recordType];
    UILabel *badge = [[UILabel alloc] init];
    badge.text = [NSString stringWithFormat:@"  %@  ", [AITranslateStyle recordTypeDisplayName:self.translateFile.recordType]];
    badge.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    badge.textColor = tint;
    badge.backgroundColor = [tint colorWithAlphaComponent:0.12];
    badge.layer.cornerRadius = 10;
    badge.clipsToBounds = YES;
    [badge.heightAnchor constraintEqualToConstant:22].active = YES;

    UILabel *langLabel = [[UILabel alloc] init];
    langLabel.text = [NSString stringWithFormat:@"%@ → %@",
                      [[AITranslateService sharedInstance] languageNameForCode:self.translateFile.originalLanguage],
                      [[AITranslateService sharedInstance] languageNameForCode:self.translateFile.targetLanguage]];
    langLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    langLabel.textColor = [AITranslateStyle textPrimaryColor];

    UILabel *dateLabel = [[UILabel alloc] init];
    dateLabel.text = [AITranslateStyle formatTimestampSeconds:self.translateFile.recordTime];
    dateLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    dateLabel.textColor = [AITranslateStyle textTertiaryColor];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[badge, langLabel, [UIView new], dateLabel]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 8;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [row.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [row.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [row.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
    ]];
    return card;
}

- (UIView *)buildPlayerCard {
    UIView *card = [[UIView alloc] init];
    [AITranslateStyle applyElevatedCardStyle:card cornerRadius:18];

    self.waveformView = [[NativeAudioWaveformView alloc] init];
    self.waveformView.barColor = [AITranslateStyle primaryColor];
    self.waveformView.rightAligned = NO;
    self.waveformView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.waveformView.heightAnchor constraintEqualToConstant:44].active = YES;

    self.playButton = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold];
    [self.playButton setImage:[UIImage systemImageNamed:@"play.fill" withConfiguration:cfg] forState:UIControlStateNormal];
    self.playButton.tintColor = UIColor.whiteColor;
    self.playButton.backgroundColor = [AITranslateStyle primaryColor];
    self.playButton.layer.cornerRadius = 21;
    [self.playButton.widthAnchor constraintEqualToConstant:42].active = YES;
    [self.playButton.heightAnchor constraintEqualToConstant:42].active = YES;
    [self.playButton addTarget:self action:@selector(playPauseTapped) forControlEvents:UIControlEventTouchUpInside];

    self.scrubber = [[UISlider alloc] init];
    self.scrubber.minimumTrackTintColor = [AITranslateStyle primaryColor];
    [self.scrubber addTarget:self action:@selector(scrubberChanged:) forControlEvents:UIControlEventValueChanged];

    self.timeLabel = [[UILabel alloc] init];
    self.timeLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightMedium];
    self.timeLabel.textColor = [AITranslateStyle textTertiaryColor];
    self.timeLabel.text = [NSString stringWithFormat:@"00:00 / %@", [AITranslateStyle formatDurationMilliseconds:self.translateFile.duration]];

    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[self.playButton, self.scrubber, self.timeLabel]];
    controls.axis = UILayoutConstraintAxisHorizontal;
    controls.alignment = UIStackViewAlignmentCenter;
    controls.spacing = 12;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.waveformView, controls]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
    ]];
    return card;
}

#pragma mark - Loading

- (void)loadDetail {
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] fetchHistoryDetailWithFileId:self.translateFile.fileId
                                                    amplitudeMaxCount:100
                                                              success:^(ThingAudioRecordTranslateFile *file) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.detailFile = file ?: self.translateFile;
        if (file.amplitudes.length > 0) {
            [self.waveformView setStaticAmplitudesString:file.amplitudes];
        }
        [self updateSendToNoteState];
        [self renderContent];
    } failure:^(NSError *error) {
        (void)error;
        [weakSelf renderContent];
    }];

    if (self.translateFile.recordId.length > 0) {
        [[AITranslateService sharedInstance] fetchRealTimeSentencesWithRecordId:self.translateFile.recordId success:^(NSArray<ThingAudioRecordAsrResult *> *list) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            self.sentences = list;
            [self renderContent];
        } failure:^(NSError *error) {
            (void)error;
        }];
    }
}

- (void)renderContent {
    for (UIView *sub in self.transcriptStack.arrangedSubviews) {
        [self.transcriptStack removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    if (self.sentences.count > 0) {
        for (ThingAudioRecordAsrResult *s in self.sentences) {
            NSString *origin = s.asr.length > 0 ? s.asr : (s.text ?: @"");
            if (origin.length == 0 && s.translate.length == 0) continue;
            [self.transcriptStack addArrangedSubview:[self buildBilingualCardWithOrigin:origin translation:s.translate ?: @"" speakerIndex:s.channel ttsPath:s.ttsPath]];
        }
    } else {
        NSString *origin = self.detailFile.originalText ?: @"";
        NSString *trans = self.detailFile.targetText ?: @"";
        if (origin.length > 0 || trans.length > 0) {
            [self.transcriptStack addArrangedSubview:[self buildBilingualCardWithOrigin:origin translation:trans speakerIndex:0 ttsPath:nil]];
        } else {
            UILabel *empty = [[UILabel alloc] init];
            empty.text = @"暂无详细译文内容";
            empty.font = [UIFont systemFontOfSize:14];
            empty.textColor = [AITranslateStyle textTertiaryColor];
            empty.textAlignment = NSTextAlignmentCenter;
            [self.transcriptStack addArrangedSubview:empty];
        }
    }
}

- (UIView *)buildBilingualCardWithOrigin:(NSString *)origin translation:(NSString *)translation speakerIndex:(int)channel ttsPath:(nullable NSString *)ttsPath {
    UIView *card = [[UIView alloc] init];
    [AITranslateStyle applyCardStyle:card cornerRadius:16];

    UIColor *accent = channel == 1 ? [AITranslateStyle orangeAccentColor] : [AITranslateStyle primaryColor];
    UILabel *originLabel = [[UILabel alloc] init];
    originLabel.text = origin;
    originLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];
    originLabel.textColor = [AITranslateStyle textPrimaryColor];
    originLabel.numberOfLines = 0;

    UIView *divider = [[UIView alloc] init];
    divider.backgroundColor = [AITranslateStyle hairlineColor];
    [divider.heightAnchor constraintEqualToConstant:1.0 / UIScreen.mainScreen.scale].active = YES;

    UILabel *transLabel = [[UILabel alloc] init];
    transLabel.text = translation;
    transLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    transLabel.textColor = accent;
    transLabel.numberOfLines = 0;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[originLabel, divider, transLabel]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    if (ttsPath.length > 0) {
        UIButton *ttsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        [ttsBtn setTitle:@"播放语音" forState:UIControlStateNormal];
        UIImageSymbolConfiguration *symCfg = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightSemibold];
        [ttsBtn setImage:[UIImage systemImageNamed:@"speaker.wave.2.fill" withConfiguration:symCfg] forState:UIControlStateNormal];
        ttsBtn.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        ttsBtn.tintColor = accent;
        ttsBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        __weak typeof(self) weakSelf = self;
        [ttsBtn addAction:[UIAction actionWithHandler:^(__kindof UIAction * _Nonnull action) {
            (void)action;
            [weakSelf playAudioFileAtPath:ttsPath];
        }] forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:ttsBtn];
    }

    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14],
    ]];
    return card;
}

#pragma mark - Audio Playback

- (void)playPauseTapped {
    if (self.audioPlayer.isPlaying) {
        [self.audioPlayer pause];
        [self updatePlayButtonIcon:NO];
        return;
    }
    if (self.audioPlayer) {
        [self.audioPlayer play];
        [self updatePlayButtonIcon:YES];
        return;
    }
    NSString *path = self.detailFile.filePath;
    if (path.length == 0 || ![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
        [AITranslateStyle showToastInView:self.view message:@"本地音频文件不可用"];
        return;
    }
    [self playAudioFileAtPath:path];
}

- (void)playAudioFileAtPath:(NSString *)path {
    [self stopAudio];
    if (![[NSFileManager defaultManager] isReadableFileAtPath:path]) {
        [AITranslateStyle showToastInView:self.view message:@"音频文件不可读取"];
        return;
    }
    NSError *err = nil;
    [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
    [[AVAudioSession sharedInstance] setActive:YES error:nil];
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path] error:&err];
    if (!player) {
        [AITranslateStyle showToastInView:self.view message:err.localizedDescription ?: @"音频加载失败"];
        return;
    }
    player.delegate = self;
    self.audioPlayer = player;
    if ([player play]) {
        [self updatePlayButtonIcon:YES];
        __weak typeof(self) weakSelf = self;
        self.progressTimer = [NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer * _Nonnull timer) {
            (void)timer;
            [weakSelf updateProgress];
        }];
    }
}

- (void)stopAudio {
    [self.progressTimer invalidate];
    self.progressTimer = nil;
    [self.audioPlayer stop];
    self.audioPlayer = nil;
    [self updatePlayButtonIcon:NO];
}

- (void)updatePlayButtonIcon:(BOOL)playing {
    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold];
    [self.playButton setImage:[UIImage systemImageNamed:playing ? @"pause.fill" : @"play.fill" withConfiguration:cfg] forState:UIControlStateNormal];
}

- (void)updateProgress {
    if (!self.audioPlayer) return;
    NSTimeInterval duration = MAX(0.01, self.audioPlayer.duration);
    NSTimeInterval current = self.audioPlayer.currentTime;
    self.scrubber.value = (float)(current / duration);
    self.timeLabel.text = [NSString stringWithFormat:@"%@ / %@",
                           [AITranslateStyle formatDurationMilliseconds:(long)(current * 1000)],
                           [AITranslateStyle formatDurationMilliseconds:(long)(duration * 1000)]];
}

- (void)scrubberChanged:(UISlider *)sender {
    if (!self.audioPlayer) return;
    self.audioPlayer.currentTime = self.audioPlayer.duration * sender.value;
    [self updateProgress];
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    (void)flag;
    if (player == self.audioPlayer) {
        [self stopAudio];
        self.scrubber.value = 0;
    }
}

#pragma mark - Actions

- (void)copyAllTapped {
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    if (self.sentences.count > 0) {
        for (ThingAudioRecordAsrResult *s in self.sentences) {
            if (s.asr.length > 0) [lines addObject:s.asr];
            if (s.translate.length > 0) [lines addObject:s.translate];
        }
    } else {
        if (self.detailFile.originalText.length > 0) [lines addObject:self.detailFile.originalText];
        if (self.detailFile.targetText.length > 0) [lines addObject:self.detailFile.targetText];
    }
    if (lines.count == 0) return;
    [UIPasteboard generalPasteboard].string = [lines componentsJoinedByString:@"\n"];
    [AITranslateStyle triggerLightHaptic];
    [AITranslateStyle showToastInView:self.view message:@"已复制全部内容"];
}

- (void)updateSendToNoteState {
    BOOL alreadySent = (self.detailFile.noteFileId > 0);
    self.sendToNoteButton.enabled = !alreadySent;
    self.sendToNoteButton.backgroundColor = alreadySent ? [AITranslateStyle successColor] : [AITranslateStyle primaryColor];
    [self.sendToNoteButton setTitle:alreadySent ? @"已发送到 AI 笔记" : @"发送到 AI 笔记" forState:UIControlStateNormal];
}

- (void)sendToNoteTapped {
    if (self.detailFile.noteFileId > 0) return;
    self.sendToNoteButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [[AITranslateService sharedInstance] sendTranslationToNoteWithFileId:self.detailFile.fileId success:^(ThingAudioRecordTranslateFileMoveToNoteResult *result) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.detailFile.noteFileId = result.fileId;
        self.translateFile.noteFileId = result.fileId;
        [self updateSendToNoteState];
        [AITranslateStyle showToastInView:self.view message:@"已成功发送到 AI 笔记"];
    } failure:^(NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        [self updateSendToNoteState];
        [AITranslateStyle showToastInView:self.view message:error.localizedDescription ?: @"发送失败"];
    }];
}

@end
