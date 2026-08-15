#include <SDL.h>
#include <verilated.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <thread>
#include <vector>

#ifdef LAST_SIGNAL_FULL_SPEC
#include "Vlast_signal_full_spec_sim_top.h"
using LastSignalModel = Vlast_signal_full_spec_sim_top;
#else
#include "Vlast_signal_fast_sim_top.h"
using LastSignalModel = Vlast_signal_fast_sim_top;
#endif

namespace {

#ifdef LAST_SIGNAL_FULL_SPEC
constexpr int kRenderWidth = 640;
constexpr int kRenderHeight = 480;
constexpr uint64_t kNominalCyclesPerFrame = 800ull * 525ull;
#else
constexpr int kRenderWidth = 320;
constexpr int kRenderHeight = 240;
constexpr uint64_t kNominalCyclesPerFrame =
    1ull + 240ull * (25ull + 320ull);
#endif

constexpr int kVideoWidth = 640;
constexpr int kVideoHeight = 480;
constexpr int kCanvasWidth = 1240;
constexpr int kCanvasHeight = 720;
constexpr int kMonitorX = 36;
constexpr int kMonitorY = 82;
constexpr int kActivePixels = kRenderWidth * kRenderHeight;
constexpr std::chrono::nanoseconds kFastFramePeriod(16666667);

struct Options {
    bool headless = false;
    bool smoke = false;
    bool contractSmoke = false;
    bool eventSmoke = false;
    int frames = 0;
    std::string screenshot;
};

struct ContractCounters {
    uint64_t clocks = 0;
    uint64_t active = 0;
    uint64_t hsyncLow = 0;
    uint64_t vsyncLow = 0;
};

struct SdlDeleter {
    void operator()(SDL_Window* value) const {
        if (value) SDL_DestroyWindow(value);
    }
    void operator()(SDL_Renderer* value) const {
        if (value) SDL_DestroyRenderer(value);
    }
    void operator()(SDL_Texture* value) const {
        if (value) SDL_DestroyTexture(value);
    }
    void operator()(SDL_Surface* value) const {
        if (value) SDL_FreeSurface(value);
    }
};

using WindowPtr = std::unique_ptr<SDL_Window, SdlDeleter>;
using RendererPtr = std::unique_ptr<SDL_Renderer, SdlDeleter>;
using TexturePtr = std::unique_ptr<SDL_Texture, SdlDeleter>;
using SurfacePtr = std::unique_ptr<SDL_Surface, SdlDeleter>;

std::array<uint8_t, 7> glyph(char value) {
    switch (value) {
        case 'A': return {14, 17, 17, 31, 17, 17, 17};
        case 'B': return {30, 17, 17, 30, 17, 17, 30};
        case 'C': return {14, 17, 16, 16, 16, 17, 14};
        case 'D': return {30, 17, 17, 17, 17, 17, 30};
        case 'E': return {31, 16, 16, 30, 16, 16, 31};
        case 'F': return {31, 16, 16, 30, 16, 16, 16};
        case 'G': return {14, 17, 16, 23, 17, 17, 15};
        case 'H': return {17, 17, 17, 31, 17, 17, 17};
        case 'I': return {31, 4, 4, 4, 4, 4, 31};
        case 'J': return {7, 2, 2, 2, 18, 18, 12};
        case 'K': return {17, 18, 20, 24, 20, 18, 17};
        case 'L': return {16, 16, 16, 16, 16, 16, 31};
        case 'M': return {17, 27, 21, 21, 17, 17, 17};
        case 'N': return {17, 25, 25, 21, 19, 19, 17};
        case 'O': return {14, 17, 17, 17, 17, 17, 14};
        case 'P': return {30, 17, 17, 30, 16, 16, 16};
        case 'Q': return {14, 17, 17, 17, 21, 18, 13};
        case 'R': return {30, 17, 17, 30, 20, 18, 17};
        case 'S': return {15, 16, 16, 14, 1, 1, 30};
        case 'T': return {31, 4, 4, 4, 4, 4, 4};
        case 'U': return {17, 17, 17, 17, 17, 17, 14};
        case 'V': return {17, 17, 17, 17, 17, 10, 4};
        case 'W': return {17, 17, 17, 21, 21, 27, 17};
        case 'X': return {17, 17, 10, 4, 10, 17, 17};
        case 'Y': return {17, 17, 10, 4, 4, 4, 4};
        case 'Z': return {31, 1, 2, 4, 8, 16, 31};
        case '0': return {14, 17, 19, 21, 25, 17, 14};
        case '1': return {4, 12, 4, 4, 4, 4, 14};
        case '2': return {14, 17, 1, 2, 4, 8, 31};
        case '3': return {30, 1, 1, 14, 1, 1, 30};
        case '4': return {2, 6, 10, 18, 31, 2, 2};
        case '5': return {31, 16, 16, 30, 1, 1, 30};
        case '6': return {14, 16, 16, 30, 17, 17, 14};
        case '7': return {31, 1, 2, 4, 8, 8, 8};
        case '8': return {14, 17, 17, 14, 17, 17, 14};
        case '9': return {14, 17, 17, 15, 1, 1, 14};
        case '-': return {0, 0, 0, 31, 0, 0, 0};
        case ':': return {0, 4, 4, 0, 4, 4, 0};
        case '/': return {1, 2, 2, 4, 8, 8, 16};
        case '.': return {0, 0, 0, 0, 0, 12, 12};
        default: return {0, 0, 0, 0, 0, 0, 0};
    }
}

void fillRect(SDL_Renderer* renderer, const SDL_Rect& box, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    SDL_RenderFillRect(renderer, &box);
}

void outlineRect(SDL_Renderer* renderer, const SDL_Rect& box, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    SDL_RenderDrawRect(renderer, &box);
}

void drawText(SDL_Renderer* renderer, int x, int y, int scale,
              const std::string& value, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    for (char character : value) {
        const auto rows = glyph(character);
        for (int row = 0; row < 7; ++row) {
            for (int column = 0; column < 5; ++column) {
                if ((rows[row] & (1u << (4 - column))) == 0) continue;
                const SDL_Rect pixel{x + column * scale, y + row * scale,
                                     scale, scale};
                SDL_RenderFillRect(renderer, &pixel);
            }
        }
        x += 6 * scale;
    }
}

void fillCircle(SDL_Renderer* renderer, int centerX, int centerY, int radius,
                SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    for (int y = -radius; y <= radius; ++y) {
        const int half = static_cast<int>(
            std::sqrt(static_cast<double>(radius * radius - y * y)));
        SDL_RenderDrawLine(renderer, centerX - half, centerY + y,
                          centerX + half, centerY + y);
    }
}

const char* stateName(unsigned state) {
    switch (state) {
        case 0: return "TITLE";
        case 1: return "PLAY";
        case 2: return "PAUSE";
        default: return "RESULT";
    }
}

const char* promptName(unsigned prompt) {
    switch (prompt) {
        case 1: return "JUMP";
        case 2: return "SWITCH";
        case 3: return "LINK";
        default: return "RUN";
    }
}

SDL_Rect buttonRect(int index) {
    return SDL_Rect{758 + index * 148, 492, 118, 118};
}

int buttonForPoint(int x, int y) {
    for (int index = 0; index < 3; ++index) {
        const SDL_Rect box = buttonRect(index);
        if (x >= box.x && x < box.x + box.w &&
            y >= box.y && y < box.y + box.h) return index;
    }
    return -1;
}

int buttonForScancode(SDL_Scancode code) {
    switch (code) {
        case SDL_SCANCODE_A:
        case SDL_SCANCODE_LEFT:
            return 0;
        case SDL_SCANCODE_SPACE:
        case SDL_SCANCODE_RETURN:
        case SDL_SCANCODE_E:
            return 1;
        case SDL_SCANCODE_D:
        case SDL_SCANCODE_RIGHT:
            return 2;
        default:
            return -1;
    }
}

bool pushKeyTap(SDL_Scancode code) {
    SDL_Event down{};
    down.type = SDL_KEYDOWN;
    down.key.state = SDL_PRESSED;
    down.key.repeat = 0;
    down.key.keysym.scancode = code;
    SDL_Event up = down;
    up.type = SDL_KEYUP;
    up.key.state = SDL_RELEASED;
    return SDL_PushEvent(&down) == 1 && SDL_PushEvent(&up) == 1;
}

bool pushMouseTap(int index) {
    const SDL_Rect box = buttonRect(index);
    SDL_Event down{};
    down.type = SDL_MOUSEBUTTONDOWN;
    down.button.button = SDL_BUTTON_LEFT;
    down.button.state = SDL_PRESSED;
    down.button.x = box.x + box.w / 2;
    down.button.y = box.y + box.h / 2;
    SDL_Event up = down;
    up.type = SDL_MOUSEBUTTONUP;
    up.button.state = SDL_RELEASED;
    return SDL_PushEvent(&down) == 1 && SDL_PushEvent(&up) == 1;
}

void applyButtons(LastSignalModel* model,
                  const std::array<bool, 3>& buttons) {
    model->btn_left = buttons[0];
    model->btn_action = buttons[1];
    model->btn_right = buttons[2];
}

void tick(LastSignalModel* model) {
    model->clk = 0;
    model->eval();
    model->clk = 1;
    model->eval();
}

void resetModel(LastSignalModel* model) {
    model->resetn = 0;
    applyButtons(model, {false, false, false});
    for (int cycle = 0; cycle < 12; ++cycle) tick(model);
    model->resetn = 1;
}

void updateTexture(SDL_Texture* texture, const std::vector<uint32_t>& pixels) {
    SDL_UpdateTexture(texture, nullptr, pixels.data(),
                      kRenderWidth * static_cast<int>(sizeof(uint32_t)));
}

void drawButton(SDL_Renderer* renderer, int index, bool pressed) {
    static constexpr std::array<const char*, 3> labels{
        "LEFT A", "ACTION", "RIGHT D"
    };
    static constexpr std::array<SDL_Color, 3> accent{
        SDL_Color{78, 225, 218, 255},
        SDL_Color{255, 184, 71, 255},
        SDL_Color{78, 225, 218, 255}
    };
    const SDL_Rect box = buttonRect(index);
    fillRect(renderer, SDL_Rect{box.x + 5, box.y + 8, box.w, box.h},
             SDL_Color{0, 0, 0, 150});
    fillRect(renderer, box, SDL_Color{22, 31, 42, 255});
    outlineRect(renderer, box, accent[index]);
    const SDL_Rect cap{box.x + 30, box.y + (pressed ? 38 : 29), 58, 50};
    fillRect(renderer, cap,
             pressed ? accent[index] : SDL_Color{65, 78, 91, 255});
    outlineRect(renderer, cap, SDL_Color{187, 203, 208, 255});
    drawText(renderer, box.x + 17, box.y + 96, 1, labels[index],
             pressed ? accent[index] : SDL_Color{160, 177, 183, 255});
}

void drawBoard(SDL_Renderer* renderer, SDL_Texture* texture,
               const std::array<bool, 3>& buttons,
               const LastSignalModel* model, double fps, bool resetActive) {
    fillRect(renderer, SDL_Rect{0, 0, kCanvasWidth, kCanvasHeight},
             SDL_Color{5, 10, 19, 255});

    SDL_SetRenderDrawColor(renderer, 14, 28, 41, 255);
    for (int x = 0; x < kCanvasWidth; x += 32)
        SDL_RenderDrawLine(renderer, x, 0, x, kCanvasHeight);
    for (int y = 0; y < kCanvasHeight; y += 32)
        SDL_RenderDrawLine(renderer, 0, y, kCanvasWidth, y);

    drawText(renderer, 34, 25, 3, "LAST SIGNAL",
             SDL_Color{224, 241, 240, 255});
#ifdef LAST_SIGNAL_FULL_SPEC
    drawText(renderer, 275, 34, 1, "FULL 800X525 PIXEL DOMAIN",
             SDL_Color{78, 225, 218, 255});
#else
    drawText(renderer, 275, 34, 1, "FAST PRODUCTION RTL",
             SDL_Color{78, 225, 218, 255});
#endif

    fillRect(renderer, SDL_Rect{kMonitorX - 12, kMonitorY - 12, 680, 524},
             SDL_Color{26, 34, 43, 255});
    outlineRect(renderer, SDL_Rect{kMonitorX - 12, kMonitorY - 12, 680, 524},
                SDL_Color{85, 105, 115, 255});
    fillRect(renderer, SDL_Rect{kMonitorX - 2, kMonitorY - 2, 644, 484},
             SDL_Color{0, 2, 5, 255});
    const SDL_Rect destination{kMonitorX, kMonitorY, kVideoWidth, kVideoHeight};
    SDL_RenderCopy(renderer, texture, nullptr, &destination);

    // A compact PCB silhouette gives the simulator a hardware boundary without
    // competing with the actual RTL video.
    const SDL_Rect pcb{748, 84, 452, 176};
    fillRect(renderer, SDL_Rect{pcb.x + 7, pcb.y + 9, pcb.w, pcb.h},
             SDL_Color{0, 0, 0, 145});
    fillRect(renderer, pcb, SDL_Color{11, 89, 61, 255});
    outlineRect(renderer, pcb, SDL_Color{54, 194, 133, 255});
    fillRect(renderer, SDL_Rect{885, 120, 116, 90},
             SDL_Color{18, 23, 29, 255});
    outlineRect(renderer, SDL_Rect{885, 120, 116, 90},
                SDL_Color{83, 101, 107, 255});
    drawText(renderer, 902, 146, 2, "GOWIN",
             SDL_Color{200, 214, 211, 255});
    drawText(renderer, 903, 177, 1, "TANG NANO 4K",
             SDL_Color{124, 155, 151, 255});
    SDL_SetRenderDrawColor(renderer, 42, 143, 101, 255);
    for (int offset = 0; offset < 4; ++offset)
        SDL_RenderDrawLine(renderer, 778, 111 + offset * 35,
                          1168, 111 + offset * 35);
    fillCircle(renderer, 1148, 117, 8,
               resetActive ? SDL_Color{255, 92, 72, 255}
                           : SDL_Color{74, 232, 137, 255});
    drawText(renderer, 1164, 113, 1, resetActive ? "RST" : "RUN",
             SDL_Color{220, 233, 229, 255});

    const SDL_Rect status{748, 283, 452, 178};
    fillRect(renderer, status, SDL_Color{10, 21, 32, 244});
    outlineRect(renderer, status, SDL_Color{40, 75, 88, 255});
    drawText(renderer, 766, 301, 1, "LIVE RTL STATE",
             SDL_Color{78, 225, 218, 255});
    char line[128];
    std::snprintf(line, sizeof(line), "%-6s LANE %u HP %u",
                  stateName(model->debug_state),
                  static_cast<unsigned>(model->debug_lane),
                  static_cast<unsigned>(model->debug_health));
    drawText(renderer, 766, 329, 2, line, SDL_Color{225, 235, 233, 255});
    std::snprintf(line, sizeof(line), "ACTION %-6s RELAY %u/3",
                  promptName(model->debug_prompt),
                  static_cast<unsigned>(model->debug_relay_count));
    drawText(renderer, 766, 363, 2, line,
             model->debug_prompt == 2
                 ? SDL_Color{255, 184, 71, 255}
                 : SDL_Color{156, 181, 187, 255});
    std::snprintf(line, sizeof(line), "SCORE %05u  %5.1f FPS",
                  static_cast<unsigned>(model->debug_score), fps);
    drawText(renderer, 766, 401, 1, line,
             SDL_Color{156, 181, 187, 255});

    for (int index = 0; index < 3; ++index)
        drawButton(renderer, index, buttons[index]);
    drawText(renderer, 760, 638, 1,
             "A/LEFT   SPACE/ENTER/E   D/RIGHT    R RESET    Q QUIT",
             SDL_Color{102, 130, 142, 255});
    SDL_RenderPresent(renderer);
}

bool saveScreenshot(SDL_Renderer* renderer, const std::string& path) {
    SurfacePtr surface(SDL_CreateRGBSurfaceWithFormat(
        0, kCanvasWidth, kCanvasHeight, 32, SDL_PIXELFORMAT_ARGB8888));
    if (!surface) return false;
    if (SDL_RenderReadPixels(renderer, nullptr, SDL_PIXELFORMAT_ARGB8888,
                             surface->pixels, surface->pitch) != 0) return false;
    return SDL_SaveBMP(surface.get(), path.c_str()) == 0;
}

Options parseOptions(int argc, char** argv) {
    Options options;
    for (int index = 1; index < argc; ++index) {
        const std::string argument(argv[index]);
        if (argument == "--headless") options.headless = true;
        else if (argument == "--smoke") options.smoke = true;
        else if (argument == "--contract-smoke") {
            options.contractSmoke = true;
            options.headless = true;
        } else if (argument == "--event-smoke") {
            options.eventSmoke = true;
        } else if (argument == "--frames" && index + 1 < argc) {
            options.frames = std::max(1, std::atoi(argv[++index]));
        } else if (argument == "--screenshot" && index + 1 < argc) {
            options.screenshot = argv[++index];
        } else {
            std::fprintf(stderr, "Unknown option: %s\n", argument.c_str());
            std::exit(2);
        }
    }
    if (options.smoke && options.frames == 0) options.frames = 32;
    // The default contract replay reaches every LEFT/ACTION/RIGHT phase, not
    // just the first ACTION used to leave TITLE.
    if (options.contractSmoke && options.frames == 0) options.frames = 32;
    if (options.eventSmoke && options.frames == 0) options.frames = 24;
    if (options.headless && options.frames == 0) options.frames = 45;
    return options;
}

std::array<bool, 3> scriptedButtons(int frame) {
    // Two-frame holds are long enough to cross the production debounce window
    // in full-spec mode, while still becoming one edge through the input mapper.
    return {
        frame == 10 || frame == 11 || frame == 13 || frame == 14,
        frame == 1 || frame == 2 || frame == 16 || frame == 17,
        frame == 7 || frame == 8
    };
}

}  // namespace

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    const Options options = parseOptions(argc, argv);

    LastSignalModel model;
    resetModel(&model);

    WindowPtr window;
    RendererPtr renderer;
    TexturePtr texture;
    if (!options.headless) {
        if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS) != 0) {
            std::fprintf(stderr, "SDL_Init failed: %s\n", SDL_GetError());
            return 2;
        }
        SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "nearest");
        const Uint32 windowFlags = options.eventSmoke ? SDL_WINDOW_HIDDEN : 0;
        window.reset(SDL_CreateWindow(
            "LAST SIGNAL - production RTL virtual board",
            SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED,
            kCanvasWidth, kCanvasHeight, windowFlags));
        if (!window) {
            std::fprintf(stderr, "SDL_CreateWindow failed: %s\n", SDL_GetError());
            SDL_Quit();
            return 2;
        }
        // Fast RTL takes less than one 60 Hz frame on this development Mac, but
        // PRESENTVSYNC drops to the next refresh interval whenever simulation
        // narrowly misses a deadline.  That turns a small overrun into visible
        // ~30 FPS stutter.  Fast mode is paced explicitly below instead.
        Uint32 rendererFlags = SDL_RENDERER_ACCELERATED;
