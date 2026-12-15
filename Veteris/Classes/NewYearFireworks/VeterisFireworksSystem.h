//
//  VeterisFireworksSystem.h
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

typedef struct {
    float red;
    float green;
    float blue;
    float opacity;
} VeterisFireworksColor;

typedef struct {
    float x;
    float y;
    float speedX;
    float speedY;
    double birthTime;
    double lifespan;
    float initialSize;
    float currentSize;
    VeterisFireworksColor color;
} VeterisFireworksParticle;

typedef enum {
    VeterisFireworksSpawnOnBirth,
    VeterisFireworksSpawnOnUpdate,
    VeterisFireworksSpawnOnDeath
} VeterisFireworksSpawnOccasion;

@interface VeterisFireworksSystem : NSObject

@property (nonatomic, strong) NSArray *secondarySystems;
@property (nonatomic) VeterisFireworksSpawnOccasion spawnOccasion;
@property (nonatomic) CGPoint position;
@property (nonatomic) CGSize shapeSize;
@property (nonatomic) double birthRate;
@property (nonatomic) NSInteger emissionLimit;
@property (nonatomic) double emissionDuration;
@property (nonatomic) double idleDuration;
@property (nonatomic) NSInteger burstCount;
@property (nonatomic) double lifespan;
@property (nonatomic) double speed;
@property (nonatomic) double speedVariation;
@property (nonatomic) double angleRange;
@property (nonatomic) CGPoint acceleration;
@property (nonatomic) double dampingFactor;
@property (nonatomic) double size;
@property (nonatomic) double sizeVariation;
@property (nonatomic) double sizeMultiplierAtDeath;
@property (nonatomic) double stretchFactor;

@property (nonatomic, readonly) VeterisFireworksParticle *particles;
@property (nonatomic, readonly) NSUInteger particleCount;
@property (nonatomic, readonly) NSArray *activeSystems;

- (id)initWithTime:(double)time;
- (VeterisFireworksSystem *)copyAtTime:(double)time;
- (void)setColorRamps:(const VeterisFireworksColor *)ramps count:(NSUInteger)count length:(NSUInteger)length;
- (void)updateAtTime:(double)time drawDivisor:(double)drawDivisor;
- (void)burst;
- (void)spawnParticlesAtPoints:(const CGPoint *)points count:(NSUInteger)count time:(double)time;

@end
