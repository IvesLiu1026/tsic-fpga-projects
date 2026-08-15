#include <SDL.h>
#include <verilated.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <vector>

#include "Vcoinfall_fast_sim_top.h"

namespace {

constexpr int kRenderWidth = 320;
constexpr int kRenderHeight = 240;
constexpr int kVideoWidth = 640;
constexpr int kVideoHeight = 480;
constexpr int kPanelHeight = 80;
constexpr int kLogicalHeight = kVideoHeight + kPanelHeight;
constexpr int kActivePixels = kRenderWidth * kRenderHeight;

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
};

using WindowPtr = std::unique_ptr<SDL_Window, SdlDeleter>;
using RendererPtr = std::unique_ptr<SDL_Renderer, SdlDeleter>;
using TexturePtr = std::unique_ptr<SDL_Texture, SdlDeleter>;

std::array<uint8_t, 7> glyph(char value) {
    switch (value) {
        case 'A': return {0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11};
        case 'B': return {0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E};
        case 'C': return {0x0F, 0x10, 0x10, 0x10, 0x10, 0x10, 0x0F};
        case 'D': return {0x1E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1E};
        case 'E': return {0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F};
        case 'F': return {0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10};
        case 'G': return {0x0F, 0x10, 0x10, 0x17, 0x11, 0x11, 0x0F};
        case 'H': return {0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11};
        case 'I': return {0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x1F};
        case 'K': return {0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11};
        case 'L': return {0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F};
        case 'M': return {0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11};
        case 'N': return {0x11, 0x19, 0x19, 0x15, 0x13, 0x13, 0x11};
        case 'O': return {0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E};
        case 'P': return {0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10};
        case 'R': return {0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11};
        case 'S': return {0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E};
        case 'T': return {0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04};
        case 'U': return {0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E};
        case 'W': return {0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11};
        case '1': return {0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E};
        case '2': return {0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F};
        case '3': return {0x1E, 0x01, 0x01, 0x0E, 0x01, 0x01, 0x1E};
        case '4': return {0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02};
        case '5': return {0x1F, 0x10, 0x10, 0x1E, 0x01, 0x01, 0x1E};
        default: return {0, 0, 0, 0, 0, 0, 0};
    }
}

void drawText(SDL_Renderer* renderer, int x, int y, int scale,
              const std::string& text, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    for (char value : text) {
        const auto rows = glyph(value);
        for (int row = 0; row < 7; ++row) {
            for (int column = 0; column < 5; ++column) {
                if (rows[row] & (1u << (4 - column))) {
                    SDL_Rect pixel{
                        x + column * scale,
                        y + row * scale,
                        scale,
                        scale
                    };
                    SDL_RenderFillRect(renderer, &pixel);
                }
            }
        }
        x += 6 * scale;
    }
}

int buttonForScancode(SDL_Scancode code) {
    switch (code) {
        case SDL_SCANCODE_A:
        case SDL_SCANCODE_LEFT:
            return 0;
        case SDL_SCANCODE_D:
        case SDL_SCANCODE_RIGHT:
            return 1;
        case SDL_SCANCODE_W:
        case SDL_SCANCODE_UP:
        case SDL_SCANCODE_RETURN:
        case SDL_SCANCODE_SPACE:
            return 2;
        case SDL_SCANCODE_K:
        case SDL_SCANCODE_S:
        case SDL_SCANCODE_DOWN:
            return 3;
        case SDL_SCANCODE_M:
        case SDL_SCANCODE_BACKSPACE:
        case SDL_SCANCODE_LSHIFT:
        case SDL_SCANCODE_RSHIFT:
            return 4;
        default:
            return -1;
    }
}