#ifdef LAST_SIGNAL_FULL_SPEC
        rendererFlags |= SDL_RENDERER_PRESENTVSYNC;
#endif
        renderer.reset(SDL_CreateRenderer(window.get(), -1, rendererFlags));
        if (!renderer)
            renderer.reset(SDL_CreateRenderer(window.get(), -1, SDL_RENDERER_SOFTWARE));
        if (!renderer) {
            std::fprintf(stderr, "SDL_CreateRenderer failed: %s\n", SDL_GetError());
            window.reset();
            SDL_Quit();
            return 2;
        }
        texture.reset(SDL_CreateTexture(
            renderer.get(), SDL_PIXELFORMAT_ARGB8888,
            SDL_TEXTUREACCESS_STREAMING, kRenderWidth, kRenderHeight));
        if (!texture) {
            std::fprintf(stderr, "SDL_CreateTexture failed: %s\n", SDL_GetError());
            renderer.reset();
            window.reset();
            SDL_Quit();
            return 2;
        }
    }

    std::vector<uint32_t> framebuffer(kActivePixels, 0xFF000000u);
    int pixelIndex = 0;
    int completedFrames = 0;
    bool running = true;
    bool resetActive = false;
    bool resetKeyHeld = false;
    int resetPulseCycles = 0;
    std::array<int, 3> pulseFrames{0, 0, 0};
    std::array<bool, 3> mouseHeld{false, false, false};
    std::array<bool, 3> buttons{false, false, false};
    auto lastPresent = std::chrono::steady_clock::now();
    double fps = 0.0;
    bool screenshotSaved = false;
    bool rasterError = false;
    uint8_t frontendSeen = 0;
    bool frontendOverlap = false;
    bool laneZeroSeen = false;
    bool laneTwoSeen = false;
    bool inputPollDue = true;
    bool eventInjectionError = false;
    bool eventActionSent = false;
    bool eventPlaySeen = false;
    bool eventRightSent = false;
    bool eventLaneTwoSeen = false;
    bool eventMouseSent = false;
    bool eventMouseLaneSeen = false;
    bool eventResetSent = false;
    bool eventResetLowSeen = false;
    bool eventReturnedTitle = false;

    bool contractStarted = false;
    bool contractChecked = false;
    bool previousFrameTick = false;
    ContractCounters contract;
    ContractCounters completedContract;
