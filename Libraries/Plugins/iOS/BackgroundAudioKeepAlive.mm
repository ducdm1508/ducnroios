#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>

@interface ModDucBackgroundKeepAlive : NSObject
@property (nonatomic, strong) AVAudioPlayer *silentPlayer;
+ (instancetype)shared;
- (void)startKeepAlive;
@end

@implementation ModDucBackgroundKeepAlive

+ (void)load {
    [ModDucBackgroundKeepAlive shared];
}

+ (instancetype)shared {
    static ModDucBackgroundKeepAlive *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[ModDucBackgroundKeepAlive alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(onLaunch:) name:UIApplicationDidFinishLaunchingNotification object:nil];
        [nc addObserver:self selector:@selector(onBackground:) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [nc addObserver:self selector:@selector(onForeground:) name:UIApplicationWillEnterForegroundNotification object:nil];
        [nc addObserver:self selector:@selector(onForeground:) name:UIApplicationDidBecomeActiveNotification object:nil];
        [nc addObserver:self selector:@selector(onInterruption:) name:AVAudioSessionInterruptionNotification object:nil];
        [nc addObserver:self selector:@selector(onRouteChange:) name:AVAudioSessionRouteChangeNotification object:nil];
    }
    return self;
}

- (NSData *)createSilentWavData {
    // 1 second of 8kHz, 16-bit mono PCM silence
    uint32_t sampleRate = 8000;
    uint16_t numChannels = 1;
    uint16_t bitsPerSample = 16;
    uint32_t dataSize = sampleRate * numChannels * (bitsPerSample / 8);
    uint32_t chunkSize = 36 + dataSize;
    uint32_t byteRate = sampleRate * numChannels * (bitsPerSample / 8);
    uint16_t blockAlign = numChannels * (bitsPerSample / 8);

    NSMutableData *wav = [NSMutableData dataWithCapacity:44 + dataSize];
    [wav appendBytes:"RIFF" length:4];
    [wav appendBytes:&chunkSize length:4];
    [wav appendBytes:"WAVE" length:4];
    [wav appendBytes:"fmt " length:4];
    uint32_t subchunk1Size = 16;
    uint16_t audioFormat = 1; // PCM
    [wav appendBytes:&subchunk1Size length:4];
    [wav appendBytes:&audioFormat length:2];
    [wav appendBytes:&numChannels length:2];
    [wav appendBytes:&sampleRate length:4];
    [wav appendBytes:&byteRate length:4];
    [wav appendBytes:&blockAlign length:2];
    [wav appendBytes:&bitsPerSample length:2];
    [wav appendBytes:"data" length:4];
    [wav appendBytes:&dataSize length:4];
    [wav increaseLengthBy:dataSize];
    return wav;
}

- (void)startKeepAlive {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setCategory:AVAudioSessionCategoryPlayback
             withOptions:AVAudioSessionCategoryOptionMixWithOthers
                   error:&err];
    [session setActive:YES error:&err];

    if (!self.silentPlayer) {
        NSData *wav = [self createSilentWavData];
        if (wav) {
            self.silentPlayer = [[AVAudioPlayer alloc] initWithData:wav error:&err];
            if (self.silentPlayer) {
                self.silentPlayer.numberOfLoops = -1;
                self.silentPlayer.volume = 0.01f;
                [self.silentPlayer prepareToPlay];
            }
        }
    }
    if (self.silentPlayer && !self.silentPlayer.isPlaying) {
        [self.silentPlayer play];
    }
}

- (void)onLaunch:(NSNotification *)n {
    [self startKeepAlive];
}

- (void)onBackground:(NSNotification *)n {
    [self startKeepAlive];
}

- (void)onForeground:(NSNotification *)n {
    [self startKeepAlive];
}

- (void)onInterruption:(NSNotification *)n {
    NSDictionary *info = n.userInfo;
    NSNumber *type = info[AVAudioSessionInterruptionTypeKey];
    if (type && type.unsignedIntegerValue == AVAudioSessionInterruptionTypeEnded) {
        [self startKeepAlive];
    }
}

- (void)onRouteChange:(NSNotification *)n {
    [self startKeepAlive];
}

@end