std::array<bool, 5> keyboardButtons(
    const uint8_t* keys,
    const std::array<int, 5>& pulseFrames) {
    std::array<bool, 5> result{};
    result[0] = keys[SDL_SCANCODE_A] || keys[SDL_SCANCODE_LEFT];
    result[1] = keys[SDL_SCANCODE_D] || keys[SDL_SCANCODE_RIGHT];
    result[2] = keys[SDL_SCANCODE_W] || keys[SDL_SCANCODE_UP] ||
                keys[SDL_SCANCODE_RETURN] || keys[SDL_SCANCODE_SPACE];
    result[3] = keys[SDL_SCANCODE_K] || keys[SDL_SCANCODE_S] ||
                keys[SDL_SCANCODE_DOWN];
    result[4] = keys[SDL_SCANCODE_M] || keys[SDL_SCANCODE_BACKSPACE] ||
                keys[SDL_SCANCODE_LSHIFT] ||
                keys[SDL_SCANCODE_RSHIFT];
    for (int index = 0; index < 5; ++index)
        result[index] = result[index] || pulseFrames[index] > 0;
    return result;
}

void applyButtons(Vcoinfall_fast_sim_top* model,
                  const std::array<bool, 5>& buttons) {
    model->btn_left = buttons[0];
    model->btn_right = buttons[1];
    model->btn_action = buttons[2];
    model->btn_kick = buttons[3];
    model->btn_menu = buttons[4];
}

void renderPanel(SDL_Renderer* renderer,
                 const std::array<bool, 5>& buttons) {
    SDL_Rect panel{0, kVideoHeight, kVideoWidth, kPanelHeight};
    SDL_SetRenderDrawColor(renderer, 16, 15, 31, 255);
    SDL_RenderFillRect(renderer, &panel);

    constexpr std::array<SDL_Color, 5> colors{{
        {78, 150, 214, 255},
        {78, 150, 214, 255},
        {255, 200, 74, 255},
        {240, 130, 69, 255},
        {117, 214, 186, 255}
    }};
    constexpr std::array<const char*, 5> labels{{
        "1 LEFT", "2 RIGHT", "3 START", "4 KICK", "5 MENU"
    }};

    for (int index = 0; index < 5; ++index) {
        SDL_Rect box{8 + index * 126, kVideoHeight + 12, 118, 54};
        const auto color = colors[index];
        if (buttons[index]) {
            SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, 255);
            SDL_RenderFillRect(renderer, &box);
        } else {
            SDL_SetRenderDrawColor(renderer, 37, 34, 67, 255);
            SDL_RenderFillRect(renderer, &box);
        }
        SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, 255);
        SDL_RenderDrawRect(renderer, &box);

        const SDL_Color textColor = buttons[index]
            ? SDL_Color{16, 15, 31, 255}
            : SDL_Color{246, 232, 200, 255};
        drawText(renderer, box.x + 14, box.y + 17, 2,
                 labels[index], textColor);
    }
}

RendererPtr createRenderer(SDL_Window* window) {
    RendererPtr renderer{
        SDL_CreateRenderer(
            window, -1,
            SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC)
    };
    if (!renderer) {
        renderer.reset(SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE));
    }
    return renderer;
}

}  // namespace