#ifndef LAST_SIGNAL_FULL_SPEC
    auto nextPresent = lastPresent + kFastFramePeriod;
#endif

    // A bounded headless run must still honor --frames.  Three extra nominal
    // frames cover reset release and pipeline fill without masking a hang.
    const uint64_t cycleLimit = options.frames > 0
        ? (static_cast<uint64_t>(options.frames) + 3ull) *
              kNominalCyclesPerFrame
        : UINT64_MAX;

    for (uint64_t cycles = 0; running && cycles < cycleLimit; ++cycles) {
        if (options.headless) {
            buttons = scriptedButtons(completedFrames);
        } else if (inputPollDue || resetActive) {
            // The production mapper observes buttons at frame boundaries.  SDL
            // therefore only needs one event/key-state snapshot per rendered
            // frame, not one snapshot for every one of the 82,801 fast-mode RTL
            // clocks.  While reset is held we keep polling so key release and
            // window-close events cannot wait on a frame that reset suppresses.
            // pulseFrames keeps short taps visible for two frames.
            if (options.eventSmoke && inputPollDue) {
                bool pushed = true;
                if (!eventActionSent) {
                    pushed = pushKeyTap(SDL_SCANCODE_SPACE);
                    eventActionSent = true;
                } else if (eventPlaySeen && !eventRightSent) {
                    pushed = pushKeyTap(SDL_SCANCODE_D);
                    eventRightSent = true;
                } else if (eventLaneTwoSeen && !eventMouseSent &&
                           pulseFrames[2] == 0) {
                    pushed = pushMouseTap(0);
                    eventMouseSent = true;
                } else if (eventMouseLaneSeen && !eventResetSent) {
                    pushed = pushKeyTap(SDL_SCANCODE_R);
                    eventResetSent = true;
                }
                if (!pushed) {
                    std::fprintf(stderr, "FAIL: SDL event-smoke injection failed\n");
                    eventInjectionError = true;
                    running = false;
                }
            }
            inputPollDue = false;
            SDL_Event event;
            while (SDL_PollEvent(&event)) {
                if (event.type == SDL_QUIT) running = false;
                else if (event.type == SDL_KEYDOWN && !event.key.repeat) {
                    if (event.key.keysym.scancode == SDL_SCANCODE_ESCAPE ||
                        event.key.keysym.scancode == SDL_SCANCODE_Q) running = false;
                    else if (event.key.keysym.scancode == SDL_SCANCODE_R) {
                        // Preserve even a KEYDOWN+KEYUP pair drained in this
                        // same event snapshot.  Twelve RTL clocks matches the
                        // startup reset contract and cannot vanish between
                        // model evaluations.
                        resetPulseCycles = 12;
                        pulseFrames = {0, 0, 0};
                        mouseHeld = {false, false, false};
                        pixelIndex = 0;
                        std::fill(framebuffer.begin(), framebuffer.end(),
                                  0xFF000000u);
                    } else {
                        const int index = buttonForScancode(event.key.keysym.scancode);
                        if (index >= 0) pulseFrames[index] = 2;
                    }
                } else if (event.type == SDL_MOUSEBUTTONDOWN &&
                           event.button.button == SDL_BUTTON_LEFT) {
                    const int index = buttonForPoint(event.button.x, event.button.y);
                    if (index >= 0) {
                        mouseHeld[index] = true;
                        // A down/up pair may be queued between two frame-level
                        // snapshots.  Keep the click as the same two-frame tap
                        // used for keyboard events.
                        pulseFrames[index] = 2;
                    }
                } else if (event.type == SDL_MOUSEBUTTONUP &&
                           event.button.button == SDL_BUTTON_LEFT) {
                    mouseHeld = {false, false, false};
                }
            }
            const uint8_t* keys = SDL_GetKeyboardState(nullptr);
            resetKeyHeld = keys[SDL_SCANCODE_R];
            buttons[0] = keys[SDL_SCANCODE_A] || keys[SDL_SCANCODE_LEFT] ||
                         pulseFrames[0] > 0 || mouseHeld[0];
            buttons[1] = keys[SDL_SCANCODE_SPACE] || keys[SDL_SCANCODE_RETURN] ||
                         keys[SDL_SCANCODE_E] || pulseFrames[1] > 0 || mouseHeld[1];
            buttons[2] = keys[SDL_SCANCODE_D] || keys[SDL_SCANCODE_RIGHT] ||
                         pulseFrames[2] > 0 || mouseHeld[2];
        }

        if (!options.headless) {
            resetActive = resetKeyHeld || resetPulseCycles > 0;
            model.resetn = resetActive ? 0 : 1;
        }

        applyButtons(&model, buttons);
        tick(&model);
        if (!options.headless && resetPulseCycles > 0)
            --resetPulseCycles;

        if (options.eventSmoke) {
            if (eventActionSent && model.debug_state == 1) eventPlaySeen = true;
            if (eventRightSent && model.debug_state == 1 && model.debug_lane == 2)
                eventLaneTwoSeen = true;
            if (eventMouseSent && eventLaneTwoSeen && model.debug_state == 1 &&
                model.debug_lane == 1)
                eventMouseLaneSeen = true;
            if (eventResetSent && !model.debug_resetn_pixel)
                eventResetLowSeen = true;
            if (eventResetSent && eventResetLowSeen &&
                model.debug_resetn_pixel && model.debug_state == 0)
                eventReturnedTitle = true;
        }

        const bool frameTick = model.debug_frame_tick != 0;
#ifdef LAST_SIGNAL_FULL_SPEC
        if (contractStarted) {
            ++contract.clocks;
            if (model.pixel_valid) ++contract.active;
            if (!model.debug_hsync_n) ++contract.hsyncLow;
            if (!model.debug_vsync_n) ++contract.vsyncLow;
        }
        if (frameTick && !previousFrameTick) {
            if (contractStarted) {
                completedContract = contract;
                contractChecked = true;
            }
            contractStarted = true;
            contract = {};
        }
#endif
        previousFrameTick = frameTick;

        const uint8_t frontend =
            static_cast<uint8_t>(model.debug_frontend_pressed) & 0x7u;
        frontendSeen |= frontend;
        if ((frontend & (frontend - 1u)) != 0) frontendOverlap = true;
        if (model.debug_state == 1) {
            if (model.debug_lane == 0) laneZeroSeen = true;
            if (model.debug_lane == 2) laneTwoSeen = true;
        }

        if (model.pixel_valid) {
            const int expectedX = pixelIndex % kRenderWidth;
            const int expectedY = pixelIndex / kRenderWidth;
#ifdef LAST_SIGNAL_FULL_SPEC
            const int actualX = static_cast<int>(model.debug_pixel_x);
            const int actualY = static_cast<int>(model.debug_pixel_y);
#else
            const int actualX = static_cast<int>(model.debug_pixel_x) >> 1;
            const int actualY = static_cast<int>(model.debug_pixel_y) >> 1;
#endif
            if (!rasterError && (actualX != expectedX || actualY != expectedY)) {
                std::fprintf(stderr,
                    "FAIL: raster order pixel=%d expected=(%d,%d) actual=(%d,%d)\n",
                    pixelIndex, expectedX, expectedY, actualX, actualY);
                rasterError = true;
            }
            if (pixelIndex < kActivePixels) {
                framebuffer[pixelIndex++] = 0xFF000000u |
                    static_cast<uint32_t>(model.rgb);
            }
            if (pixelIndex == kActivePixels) {
                pixelIndex = 0;
                ++completedFrames;

                for (int& pulse : pulseFrames)
                    if (pulse > 0) --pulse;

                if (!options.headless) {
                    inputPollDue = true;
                    auto now = std::chrono::steady_clock::now();
#ifndef LAST_SIGNAL_FULL_SPEC
                    // A software deadline keeps gameplay at real hardware's
                    // 60 Hz without the half-refresh cliff of swap-based VSync.
                    if (now < nextPresent) {
                        std::this_thread::sleep_until(nextPresent);
                        now = std::chrono::steady_clock::now();
                    }
                    if (now > nextPresent + kFastFramePeriod)
                        nextPresent = now + kFastFramePeriod;
                    else
                        nextPresent += kFastFramePeriod;
#endif
                    const double elapsed =
                        std::chrono::duration<double>(now - lastPresent).count();
                    if (elapsed > 0.0) fps = 1.0 / elapsed;
                    lastPresent = now;
                    updateTexture(texture.get(), framebuffer);
                    drawBoard(renderer.get(), texture.get(), buttons, &model,
                              fps, resetActive);
                    if (!options.screenshot.empty() && !screenshotSaved &&
                        completedFrames >= std::max(2, options.frames)) {
                        screenshotSaved = saveScreenshot(renderer.get(), options.screenshot);
                        if (!screenshotSaved)
                            std::fprintf(stderr, "Screenshot failed: %s\n", SDL_GetError());
                    }
                }
                if (options.frames > 0 && completedFrames >= options.frames)
                    running = false;
            }
        }
    }

    model.final();
    if (!options.headless) {
        texture.reset();
        renderer.reset();
        window.reset();
        SDL_Quit();
    }

    if (rasterError || eventInjectionError) return 1;

    if (options.frames > 0 && completedFrames < options.frames) {
        std::fprintf(stderr, "FAIL: completed %d of %d requested RTL frames\n",
                     completedFrames, options.frames);
        return 1;
    }

    if (!options.screenshot.empty() && !screenshotSaved) {
        std::fprintf(stderr, "FAIL: screenshot was not saved: %s\n",
                     options.screenshot.c_str());
        return 1;
    }

    if (completedFrames == 0) {
        std::fprintf(stderr, "FAIL: no complete RTL video frame\n");
        return 1;
    }

