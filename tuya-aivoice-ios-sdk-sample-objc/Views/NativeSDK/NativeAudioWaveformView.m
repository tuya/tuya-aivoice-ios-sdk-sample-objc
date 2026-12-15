//
//  NativeAudioWaveformView.m
//  AIVoiceDemo
//

#import "NativeAudioWaveformView.h"
#import <QuartzCore/QuartzCore.h>
#import <math.h>

@interface NativeAudioWaveformView () {
    double *_ringBuffer;
    NSUInteger _ringCapacity;
    NSUInteger _ringHead;
    NSUInteger _sampleCount;
}

@property (nonatomic, strong) NSMutableArray<CALayer *> *barPool;

@end

@implementation NativeAudioWaveformView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _maxBarCount = 240;
        _barColor = UIColor.systemBlueColor;
        _floorRatio = 0.06;
        _heightRatio = 0.96;
        _barSpacing = 2.0;
        _minBarWidth = 3.0;
        _maxBarWidth = 0.0;
        _rightAligned = YES;
        _barPool = [NSMutableArray array];
        [self ensureRingCapacity:_maxBarCount];
    }
    return self;
}

- (void)dealloc {
    if (_ringBuffer) {
        free(_ringBuffer);
        _ringBuffer = NULL;
    }
}

- (void)setMaxBarCount:(NSUInteger)maxBarCount {
    _maxBarCount = MAX((NSUInteger)1, maxBarCount);
    [self ensureRingCapacity:_maxBarCount];
    if (_sampleCount > _maxBarCount) {
        _sampleCount = _maxBarCount;
    }
    [self renderBars];
}

- (void)setBarColor:(UIColor *)barColor {
    _barColor = barColor ?: UIColor.systemBlueColor;
    CGColorRef cgColor = _barColor.CGColor;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CALayer *bar in self.barPool) {
        bar.backgroundColor = cgColor;
    }
    [CATransaction commit];
}

- (void)ensureRingCapacity:(NSUInteger)capacity {
    if (capacity <= _ringCapacity && _ringBuffer != NULL) return;
    double *newBuffer = (double *)calloc(capacity, sizeof(double));
    if (!newBuffer) return;
    if (_ringBuffer) {
        for (NSUInteger i = 0; i < _sampleCount && i < capacity; i++) {
            newBuffer[i] = _ringBuffer[(_ringHead + i) % _ringCapacity];
        }
        free(_ringBuffer);
    }
    _ringBuffer = newBuffer;
    _ringCapacity = capacity;
    _ringHead = 0;
    if (_sampleCount > capacity) _sampleCount = capacity;
}

- (double)normalizedSample:(double)amplitude {
    double normalized = fabs(amplitude);
    if (normalized > 1.0) normalized = MIN(normalized / 100.0, 1.0);
    return MAX(self.floorRatio, MIN(1.0, normalized));
}

- (void)appendAmplitude:(double)amplitude {
    [self ensureRingCapacity:self.maxBarCount];
    if (!_ringBuffer) return;

    double value = [self normalizedSample:amplitude];
    if (_sampleCount < self.maxBarCount) {
        _ringBuffer[(_ringHead + _sampleCount) % _ringCapacity] = value;
        _sampleCount++;
    } else {
        _ringBuffer[_ringHead] = value;
        _ringHead = (_ringHead + 1) % _ringCapacity;
    }
    [self renderBars];
}

- (void)setStaticAmplitudesString:(nullable NSString *)rawAmplitudes {
    if (rawAmplitudes.length == 0) {
        [self reset];
        return;
    }
    NSArray<NSString *> *parts = [rawAmplitudes componentsSeparatedByString:@","];
    NSMutableArray<NSNumber *> *values = [NSMutableArray arrayWithCapacity:parts.count];
    for (NSString *part in parts) {
        [values addObject:@([part doubleValue])];
    }
    [self setStaticAmplitudes:values];
}

- (void)setStaticAmplitudes:(NSArray<NSNumber *> *)values {
    if (values.count == 0) {
        [self reset];
        return;
    }
    NSUInteger count = values.count;
    [self ensureRingCapacity:count];
    if (!_ringBuffer) return;

    _ringHead = 0;
    _sampleCount = count;
    for (NSUInteger i = 0; i < count; i++) {
        _ringBuffer[i] = [self normalizedSample:values[i].doubleValue];
    }
    [self renderBars];
}

- (void)reset {
    _ringHead = 0;
    _sampleCount = 0;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (CALayer *bar in self.barPool) {
        bar.hidden = YES;
    }
    [CATransaction commit];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self renderBars];
}

- (void)renderBars {
    CGRect bounds = self.bounds;
    if (CGRectIsEmpty(bounds) || _sampleCount == 0 || !_ringBuffer) return;

    NSUInteger count = _sampleCount;
    CGFloat available = CGRectGetWidth(bounds);
    CGFloat totalSpacing = MAX(0.0, (CGFloat)(count - 1)) * self.barSpacing;
    CGFloat barWidth = (available - totalSpacing) / (CGFloat)count;
    barWidth = MAX(self.minBarWidth, barWidth);
    if (self.maxBarWidth > 0.0) {
        barWidth = MIN(barWidth, self.maxBarWidth);
    }

    CGFloat viewHeight = CGRectGetHeight(bounds);
    CGFloat centerY = CGRectGetMidY(bounds);
    CGFloat stride = barWidth + self.barSpacing;
    CGFloat cornerRadius = self.rightAligned ? 1.5 : 1.0;
    CGColorRef cgColor = self.barColor.CGColor;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    while (self.barPool.count < count) {
        CALayer *bar = [CALayer layer];
        bar.backgroundColor = cgColor;
        bar.cornerRadius = cornerRadius;
        bar.anchorPoint = CGPointMake(0.5, 0.5);
        [self.layer addSublayer:bar];
        [self.barPool addObject:bar];
    }

    CGFloat lastCenterX = CGRectGetMaxX(bounds) - barWidth / 2.0;
    CGFloat firstCenterX = barWidth / 2.0;

    for (NSUInteger idx = 0; idx < count; idx++) {
        double value = _ringBuffer[(_ringHead + idx) % _ringCapacity];
        CGFloat height = MAX(barWidth, round(value * viewHeight * self.heightRatio));
        CGFloat centerX = self.rightAligned
            ? (lastCenterX - ((CGFloat)(count - 1 - idx)) * stride)
            : (firstCenterX + (CGFloat)idx * stride);

        CALayer *bar = self.barPool[idx];
        bar.hidden = NO;
        bar.bounds = CGRectMake(0, 0, barWidth, height);
        bar.position = CGPointMake(centerX, centerY);
    }

    for (NSUInteger idx = count; idx < self.barPool.count; idx++) {
        self.barPool[idx].hidden = YES;
    }

    [CATransaction commit];
}

@end
