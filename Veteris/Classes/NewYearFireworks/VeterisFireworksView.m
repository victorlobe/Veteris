//
//  VeterisFireworksView.m
//  Veteris
//
//  Created by Victor on 12.12.26.
//  Copyright (c) 2026 Victor Lobe. All rights reserved.
//

#import "VeterisFireworksView.h"
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES2/gl.h>
#import <OpenGLES/ES2/glext.h>

typedef struct {
    GLfloat x;
    GLfloat y;
    GLfloat u;
    GLfloat v;
    GLubyte red;
    GLubyte green;
    GLubyte blue;
    GLubyte alpha;
} VeterisFireworksVertex;

typedef struct {
    const char *imageName;
    float halfSize;
    float height;
} VeterisFireworksSymbolInfo;

static const VeterisFireworksSymbolInfo VeterisFireworksSymbols[VeterisFireworksSymbolCount] = {
    {"FireworksGlow", 50.0, 60.0},
    {"FireworksRocket", 21.0, 32.0},
    {"FireworksDot", 8.0, 10.0},
};

static const NSUInteger VeterisFireworksMaxQuads = 8192;

static const char *VeterisFireworksVertexShader =
    "attribute vec2 position;\n"
    "attribute vec2 texCoord;\n"
    "attribute vec4 color;\n"
    "uniform vec2 viewSize;\n"
    "varying vec2 fragmentTexCoord;\n"
    "varying vec4 fragmentColor;\n"
    "void main() {\n"
    "    gl_Position = vec4(position.x / viewSize.x * 2.0 - 1.0, 1.0 - position.y / viewSize.y * 2.0, 0.0, 1.0);\n"
    "    fragmentTexCoord = texCoord;\n"
    "    fragmentColor = color;\n"
    "}\n";

static const char *VeterisFireworksFragmentShader =
    "precision mediump float;\n"
    "varying vec2 fragmentTexCoord;\n"
    "varying vec4 fragmentColor;\n"
    "uniform sampler2D symbolTexture;\n"
    "void main() {\n"
    "    gl_FragColor = fragmentColor * texture2D(symbolTexture, fragmentTexCoord).a;\n"
    "}\n";

unsigned char *VeterisFireworksCreateAlphaBitmap(NSString *imageName, size_t *width, size_t *height)
{
    NSString *path = [[NSBundle mainBundle] pathForResource:imageName ofType:@"png"];
    CGImageRef image = [UIImage imageWithContentsOfFile:path].CGImage;
    if (image == NULL) {
        return NULL;
    }
    *width = CGImageGetWidth(image);
    *height = CGImageGetHeight(image);
    unsigned char *alpha = calloc(*width * *height, 1);
    CGContextRef bitmap = CGBitmapContextCreate(alpha, *width, *height, 8, *width, NULL, (CGBitmapInfo)kCGImageAlphaOnly);
    CGContextDrawImage(bitmap, CGRectMake(0, 0, *width, *height), image);
    CGContextRelease(bitmap);
    return alpha;
}

static GLubyte VeterisFireworksColorByte(float value)
{
    if (value <= 0.0) {
        return 0;
    }
    if (value >= 1.0) {
        return 255;
    }
    return (GLubyte)(value * 255.0 + 0.5);
}

@implementation VeterisFireworksView {
    EAGLContext *context;
    GLuint framebuffer;
    GLuint renderbuffer;
    GLint framebufferWidth;
    GLint framebufferHeight;
    GLuint program;
    GLint viewSizeUniform;
    GLuint textures[VeterisFireworksSymbolCount];
    NSMutableArray *systems[VeterisFireworksSymbolCount];
    VeterisFireworksVertex *vertices;
    GLushort *indices;
    NSUInteger quadCount;
    CADisplayLink *displayLink;
    CFTimeInterval lastTimestamp;
    BOOL stopped;
    double time;
}

@synthesize time;

+ (Class)layerClass
{
    return [CAEAGLLayer class];
}

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self) {
        context = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES2];
        if (context == nil || ![EAGLContext setCurrentContext:context] || ![self setUpProgram]) {
            return nil;
        }
        self.userInteractionEnabled = NO;
        self.contentScaleFactor = [UIScreen mainScreen].scale;
        CAEAGLLayer *eaglLayer = (CAEAGLLayer *)self.layer;
        eaglLayer.opaque = NO;
        eaglLayer.drawableProperties = @{kEAGLDrawablePropertyRetainedBacking: @NO,
                                         kEAGLDrawablePropertyColorFormat: kEAGLColorFormatRGBA8};

        for (NSUInteger i = 0; i < VeterisFireworksSymbolCount; i++) {
            systems[i] = [[NSMutableArray alloc] init];
            textures[i] = [self loadTexture:VeterisFireworksSymbols[i].imageName];
        }

        vertices = malloc(VeterisFireworksMaxQuads * 4 * sizeof(VeterisFireworksVertex));
        indices = malloc(VeterisFireworksMaxQuads * 6 * sizeof(GLushort));
        for (NSUInteger i = 0; i < VeterisFireworksMaxQuads; i++) {
            GLushort first = (GLushort)(i * 4);
            indices[i * 6] = first;
            indices[i * 6 + 1] = first + 1;
            indices[i * 6 + 2] = first + 2;
            indices[i * 6 + 3] = first;
            indices[i * 6 + 4] = first + 2;
            indices[i * 6 + 5] = first + 3;
        }

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(pause) name:UIApplicationWillResignActiveNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(resume) name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [displayLink invalidate];
    if (context != nil) {
        [EAGLContext setCurrentContext:context];
        [self deleteFramebuffer];
        glDeleteTextures(VeterisFireworksSymbolCount, textures);
        if (program != 0) {
            glDeleteProgram(program);
        }
        [EAGLContext setCurrentContext:nil];
    }
    free(vertices);
    free(indices);
}

