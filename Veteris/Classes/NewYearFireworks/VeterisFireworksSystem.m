//
//  VeterisFireworksSystem.m
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import "VeterisFireworksSystem.h"
#include <stdlib.h>
#include <math.h>

static const VeterisFireworksColor VeterisFireworksWhite[] = {{1.0, 1.0, 1.0, 1.0}};

static double VeterisFireworksRandom(double low, double high)
{
    return low + (high - low) * ((double)arc4random() / (double)UINT32_MAX);
}

static double VeterisFireworksSpread(double value)
{
    return VeterisFireworksRandom(-value / 2.0, value / 2.0);
}

static float VeterisFireworksLerp(float from, float to, double amount)
{
    return from + (to - from) * amount;
}

@implementation VeterisFireworksSystem {
    VeterisFireworksParticle *particles;
    NSUInteger particleCount;
    NSUInteger particleCapacity;
    NSMutableArray *activeSystems;
    const VeterisFireworksColor *colorRamps;
    NSUInteger colorRampCount;
    NSUInteger colorRampLength;
    const VeterisFireworksColor *colorRamp;
    double lastUpdate;
    double lastIdleTime;
    double outstandingParticles;
    NSInteger emissionCount;
    BOOL emitting;
}

@synthesize particles;
@synthesize particleCount;
@synthesize activeSystems;

- (id)initWithTime:(double)time
{
    self = [super init];
    if (self) {
        activeSystems = [[NSMutableArray alloc] init];
        lastUpdate = time;
        lastIdleTime = time;
        emitting = YES;
        _position = CGPointMake(0.5, 0.5);
        _birthRate = 100.0;
        _emissionLimit = NSIntegerMax;
        _emissionDuration = 1.0;
        _burstCount = 100;
        _lifespan = 1.0;
        _speed = 1.0;
        _size = 1.0;
        _sizeMultiplierAtDeath = 1.0;
        _stretchFactor = 1.0;
        [self setColorRamps:VeterisFireworksWhite count:1 length:1];
    }
    return self;
}

- (void)dealloc
{
    free(particles);
}

- (VeterisFireworksSystem *)copyAtTime:(double)time
{
    VeterisFireworksSystem *copy = [[VeterisFireworksSystem alloc] initWithTime:time];
    copy.secondarySystems = self.secondarySystems;
    copy.spawnOccasion = self.spawnOccasion;
    copy.position = self.position;
    copy.shapeSize = self.shapeSize;
    copy.birthRate = self.birthRate;
    copy.emissionLimit = self.emissionLimit;
    copy.emissionDuration = self.emissionDuration;
    copy.idleDuration = self.idleDuration;
    copy.burstCount = self.burstCount;
    copy.lifespan = self.lifespan;
    copy.speed = self.speed;
    copy.speedVariation = self.speedVariation;
    copy.angleRange = self.angleRange;
    copy.acceleration = self.acceleration;
    copy.dampingFactor = self.dampingFactor;
    copy.size = self.size;
    copy.sizeVariation = self.sizeVariation;
    copy.sizeMultiplierAtDeath = self.sizeMultiplierAtDeath;
    copy.stretchFactor = self.stretchFactor;
    [copy setColorRamps:colorRamps count:colorRampCount length:colorRampLength];
    return copy;
}

- (void)setColorRamps:(const VeterisFireworksColor *)ramps count:(NSUInteger)count length:(NSUInteger)length
{
    colorRamps = ramps;
    colorRampCount = count;
    colorRampLength = length;
    colorRamp = ramps + arc4random_uniform((u_int32_t)count) * length;
}

- (VeterisFireworksColor)colorAtProgress:(double)progress
{
    if (progress <= 0.0) {
        return colorRamp[0];
    }
    if (progress >= 1.0) {
        return colorRamp[colorRampLength - 1];
    }
    double scaledPoint = progress * (colorRampLength - 1);
    NSUInteger lowerIndex = (NSUInteger)scaledPoint;
    NSUInteger upperIndex = MIN(lowerIndex + 1, colorRampLength - 1);
    double amount = scaledPoint - lowerIndex;
    VeterisFireworksColor lower = colorRamp[lowerIndex];
    VeterisFireworksColor upper = colorRamp[upperIndex];
    VeterisFireworksColor color;
    color.red = VeterisFireworksLerp(lower.red, upper.red, amount);
    color.green = VeterisFireworksLerp(lower.green, upper.green, amount);
    color.blue = VeterisFireworksLerp(lower.blue, upper.blue, amount);
    color.opacity = VeterisFireworksLerp(lower.opacity, upper.opacity, amount);
    return color;
}

- (VeterisFireworksParticle *)appendParticle
{
    if (particleCount == particleCapacity) {
        particleCapacity = MAX(particleCapacity * 2, 8);
        particles = realloc(particles, particleCapacity * sizeof(VeterisFireworksParticle));
    }
    VeterisFireworksParticle *particle = &particles[particleCount++];
    memset(particle, 0, sizeof(VeterisFireworksParticle));
    particle->color = colorRamp[0];
    return particle;
}