#ifdef LAST_SIGNAL_FULL_SPEC
    if (options.contractSmoke) {
        if (!contractChecked) {
            std::fprintf(stderr, "FAIL: no complete full-spec timing interval\n");
            return 1;
        }
        const bool valid = completedContract.clocks == 420000 &&
                           completedContract.active == 307200 &&
                           completedContract.hsyncLow == 50400 &&
                           completedContract.vsyncLow == 1600;
        if (!valid) {
            std::fprintf(stderr,
                "FAIL: timing clocks=%llu active=%llu hlow=%llu vlow=%llu\n",
                static_cast<unsigned long long>(completedContract.clocks),
                static_cast<unsigned long long>(completedContract.active),
                static_cast<unsigned long long>(completedContract.hsyncLow),
                static_cast<unsigned long long>(completedContract.vsyncLow));
            return 1;
        }
        std::printf("PASS: full-spec 800x525 contract; active=307200 "
                    "hsync-low=50400 vsync-low=1600\n");
        if (completedFrames >= 30) {
            const bool inputValid = frontendSeen == 0x7u &&
                                    !frontendOverlap &&
                                    laneZeroSeen && laneTwoSeen &&
                                    model.debug_lane == 0;
            if (!inputValid) {
                std::fprintf(stderr,
                    "FAIL: input contract frontend-seen=0x%x overlap=%u "
                    "lane0=%u lane2=%u final-lane=%u\n",
                    static_cast<unsigned>(frontendSeen),
                    frontendOverlap ? 1u : 0u,
                    laneZeroSeen ? 1u : 0u,
                    laneTwoSeen ? 1u : 0u,
                    static_cast<unsigned>(model.debug_lane));
                return 1;
            }
            std::printf("PASS: active-low LEFT/ACTION/RIGHT input contract; "
                        "RIGHT reached lane 2, two LEFT presses reached lane 0\n");
        }
    }