- (GLuint)compileShader:(const char *)source type:(GLenum)type
{
    GLuint shader = glCreateShader(type);
    glShaderSource(shader, 1, &source, NULL);
    glCompileShader(shader);
    GLint status = 0;
    glGetShaderiv(shader, GL_COMPILE_STATUS, &status);
    if (status == 0) {
        glDeleteShader(shader);
        return 0;
    }
    return shader;
}

- (BOOL)setUpProgram
{
    GLuint vertexShader = [self compileShader:VeterisFireworksVertexShader type:GL_VERTEX_SHADER];
    GLuint fragmentShader = [self compileShader:VeterisFireworksFragmentShader type:GL_FRAGMENT_SHADER];
    if (vertexShader == 0 || fragmentShader == 0) {
        return NO;
    }
    program = glCreateProgram();
    glAttachShader(program, vertexShader);
    glAttachShader(program, fragmentShader);
    glBindAttribLocation(program, 0, "position");
    glBindAttribLocation(program, 1, "texCoord");
    glBindAttribLocation(program, 2, "color");
    glLinkProgram(program);
    glDeleteShader(vertexShader);
    glDeleteShader(fragmentShader);
    GLint status = 0;
    glGetProgramiv(program, GL_LINK_STATUS, &status);
    if (status == 0) {
        glDeleteProgram(program);
        program = 0;
        return NO;
    }
    viewSizeUniform = glGetUniformLocation(program, "viewSize");
    glUseProgram(program);
    glUniform1i(glGetUniformLocation(program, "symbolTexture"), 0);
    return YES;
}

- (GLuint)loadTexture:(const char *)imageName
{
    size_t width = 0;
    size_t height = 0;
    GLubyte *alpha = VeterisFireworksCreateAlphaBitmap([NSString stringWithUTF8String:imageName], &width, &height);
    if (alpha == NULL) {
        return 0;
    }

    GLuint texture = 0;
    glGenTextures(1, &texture);
    glBindTexture(GL_TEXTURE_2D, texture);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, (GLsizei)width, (GLsizei)height, 0, GL_ALPHA, GL_UNSIGNED_BYTE, alpha);
    glGenerateMipmap(GL_TEXTURE_2D);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR_MIPMAP_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    free(alpha);
    return texture;
}

- (void)deleteFramebuffer
{
    if (framebuffer != 0) {
        glDeleteFramebuffers(1, &framebuffer);
        framebuffer = 0;
    }
    if (renderbuffer != 0) {
        glDeleteRenderbuffers(1, &renderbuffer);
        renderbuffer = 0;
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    [EAGLContext setCurrentContext:context];
    [self deleteFramebuffer];
    if (CGRectIsEmpty(self.bounds)) {
        return;
    }
    glGenFramebuffers(1, &framebuffer);
    glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    glGenRenderbuffers(1, &renderbuffer);
    glBindRenderbuffer(GL_RENDERBUFFER, renderbuffer);
    [context renderbufferStorage:GL_RENDERBUFFER fromDrawable:(CAEAGLLayer *)self.layer];
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, renderbuffer);
    glGetRenderbufferParameteriv(GL_RENDERBUFFER, GL_RENDERBUFFER_WIDTH, &framebufferWidth);
    glGetRenderbufferParameteriv(GL_RENDERBUFFER, GL_RENDERBUFFER_HEIGHT, &framebufferHeight);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
        [self deleteFramebuffer];
    }
}

- (void)didMoveToWindow
{
    [super didMoveToWindow];
    if (self.window != nil && displayLink == nil && !stopped) {
        lastTimestamp = 0.0;
        displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(drawFrame:)];
        [displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    } else if (self.window == nil) {
        [displayLink invalidate];
        displayLink = nil;
    }
}

- (void)stopAnimating
{
    stopped = YES;
    [displayLink invalidate];
    displayLink = nil;
}

- (void)pause
{
    displayLink.paused = YES;
    [EAGLContext setCurrentContext:context];
    glFinish();
}

- (void)resume
{
    lastTimestamp = 0.0;
    displayLink.paused = NO;
}

- (void)addSystem:(VeterisFireworksSystem *)system symbol:(VeterisFireworksSymbol)symbol
{
    [systems[symbol] addObject:system];
}

