//
//  emulator_wrapper.h
//  NES Apple Demo
//
//  Created by James Kauten on 5/26/19.
//  Copyright © 2019 Kautenja. All rights reserved.
//  Attribution to: https://stackoverflow.com/questions/37804467/include-c-header-file-in-swift
//

#ifndef emulator_wrapper_h
#define emulator_wrapper_h

#import <Foundation/Foundation.h>

/// Serialize all calls and buffer access. Buffers are borrowed until deallocation.
/// Reset preserves addresses. A step can overwrite screen and RAM contents.
@interface NESEmulator : NSObject

/// The width of the screen
@property (readonly, nonatomic) int width;
/// The height of the screen
@property (readonly, nonatomic) int height;
/// The number of pixels on the screen
@property (readonly, nonatomic) int pixels;
/// The number of bytes in a row of screen data
@property (readonly, nonatomic) int bytesPerRow;

/// Disable the default initializer for the object
- (nonnull instancetype)init NS_UNAVAILABLE;

/// Initialize a new NES Emulator with given ROM.
/// Returns nil for unreadable, truncated or unsupported cartridges.
- (nullable instancetype)initWithRomPath:(NSString * _Nonnull)romPath;

/// Return pixels UInt32 values, bytesPerRow bytes apart between rows.
///
/// @return pixels UInt32 values, bytesPerRow bytes apart between rows
///
- (UInt32 * _Nonnull)getScreenBuffer;

/// Return the first of 2048 RAM bytes.
///
/// @return the first of 2048 RAM bytes
///
- (UInt8 * _Nonnull)getMemoryBuffer;

/// Return a pointer to a controller port
///
/// @param port 0 or 1, otherwise returns null
/// @return a pointer to one mutable byte of controller state
///
- (UInt8 * _Nullable)getController:(int)port;

/// Whether player one was latched by the cartridge during the last step.
@property (readonly, nonatomic) BOOL playerPolled;

/// CPU speed in quarter steps, clamped to 1...8. Four is normal NTSC.
- (void)setClockQuarters:(int)quarters;

/// Linear gain 0...2 for pulse 1, pulse 2, triangle, noise, DMC and master (0...5).
- (void)setGain:(float)value channel:(unsigned int)channel;

/// Reset the emulator to its default state
- (void)reset;

/// Sample rate in Hz and nominal NTSC frame duration in seconds.
@property (class, readonly) double audioSampleRate;
@property (class, readonly) double frameDuration;

/// Signed mono PCM for the last step. The pointer is borrowed until deallocation.
/// Consume audioSampleCount samples before stepping, resetting or restoring.
@property (readonly, nonatomic) const int16_t * _Nonnull audioSamples;
@property (readonly, nonatomic) NSUInteger audioSampleCount;

/// Run one nominal time slice at the selected speed, replacing the previous PCM block even if it was never read.
- (void)step;

/// Backup the current emulator state.
- (void)backup;

/// Restore the emulator to the backup state.
- (void)restore;

@end

#endif /* emulator_wrapper_h */