- (void)updateAtTime:(double)time drawDivisor:(double)drawDivisor
{
    for (VeterisFireworksSystem *system in [activeSystems copy]) {
        [system updateAtTime:time drawDivisor:drawDivisor];
        if (system->particleCount == 0 && system->emissionCount > 0) {
            [activeSystems removeObjectIdenticalTo:system];
        }
    }

    double delta = time - lastUpdate;
    lastUpdate = time;

    if (emitting && lastUpdate - lastIdleTime > self.emissionDuration) {
        emitting = NO;
        lastIdleTime = lastUpdate;
    } else if (!emitting && lastUpdate - lastIdleTime > self.idleDuration) {
        emitting = YES;
        lastIdleTime = lastUpdate;
    }

    outstandingParticles += self.birthRate * delta;
    if (outstandingParticles >= 1.0) {
        NSInteger particlesToCreate = (NSInteger)outstandingParticles;
        for (NSInteger i = 0; i < particlesToCreate; i++) {
            [self createParticleForced:NO];
        }
        outstandingParticles -= particlesToCreate;
    }

    double dampingAmount = self.dampingFactor * delta / self.lifespan;
    NSUInteger kept = 0;
    for (NSUInteger i = 0; i < particleCount; i++) {
        VeterisFireworksParticle particle = particles[i];
        double age = time - particle.birthTime;
        double lifeProgress = age / particle.lifespan;

        particle.x += particle.speedX * delta * drawDivisor;
        particle.y += particle.speedY * delta;
        if (self.dampingFactor != 1.0) {
            particle.speedX -= particle.speedX * dampingAmount;
            particle.speedY -= particle.speedY * dampingAmount;
        }
        particle.speedX += self.acceleration.x * delta;
        particle.speedY += self.acceleration.y * delta;
        particle.color = [self colorAtProgress:lifeProgress];
        particle.currentSize = VeterisFireworksLerp(particle.initialSize, particle.initialSize * self.sizeMultiplierAtDeath, lifeProgress);

        if (age >= particle.lifespan) {
            [self spawnFromParticle:&particle occasion:VeterisFireworksSpawnOnDeath];
        } else {
            [self spawnFromParticle:&particle occasion:VeterisFireworksSpawnOnUpdate];
            particles[kept++] = particle;
        }
    }
    particleCount = kept;
}

- (void)createParticleForced:(BOOL)forced
{
    if (!emitting) {
        return;
    }
    if (emissionCount >= self.emissionLimit && !forced) {
        return;
    }

    double launchAngle = VeterisFireworksSpread(self.angleRange) - M_PI_2;
    double launchSpeed = self.speed + VeterisFireworksSpread(self.speedVariation);

    VeterisFireworksParticle *particle = [self appendParticle];
    particle->x = self.position.x + VeterisFireworksSpread(self.shapeSize.width);
    particle->y = self.position.y + VeterisFireworksSpread(self.shapeSize.height);
    particle->speedX = cos(launchAngle) * launchSpeed;
    particle->speedY = sin(launchAngle) * launchSpeed;
    particle->birthTime = lastUpdate;
    particle->lifespan = self.lifespan;
    particle->initialSize = self.size + VeterisFireworksSpread(self.sizeVariation);

    VeterisFireworksParticle created = *particle;
    [self spawnFromParticle:&created occasion:VeterisFireworksSpawnOnBirth];
    emissionCount++;
}

- (void)burst
{
    for (NSInteger i = 0; i < self.burstCount; i++) {
        [self createParticleForced:YES];
    }
}

- (void)spawnFromParticle:(const VeterisFireworksParticle *)particle occasion:(VeterisFireworksSpawnOccasion)occasion
{
    for (VeterisFireworksSystem *secondarySystem in self.secondarySystems) {
        if (secondarySystem.spawnOccasion != occasion) {
            continue;
        }
        VeterisFireworksSystem *system = [secondarySystem copyAtTime:lastUpdate];
        system.position = CGPointMake(particle->x, particle->y);
        [activeSystems addObject:system];
    }
}

- (void)spawnParticlesAtPoints:(const CGPoint *)points count:(NSUInteger)count time:(double)time
{
    emitting = YES;
    NSUInteger step = MAX(1, count / 1200);
    for (NSUInteger i = 0; i < count; i += step) {
        VeterisFireworksParticle *particle = [self appendParticle];
        particle->x = points[i].x;
        particle->y = points[i].y;
        particle->speedX = VeterisFireworksRandom(-0.001, 0.001);
        particle->speedY = VeterisFireworksRandom(-0.001, 0.001);
        particle->birthTime = time + VeterisFireworksRandom(0.0, 0.05);
        particle->lifespan = self.lifespan + VeterisFireworksRandom(-0.5, 0.5);
        particle->initialSize = self.size * VeterisFireworksRandom(0.8, 1.2);
    }
}

@end