- (void)drawFrame:(CADisplayLink *)link
{
    if (lastTimestamp > 0.0) {
        time += MIN(link.timestamp - lastTimestamp, 0.25);
    }
    lastTimestamp = link.timestamp;

    if (self.frameHandler != nil) {
        self.frameHandler(time);
    }
    if (stopped || framebuffer == 0) {
        return;
    }

    CGSize size = self.bounds.size;
    double drawDivisor = size.height / size.width;
    for (NSUInteger i = 0; i < VeterisFireworksSymbolCount; i++) {
        for (VeterisFireworksSystem *system in systems[i]) {
            [system updateAtTime:time drawDivisor:drawDivisor];
        }
    }

    [EAGLContext setCurrentContext:context];
    glBindFramebuffer(GL_FRAMEBUFFER, framebuffer);
    glViewport(0, 0, framebufferWidth, framebufferHeight);
    glClearColor(0.0, 0.0, 0.0, 0.0);
    glClear(GL_COLOR_BUFFER_BIT);
    glEnable(GL_BLEND);
    glBlendFunc(GL_ONE, GL_ONE);
    glUseProgram(program);
    glUniform2f(viewSizeUniform, size.width, size.height);
    glActiveTexture(GL_TEXTURE0);
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glEnableVertexAttribArray(2);

    for (NSUInteger i = 0; i < VeterisFireworksSymbolCount; i++) {
        glBindTexture(GL_TEXTURE_2D, textures[i]);
        quadCount = 0;
        for (VeterisFireworksSystem *system in systems[i]) {
            [self appendSystem:system symbol:&VeterisFireworksSymbols[i] size:size];
        }
        [self flushQuads];
    }

    glBindRenderbuffer(GL_RENDERBUFFER, renderbuffer);
    [context presentRenderbuffer:GL_RENDERBUFFER];
}

- (void)appendSystem:(VeterisFireworksSystem *)system symbol:(const VeterisFireworksSymbolInfo *)symbol size:(CGSize)size
{
    VeterisFireworksParticle *particles = system.particles;
    NSUInteger count = system.particleCount;
    BOOL stretches = system.stretchFactor != 1.0;

    for (NSUInteger i = 0; i < count; i++) {
        const VeterisFireworksParticle *particle = &particles[i];
        float opacity = particle->color.opacity * particle->color.opacity;
        if (opacity <= 0.0) {
            continue;
        }
        float x = particle->x * size.width;
        float y = particle->y * size.height;
        if (y <= -symbol->height || y >= size.height + symbol->height) {
            continue;
        }

        float scale = particle->currentSize * symbol->halfSize;
        float acrossX = scale;
        float acrossY = 0.0;
        float alongX = 0.0;
        float alongY = scale;
        if (stretches) {
            float magnitude = sqrtf(particle->speedX * particle->speedX + particle->speedY * particle->speedY);
            float stretch = MAX(1.0, magnitude * system.stretchFactor);
            float angle = atan2f(particle->speedY, particle->speedX) + M_PI_2;
            float cosine = cosf(angle);
            float sine = sinf(angle);
            acrossX = cosine * scale;
            acrossY = sine * scale;
            alongX = -sine * scale * stretch;
            alongY = cosine * scale * stretch;
        }

        GLubyte red = VeterisFireworksColorByte(particle->color.red * opacity);
        GLubyte green = VeterisFireworksColorByte(particle->color.green * opacity);
        GLubyte blue = VeterisFireworksColorByte(particle->color.blue * opacity);
        GLubyte alpha = VeterisFireworksColorByte(opacity);

        VeterisFireworksVertex *quad = &vertices[quadCount * 4];
        for (NSUInteger corner = 0; corner < 4; corner++) {
            float u = (corner == 1 || corner == 2) ? 1.0 : -1.0;
            float v = corner >= 2 ? 1.0 : -1.0;
            quad[corner].x = x + u * acrossX + v * alongX;
            quad[corner].y = y + u * acrossY + v * alongY;
            quad[corner].u = (u + 1.0) * 0.5;
            quad[corner].v = (v + 1.0) * 0.5;
            quad[corner].red = red;
            quad[corner].green = green;
            quad[corner].blue = blue;
            quad[corner].alpha = alpha;
        }
        quadCount++;
        if (quadCount == VeterisFireworksMaxQuads) {
            [self flushQuads];
        }
    }

    for (VeterisFireworksSystem *secondarySystem in system.activeSystems) {
        [self appendSystem:secondarySystem symbol:symbol size:size];
    }
}

- (void)flushQuads
{
    if (quadCount == 0) {
        return;
    }
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(VeterisFireworksVertex), &vertices[0].x);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(VeterisFireworksVertex), &vertices[0].u);
    glVertexAttribPointer(2, 4, GL_UNSIGNED_BYTE, GL_TRUE, sizeof(VeterisFireworksVertex), &vertices[0].red);
    glDrawElements(GL_TRIANGLES, (GLsizei)(quadCount * 6), GL_UNSIGNED_SHORT, indices);
    quadCount = 0;
}

@end