int main(int argc, char** argv) {
    VerilatedContext context;
    context.commandArgs(argc, argv);

    if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS) != 0) {
        std::fprintf(stderr, "SDL_Init failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }
    std::atexit(SDL_Quit);

    SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "0");
    WindowPtr window{
        SDL_CreateWindow(
            "World IC Cup RTL | A/D Move | Space Start | K Kick | M Menu | "
            "R Reset | Esc Quit",
            SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED,
            960, 840,
            SDL_WINDOW_SHOWN | SDL_WINDOW_RESIZABLE | SDL_WINDOW_ALLOW_HIGHDPI)
    };
    if (!window) {
        std::fprintf(stderr, "SDL_CreateWindow failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }

    RendererPtr renderer = createRenderer(window.get());
    if (!renderer) {
        std::fprintf(stderr, "SDL_CreateRenderer failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }
    SDL_RenderSetLogicalSize(renderer.get(), kVideoWidth, kLogicalHeight);

    TexturePtr texture{
        SDL_CreateTexture(
            renderer.get(), SDL_PIXELFORMAT_ARGB8888,
            SDL_TEXTUREACCESS_STREAMING, kRenderWidth, kRenderHeight)
    };
    if (!texture) {
        std::fprintf(stderr, "SDL_CreateTexture failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }

    auto model = std::make_unique<Vcoinfall_fast_sim_top>(&context);
    std::vector<uint32_t> framebuffer(kActivePixels, 0xFF000000u);
    std::array<int, 5> pulseFrames{};
    std::array<bool, 5> buttons{};
    bool running = true;
    int resetCycles = 16;
    int pixelCount = 0;
    uint64_t simulatedCycles = 0;
    uint64_t completedFrames = 0;
    auto fpsStart = std::chrono::steady_clock::now();
    uint64_t fpsStartFrame = 0;

    model->clk = 0;
    model->resetn = 0;
    applyButtons(model.get(), buttons);
    model->eval();

    while (running && !context.gotFinish()) {
        if ((simulatedCycles & 0x7FFu) == 0) {
            SDL_Event event;
            while (SDL_PollEvent(&event)) {
                if (event.type == SDL_QUIT) {
                    running = false;
                } else if (event.type == SDL_KEYDOWN &&
                           !event.key.repeat) {
                    if (event.key.keysym.scancode == SDL_SCANCODE_ESCAPE) {
                        running = false;
                    } else if (event.key.keysym.scancode ==
                               SDL_SCANCODE_R) {
                        resetCycles = 16;
                        pixelCount = 0;
                        std::fill(framebuffer.begin(), framebuffer.end(),
                                  0xFF000000u);
                    } else {
                        const int button =
                            buttonForScancode(event.key.keysym.scancode);
                        if (button >= 0)
                            pulseFrames[button] =
                                std::max(pulseFrames[button], 2);
                    }
                }
            }

            SDL_PumpEvents();
            buttons = keyboardButtons(SDL_GetKeyboardState(nullptr),
                                      pulseFrames);
            applyButtons(model.get(), buttons);
        }

        model->resetn = resetCycles == 0;
        if (resetCycles > 0) --resetCycles;

        model->clk = 0;
        model->eval();
        context.timeInc(1);
        model->clk = 1;
        model->eval();
        context.timeInc(1);
        ++simulatedCycles;

        if (model->pixel_valid) {
            if (pixelCount < kActivePixels) {
                framebuffer[pixelCount] =
                    0xFF000000u | (static_cast<uint32_t>(model->rgb) &
                                   0x00FFFFFFu);
            }
            ++pixelCount;
        }

        if (pixelCount == kActivePixels) {
            SDL_UpdateTexture(texture.get(), nullptr, framebuffer.data(),
                              kRenderWidth * sizeof(uint32_t));
            SDL_SetRenderDrawColor(renderer.get(), 16, 15, 31, 255);
            SDL_RenderClear(renderer.get());
            SDL_Rect video{0, 0, kVideoWidth, kVideoHeight};
            SDL_RenderCopy(renderer.get(), texture.get(), nullptr, &video);
            renderPanel(renderer.get(), buttons);
            SDL_RenderPresent(renderer.get());

            pixelCount = 0;
            ++completedFrames;
            for (int& frames : pulseFrames)
                if (frames > 0) --frames;

            const auto now = std::chrono::steady_clock::now();
            const auto elapsed =
                std::chrono::duration<double>(now - fpsStart).count();
            if (elapsed >= 1.0) {
                const double fps =
                    static_cast<double>(completedFrames - fpsStartFrame) /
                    elapsed;
                char title[512];
                std::snprintf(
                    title, sizeof(title),
                    "World IC Cup RTL %.1f FPS | A/D Move | Space Start | "
                    "K Kick | M Menu | R Reset | Esc Quit",
                    fps);
                SDL_SetWindowTitle(window.get(), title);
                std::fprintf(stdout, "World IC Cup RTL: %.1f FPS\n", fps);
                std::fflush(stdout);
                fpsStart = now;
                fpsStartFrame = completedFrames;
            }
        } else if (pixelCount > kActivePixels) {
            // This only occurs if reset interrupted an active line. Wait for
            // the newly reset timing generator to start a clean frame.
            pixelCount = 0;
        }
    }

    model->final();
    return EXIT_SUCCESS;
}