#endif

    if (options.eventSmoke) {
        const bool valid = eventActionSent && eventPlaySeen &&
                           eventRightSent && eventLaneTwoSeen &&
                           eventMouseSent && eventMouseLaneSeen &&
                           eventResetSent && eventResetLowSeen &&
                           eventReturnedTitle;
        if (!valid) {
            std::fprintf(stderr,
                "FAIL: SDL tap/reset contract action=%u play=%u right=%u lane2=%u "
                "mouse=%u lane1=%u reset=%u reset-low=%u title=%u\n",
                eventActionSent ? 1u : 0u, eventPlaySeen ? 1u : 0u,
                eventRightSent ? 1u : 0u, eventLaneTwoSeen ? 1u : 0u,
                eventMouseSent ? 1u : 0u, eventMouseLaneSeen ? 1u : 0u,
                eventResetSent ? 1u : 0u, eventResetLowSeen ? 1u : 0u,
                eventReturnedTitle ? 1u : 0u);
            return 1;
        }
        std::printf("PASS: frame-batched keyboard tap, mouse tap, and reset pulse contract\n");
    }

    if (options.smoke || options.contractSmoke) {
        if (model.debug_state == 0) {
            std::fprintf(stderr, "FAIL: scripted ACTION did not leave TITLE\n");
            return 1;
        }
        std::printf("PASS: RTL board smoke frames=%d state=%s lane=%u hp=%u score=%u\n",
                    completedFrames, stateName(model.debug_state),
                    static_cast<unsigned>(model.debug_lane),
                    static_cast<unsigned>(model.debug_health),
                    static_cast<unsigned>(model.debug_score));
    }
    return 0;
}
