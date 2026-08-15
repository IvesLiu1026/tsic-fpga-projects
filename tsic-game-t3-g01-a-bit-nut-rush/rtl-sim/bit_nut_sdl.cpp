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
#include <unordered_set>
#include <vector>

#ifdef BIT_NUT_FULL_SPEC
#include "Vbit_nut_full_spec_sim_top.h"
using BitNutModel = Vbit_nut_full_spec_sim_top;
#else
#include "Vbit_nut_fast_sim_top.h"
using BitNutModel = Vbit_nut_fast_sim_top;
#endif

namespace {

#ifdef BIT_NUT_FULL_SPEC
constexpr int kRenderWidth = 640;
constexpr int kRenderHeight = 480;
#else
constexpr int kRenderWidth = 320;
constexpr int kRenderHeight = 240;
#endif
constexpr int kVideoWidth = 640;
constexpr int kVideoHeight = 480;
constexpr int kCanvasWidth = 1280;
constexpr int kCanvasHeight = 820;
constexpr int kVideoX = 48;
constexpr int kVideoY = 82;
constexpr int kActivePixels = kRenderWidth * kRenderHeight;

struct Options {
    bool headless = false;
    bool smoke = false;
    bool contractSmoke = false;
    int frames = 0;
    std::string screenshot;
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
};

using WindowPtr = std::unique_ptr<SDL_Window, SdlDeleter>;
using RendererPtr = std::unique_ptr<SDL_Renderer, SdlDeleter>;
using TexturePtr = std::unique_ptr<SDL_Texture, SdlDeleter>;

std::array<uint8_t, 7> glyph(char value) {
    switch (value) {
        case 'A': return {0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11};
        case 'B': return {0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E};
        case 'C': return {0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E};
        case 'D': return {0x1E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1E};
        case 'E': return {0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F};
        case 'F': return {0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10};
        case 'G': return {0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F};
        case 'H': return {0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11};
        case 'I': return {0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x1F};
        case 'J': return {0x07, 0x02, 0x02, 0x02, 0x12, 0x12, 0x0C};
        case 'K': return {0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11};
        case 'L': return {0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F};
        case 'M': return {0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11};
        case 'N': return {0x11, 0x19, 0x19, 0x15, 0x13, 0x13, 0x11};
        case 'O': return {0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E};
        case 'P': return {0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10};
        case 'Q': return {0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D};
        case 'R': return {0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11};
        case 'S': return {0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E};
        case 'T': return {0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04};
        case 'U': return {0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E};
        case 'V': return {0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04};
        case 'W': return {0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11};
        case 'X': return {0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11};
        case 'Y': return {0x11, 0x11, 0x0A, 0x04, 0x04, 0x04, 0x04};
        case 'Z': return {0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F};
        case '0': return {0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E};
        case '1': return {0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E};
        case '2': return {0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F};
        case '3': return {0x1E, 0x01, 0x01, 0x0E, 0x01, 0x01, 0x1E};
        case '4': return {0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02};
        case '5': return {0x1F, 0x10, 0x10, 0x1E, 0x01, 0x01, 0x1E};
        case '6': return {0x0E, 0x10, 0x10, 0x1E, 0x11, 0x11, 0x0E};
        case '7': return {0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08};
        case '8': return {0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E};
        case '9': return {0x0E, 0x11, 0x11, 0x0F, 0x01, 0x01, 0x0E};
        case '-': return {0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00};
        case '+': return {0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00};
        case ':': return {0x00, 0x04, 0x04, 0x00, 0x04, 0x04, 0x00};
        case '/': return {0x01, 0x02, 0x02, 0x04, 0x08, 0x08, 0x10};
        case '.': return {0x00, 0x00, 0x00, 0x00, 0x00, 0x0C, 0x0C};
        default: return {0, 0, 0, 0, 0, 0, 0};
    }
}

void drawText(SDL_Renderer* renderer, int x, int y, int scale,
              const std::string& text, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    for (const char value : text) {
        const auto rows = glyph(value);
        for (int row = 0; row < 7; ++row) {
            for (int column = 0; column < 5; ++column) {
                if (rows[row] & (1u << (4 - column))) {
                    const SDL_Rect pixel{
                        x + column * scale, y + row * scale, scale, scale
                    };
                    SDL_RenderFillRect(renderer, &pixel);
                }
            }
        }
        x += 6 * scale;
    }
}

void fillRect(SDL_Renderer* renderer, const SDL_Rect& rect, SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    SDL_RenderFillRect(renderer, &rect);
}

void outlineRect(SDL_Renderer* renderer, const SDL_Rect& rect,
                 SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    SDL_RenderDrawRect(renderer, &rect);
}

void fillCircle(SDL_Renderer* renderer, int centerX, int centerY, int radius,
                SDL_Color color) {
    SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
    for (int y = -radius; y <= radius; ++y) {
        const int width = static_cast<int>(
            std::sqrt(static_cast<double>(radius * radius - y * y)));
        SDL_RenderDrawLine(
            renderer, centerX - width, centerY + y,
            centerX + width, centerY + y);
    }
}

const char* modeName(int mode) {
    switch (mode) {
        case 0: return "TITLE";
        case 1: return "PLAY";
        case 2: return "PAUSE";
        default: return "OVER";
    }
}

int signed11(uint32_t value) {
    value &= 0x7FFu;
    return (value & 0x400u) != 0
        ? static_cast<int>(value) - 0x800
        : static_cast<int>(value);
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
        case SDL_SCANCODE_SPACE:
        case SDL_SCANCODE_RETURN:
            return 2;
        default:
            return -1;
    }
}

std::array<bool, 3> keyboardButtons(
    const uint8_t* keys,
    const std::array<int, 3>& pulseFrames,
    const std::array<bool, 3>& mouseHeld) {
    std::array<bool, 3> result{};
    result[0] = keys[SDL_SCANCODE_A] || keys[SDL_SCANCODE_LEFT];
    result[1] = keys[SDL_SCANCODE_D] || keys[SDL_SCANCODE_RIGHT];
    result[2] = keys[SDL_SCANCODE_W] || keys[SDL_SCANCODE_UP] ||
                keys[SDL_SCANCODE_SPACE] || keys[SDL_SCANCODE_RETURN];
    for (int index = 0; index < 3; ++index) {
        result[index] =
            result[index] || pulseFrames[index] > 0 || mouseHeld[index];
    }
    return result;
}

void applyButtons(BitNutModel* model,
                  const std::array<bool, 3>& buttons) {
    model->btn_1 = buttons[0];
    model->btn_2 = buttons[1];
    model->btn_3 = buttons[2];
}

SDL_Rect buttonRect(int index) {
    return SDL_Rect{765 + index * 155, 505, 124, 124};
}

int buttonForPoint(int x, int y) {
    for (int index = 0; index < 3; ++index) {
        const SDL_Rect box = buttonRect(index);
        if (x >= box.x && x < box.x + box.w &&
            y >= box.y && y < box.y + box.h) {
            return index;
        }
    }
    return -1;
}

void drawLed(SDL_Renderer* renderer, int x, int y, bool active,
             SDL_Color onColor, const std::string& label) {
    fillCircle(
        renderer, x, y, 7,
        active ? onColor : SDL_Color{38, 48, 55, 255});
    fillCircle(
        renderer, x - 2, y - 2, 2,
        active ? SDL_Color{255, 255, 255, 220}
               : SDL_Color{70, 80, 86, 255});
    drawText(
        renderer, x + 13, y - 5, 1, label,
        active ? SDL_Color{220, 236, 226, 255}
               : SDL_Color{91, 109, 116, 255});
}

void drawPcb(SDL_Renderer* renderer, bool resetActive,
             bool videoDataActive, bool chordActive) {
    const SDL_Rect shadow{758, 117, 468, 192};
    fillRect(renderer, shadow, SDL_Color{0, 0, 0, 110});
    const SDL_Rect pcb{770, 104, 440, 184};
    fillRect(renderer, pcb, SDL_Color{16, 99, 65, 255});
    outlineRect(renderer, pcb, SDL_Color{61, 187, 122, 255});

    // Copper traces and plated mounting holes.
    SDL_SetRenderDrawColor(renderer, 40, 145, 91, 255);
    for (int offset = 0; offset < 5; ++offset) {
        SDL_RenderDrawLine(
            renderer, 805, 135 + offset * 27,
            1135, 135 + offset * 27);
    }
    for (const auto& point : std::array<std::array<int, 2>, 4>{{
             {{784, 118}}, {{1196, 118}}, {{784, 274}}, {{1196, 274}}
         }}) {
        fillCircle(renderer, point[0], point[1], 7,
                   SDL_Color{203, 179, 97, 255});
        fillCircle(renderer, point[0], point[1], 3,
                   SDL_Color{13, 25, 27, 255});
    }

    // USB-JTAG and HDMI connectors extend beyond the board edge.
    const SDL_Rect usb{744, 151, 52, 48};
    fillRect(renderer, usb, SDL_Color{151, 161, 165, 255});
    outlineRect(renderer, usb, SDL_Color{226, 231, 232, 255});
    fillRect(renderer, SDL_Rect{744, 163, 15, 24},
             SDL_Color{31, 38, 43, 255});
    const SDL_Rect hdmi{1187, 144, 48, 61};
    fillRect(renderer, hdmi, SDL_Color{134, 144, 148, 255});
    outlineRect(renderer, hdmi, SDL_Color{218, 225, 227, 255});
    fillRect(renderer, SDL_Rect{1218, 155, 17, 39},
             SDL_Color{25, 31, 35, 255});

    // Header pins.
    for (int x = 815; x <= 1155; x += 20) {
        fillRect(renderer, SDL_Rect{x, 111, 8, 8},
                 SDL_Color{219, 181, 67, 255});
        fillRect(renderer, SDL_Rect{x, 273, 8, 8},
                 SDL_Color{219, 181, 67, 255});
    }

    // Main Gowin FPGA and nearby oscillator/regulators.
    const SDL_Rect fpga{920, 142, 100, 82};
    fillRect(renderer, fpga, SDL_Color{18, 22, 25, 255});
    outlineRect(renderer, fpga, SDL_Color{79, 91, 96, 255});
    for (int x = 925; x < 1018; x += 8) {
        fillRect(renderer, SDL_Rect{x, 137, 3, 5},
                 SDL_Color{185, 180, 157, 255});
        fillRect(renderer, SDL_Rect{x, 224, 3, 5},
                 SDL_Color{185, 180, 157, 255});
    }
    drawText(renderer, 934, 163, 2, "GOWIN", SDL_Color{214, 221, 219, 255});
    drawText(renderer, 932, 188, 1, "GW1NSR-4C", SDL_Color{137, 154, 157, 255});

    fillRect(renderer, SDL_Rect{855, 151, 42, 29},
             SDL_Color{188, 193, 189, 255});
    drawText(renderer, 861, 161, 1, "27M", SDL_Color{41, 48, 49, 255});
    fillRect(renderer, SDL_Rect{1050, 151, 45, 30},
             SDL_Color{25, 31, 33, 255});
    fillRect(renderer, SDL_Rect{1060, 194, 32, 20},
             SDL_Color{29, 34, 37, 255});

    drawText(renderer, 822, 236, 2, "TANG NANO 4K", SDL_Color{235, 245, 232, 255});
    drawText(renderer, 1047, 240, 1, "STYLE BOARD", SDL_Color{161, 219, 188, 255});
    drawText(renderer, 745, 211, 1, "USB-JTAG", SDL_Color{111, 134, 140, 255});
    drawText(renderer, 1176, 213, 1, "HDMI", SDL_Color{111, 134, 140, 255});

    drawLed(renderer, 1090, 126, !resetActive,
            SDL_Color{74, 232, 137, 255}, "PWR");
    drawLed(renderer, 1142, 126, resetActive,
            SDL_Color{249, 132, 74, 255}, "RST");
    drawLed(renderer, 1090, 231, videoDataActive,
            SDL_Color{45, 212, 191, 255}, "RGB");
    drawLed(renderer, 1142, 231, chordActive,
            SDL_Color{249, 199, 79, 255}, "CHORD");
}

void drawPhysicalButton(SDL_Renderer* renderer, int index, bool pressed) {
    static constexpr std::array<SDL_Color, 3> colors{{
        {45, 212, 191, 255},
        {45, 212, 191, 255},
        {249, 199, 79, 255}
    }};
    static constexpr std::array<const char*, 3> topLabels{{
        "BTN1", "BTN2", "BTN3"
    }};
    static constexpr std::array<const char*, 3> bottomLabels{{
        "LEFT  A", "RIGHT D", "ACTION W"
    }};
    const SDL_Rect box = buttonRect(index);
    fillRect(renderer, SDL_Rect{box.x + 4, box.y + 7, box.w, box.h},
             SDL_Color{2, 7, 12, 170});
    fillRect(renderer, box, SDL_Color{40, 48, 58, 255});
    outlineRect(renderer, box, colors[index]);

    for (const auto& point : std::array<std::array<int, 2>, 4>{{
             {{box.x + 16, box.y + 16}},
             {{box.x + box.w - 16, box.y + 16}},
             {{box.x + 16, box.y + box.h - 16}},
             {{box.x + box.w - 16, box.y + box.h - 16}}
         }}) {
        fillCircle(renderer, point[0], point[1], 6,
                   SDL_Color{165, 174, 178, 255});
    }

    const int capY = box.y + (pressed ? 34 : 27);
    const SDL_Rect cap{box.x + 35, capY, 54, 48};
    fillRect(
        renderer, cap,
        pressed ? colors[index] : SDL_Color{78, 88, 95, 255});
    outlineRect(renderer, cap, SDL_Color{198, 207, 208, 255});
    drawText(
        renderer, box.x + 38, box.y + 8, 1, topLabels[index],
        colors[index]);
    drawText(
        renderer, box.x + 27, box.y + 102, 1, bottomLabels[index],
        pressed ? colors[index] : SDL_Color{171, 187, 191, 255});
}

void renderVirtualBoard(SDL_Renderer* renderer,
                        const std::array<bool, 3>& buttons,
                        const BitNutModel* model,
                        bool resetActive, double fps,
                        int bankLedFrames, int menuLedFrames) {
    fillRect(renderer, SDL_Rect{0, 0, kCanvasWidth, kCanvasHeight},
             SDL_Color{7, 12, 20, 255});

    // Restrained lab-bench grid gives the board a physical context.
    SDL_SetRenderDrawColor(renderer, 19, 31, 42, 255);
    for (int x = 0; x < kCanvasWidth; x += 32)
        SDL_RenderDrawLine(renderer, x, 0, x, kCanvasHeight);
    for (int y = 0; y < kCanvasHeight; y += 32)
        SDL_RenderDrawLine(renderer, 0, y, kCanvasWidth, y);

    drawText(renderer, 30, 22, 2, "BIT NUT RUSH", SDL_Color{255, 241, 193, 255});
#ifdef BIT_NUT_FULL_SPEC
    drawText(renderer, 223, 27, 1, "FULL-SPEC PIXEL DOMAIN / VERILATOR",
             SDL_Color{92, 128, 145, 255});
#else
    drawText(renderer, 223, 27, 1, "PRODUCTION RTL / VERILATOR",
             SDL_Color{92, 128, 145, 255});
#endif

    const SDL_Rect bezelShadow{37, 65, 674, 529};
    fillRect(renderer, bezelShadow, SDL_Color{0, 0, 0, 170});
    const SDL_Rect bezel{27, 54, 674, 526};
    fillRect(renderer, bezel, SDL_Color{28, 35, 43, 255});
    outlineRect(renderer, bezel, SDL_Color{101, 119, 128, 255});
    fillRect(renderer, SDL_Rect{40, 72, 656, 498},
             SDL_Color{2, 5, 8, 255});
#ifdef BIT_NUT_FULL_SPEC
    drawText(renderer, 48, 61, 1, "ACTIVE RGB 640X480 / FULL 800X525 SCAN",
             SDL_Color{114, 145, 157, 255});
#else
    drawText(renderer, 48, 61, 1, "ACTIVE RGB 320X240 SAMPLED / RTL PIXELS",
             SDL_Color{114, 145, 157, 255});
#endif
    drawLed(renderer, 647, 65, !resetActive,
            SDL_Color{45, 212, 191, 255}, "");

    drawPcb(
        renderer, resetActive, !resetActive,
        model->debug_chord_active);

    const SDL_Rect status{748, 315, 474, 184};
    fillRect(renderer, status, SDL_Color{12, 23, 32, 245});
    outlineRect(renderer, status, SDL_Color{50, 79, 91, 255});
    drawText(renderer, 768, 333, 1, "LIVE FPGA STATE",
             SDL_Color{45, 212, 191, 255});

    char line[160];
    std::snprintf(
        line, sizeof(line), "MODE %-5s  HP %u  TIME %02u",
        modeName(model->debug_mode),
        static_cast<unsigned>(model->debug_hp),
        static_cast<unsigned>(model->debug_seconds));
    drawText(renderer, 768, 357, 2, line, SDL_Color{225, 234, 231, 255});
    std::snprintf(
        line, sizeof(line), "SCORE %06u  RISK %03u",
        static_cast<unsigned>(model->debug_score),
        static_cast<unsigned>(model->debug_risk));
    drawText(renderer, 768, 384, 2, line, SDL_Color{249, 199, 79, 255});
    std::snprintf(
        line, sizeof(line), "HOST %.1f FPS  TARGET 60HZ  CHORD %02u/45",
        fps, static_cast<unsigned>(model->debug_chord_frames));
    drawText(renderer, 768, 414, 1, line, SDL_Color{137, 161, 170, 255});

#ifdef BIT_NUT_FULL_SPEC
    std::snprintf(
        line, sizeof(line), "25.200MHZ  800X525  BTN %u%u%u  PNR BSRAM 4/10",
        static_cast<unsigned>((model->debug_frontend_pressed >> 2) & 1),
        static_cast<unsigned>((model->debug_frontend_pressed >> 1) & 1),
        static_cast<unsigned>(model->debug_frontend_pressed & 1));
    drawText(renderer, 768, 432, 1, line, SDL_Color{45, 212, 191, 255});
#else
    drawText(renderer, 768, 432, 1, "FAST ACTIVE-PIXEL MODE",
             SDL_Color{137, 161, 170, 255});
#endif

    fillRect(renderer, SDL_Rect{768, 456, 314, 10},
             SDL_Color{32, 43, 50, 255});
    const int chordWidth = std::min(
        314, static_cast<int>(model->debug_chord_frames) * 314 / 45);
    fillRect(renderer, SDL_Rect{768, 456, chordWidth, 10},
             model->debug_chord_frames >= 45
                 ? SDL_Color{184, 59, 255, 255}
                 : SDL_Color{249, 199, 79, 255});
    drawLed(renderer, 1100, 461, bankLedFrames > 0,
            SDL_Color{249, 199, 79, 255}, "BANK");
    drawLed(renderer, 1160, 461, menuLedFrames > 0,
            SDL_Color{184, 59, 255, 255}, "PAUSE");

    for (int index = 0; index < 3; ++index)
        drawPhysicalButton(renderer, index, buttons[index]);

    drawText(renderer, 755, 660, 2, "3-BUTTON CONTROL CONTRACT",
             SDL_Color{255, 241, 193, 255});
    drawText(renderer, 755, 692, 1, "A + D SHORT RELEASE : BANK",
             SDL_Color{249, 199, 79, 255});
    drawText(renderer, 755, 712, 1, "A + D HOLD 0.75S     : PAUSE",
             SDL_Color{184, 59, 255, 255});
    drawText(renderer, 755, 732, 1, "W / SPACE / ENTER    : JUMP START RESUME",
             SDL_Color{45, 212, 191, 255});
    drawText(renderer, 755, 752, 1, "FLIGHT: HOLD W UP / RELEASE DOWN",
             SDL_Color{137, 161, 170, 255});
    drawText(renderer, 755, 782, 1, "R RESET    Q OR ESC QUIT",
             SDL_Color{91, 112, 121, 255});

#ifdef BIT_NUT_FULL_SPEC
    drawText(renderer, 34, 610, 1,
             "SIM: RESET SYNC / 4MS DEBOUNCE / GAME / ROM / 800X525 ACTIVE RGB",
             SDL_Color{45, 212, 191, 255});
    drawText(renderer, 34, 630, 1,
             "PNR: 25.2MHZ TARGET / 35.018MHZ FMAX / 4 OF 10 BSRAM",
             SDL_Color{249, 199, 79, 255});
    drawText(renderer, 34, 650, 1,
             "NOT MODELED: PLL ANALOG / TMDS ELECTRICAL / CABLE LOCK / JTAG",
             SDL_Color{137, 161, 170, 255});
#else
    drawText(renderer, 34, 610, 1,
             "FAST MODE SAMPLES ACTIVE RTL. USE FULL-SPEC FOR 800X525 AND DEBOUNCE.",
             SDL_Color{91, 112, 121, 255});
#endif
}

RendererPtr createRenderer(SDL_Window* window) {
    RendererPtr renderer{
        SDL_CreateRenderer(
            window, -1,
            SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC)
    };
    if (!renderer)
        renderer.reset(SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE));
    return renderer;
}

bool saveRendererBmp(SDL_Renderer* renderer, const std::string& path) {
    int width = 0;
    int height = 0;
    if (SDL_GetRendererOutputSize(renderer, &width, &height) != 0)
        return false;
    SDL_Surface* surface = SDL_CreateRGBSurfaceWithFormat(
        0, width, height, 32, SDL_PIXELFORMAT_ARGB8888);
    if (!surface) return false;
    const bool ok =
        SDL_RenderReadPixels(
            renderer, nullptr, SDL_PIXELFORMAT_ARGB8888,
            surface->pixels, surface->pitch) == 0 &&
        SDL_SaveBMP(surface, path.c_str()) == 0;
    SDL_FreeSurface(surface);
    return ok;
}

Options parseOptions(int argc, char** argv) {
    Options result;
    for (int index = 1; index < argc; ++index) {
        const std::string arg = argv[index];
        if (arg == "--headless") {
            result.headless = true;
        } else if (arg == "--smoke") {
            result.smoke = true;
        } else if (arg == "--contract-smoke") {
            result.headless = true;
            result.smoke = true;
            result.contractSmoke = true;
        } else if (arg == "--frames" && index + 1 < argc) {
            result.frames = std::max(1, std::atoi(argv[++index]));
        } else if (arg == "--screenshot" && index + 1 < argc) {
            result.screenshot = argv[++index];
        } else if (arg == "--help") {
            std::puts(
                "BIT NUT RUSH three-button RTL virtual board\n"
                "  --headless          run without a window\n"
                "  --smoke             auto-press BTN3 to start\n"
#ifdef BIT_NUT_FULL_SPEC
                "  --contract-smoke    verify full raster/input/double-jump\n"
#endif
                "  --frames N          stop after N rendered frames\n"
                "  --screenshot FILE   save the rendered board as BMP\n"
                "Keys: A/Left BTN1, D/Right BTN2, W/Space/Enter BTN3\n"
                "A+D short=bank, A+D 0.75s=pause, R=reset, Q/Esc=quit");
            std::exit(EXIT_SUCCESS);
        }
    }
#ifdef BIT_NUT_FULL_SPEC
    if (result.contractSmoke) result.frames = std::max(result.frames, 12);
#else
    if (result.contractSmoke) {
        std::fputs(
            "ERROR: --contract-smoke requires "
            "run-rtl-play-full-spec.sh\n", stderr);
        std::exit(EXIT_FAILURE);
    }
#endif
    if (result.headless && result.frames == 0) result.frames = 4;
    if (result.headless) result.smoke = true;
    return result;
}

}  // namespace

int main(int argc, char** argv) {
    const Options options = parseOptions(argc, argv);
    VerilatedContext context;
    context.commandArgs(argc, argv);

    WindowPtr window;
    RendererPtr renderer;
    TexturePtr texture;
    if (!options.headless) {
        if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS) != 0) {
            std::fprintf(stderr, "SDL_Init failed: %s\n", SDL_GetError());
            return EXIT_FAILURE;
        }
        std::atexit(SDL_Quit);
        SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "0");
        window.reset(SDL_CreateWindow(
            "BIT NUT RUSH - Tang Nano 4K style RTL virtual board",
            SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED,
            kCanvasWidth, kCanvasHeight,
            SDL_WINDOW_SHOWN | SDL_WINDOW_ALLOW_HIGHDPI));
        if (!window) {
            std::fprintf(stderr, "SDL_CreateWindow failed: %s\n",
                         SDL_GetError());
            return EXIT_FAILURE;
        }
        renderer = createRenderer(window.get());
        if (!renderer) {
            std::fprintf(stderr, "SDL_CreateRenderer failed: %s\n",
                         SDL_GetError());
            return EXIT_FAILURE;
        }
        SDL_RenderSetLogicalSize(
            renderer.get(), kCanvasWidth, kCanvasHeight);
        texture.reset(SDL_CreateTexture(
            renderer.get(), SDL_PIXELFORMAT_ARGB8888,
            SDL_TEXTUREACCESS_STREAMING, kRenderWidth, kRenderHeight));
        if (!texture) {
            std::fprintf(stderr, "SDL_CreateTexture failed: %s\n",
                         SDL_GetError());
            return EXIT_FAILURE;
        }
    }

    auto model = std::make_unique<BitNutModel>(&context);
    std::vector<uint32_t> framebuffer(kActivePixels, 0xFF000000u);
    std::array<int, 3> pulseFrames{};
    std::array<bool, 3> mouseHeld{};
    std::array<bool, 3> buttons{};
    bool running = true;
    bool screenshotSaved = false;
    int resetCycles = 16;
    int pixelCount = 0;
    int bankLedFrames = 0;
    int menuLedFrames = 0;
    uint64_t simulatedCycles = 0;
    uint64_t completedFrames = 0;
    auto fpsStart = std::chrono::steady_clock::now();
    uint64_t fpsStartFrame = 0;
    double fps = 0.0;

#ifdef BIT_NUT_FULL_SPEC
    uint64_t externalResetEdge = 0;
    uint64_t pixelResetReleaseEdge = 0;
    bool timingWindowActive = false;
    uint64_t previousFrameTickCycle = 0;
    uint64_t timingPeriodCount = 0;
    uint64_t timingActiveCount = 0;
    uint64_t timingHsyncLowCount = 0;
    uint64_t timingVsyncLowCount = 0;
    uint64_t measuredPeriod = 0;
    uint64_t measuredActive = 0;
    uint64_t measuredHsyncLow = 0;
    uint64_t measuredVsyncLow = 0;
    bool timingContractFailed = false;
    bool sawDebouncedPress = false;
    uint8_t debouncedButtonMask = 0;
    bool previousDebouncedJump = false;
    unsigned debouncedJumpPressCount = 0;
    uint64_t firstDebouncedJumpEdge = 0;
    bool sawJumpStage1 = false;
    bool sawJumpStage2 = false;
    bool sawUnexpectedJumpStage = false;
    bool previousDebugFrameTick = false;
    bool priorFrameVyValid = false;
    int priorFrameVy = 0;
    bool thirdPressArmed = false;
    bool thirdPressWasAirborneStage2 = false;
    bool thirdRejectVerified = false;
    bool thirdRejectFailed = false;
#endif

    if (options.smoke) {
        buttons[2] = true;
        pulseFrames[2] = 2;
    }
    model->clk = 0;
    model->resetn = 0;
    applyButtons(model.get(), buttons);
    model->eval();

    while (running && !context.gotFinish()) {
        if (!options.headless && (simulatedCycles & 0x7FFu) == 0) {
            SDL_Event event;
            while (SDL_PollEvent(&event)) {
                if (event.type == SDL_QUIT) {
                    running = false;
                } else if (event.type == SDL_KEYDOWN &&
                           !event.key.repeat) {
                    const auto code = event.key.keysym.scancode;
                    if (code == SDL_SCANCODE_Q ||
                        code == SDL_SCANCODE_ESCAPE) {
                        running = false;
                    } else if (code == SDL_SCANCODE_R) {
                        resetCycles = 16;
                        pixelCount = 0;
                        pulseFrames.fill(0);
                        mouseHeld.fill(false);
                        buttons.fill(false);
                        std::fill(
                            framebuffer.begin(), framebuffer.end(),
                            0xFF000000u);
                    } else {
                        const int button = buttonForScancode(code);
                        if (button >= 0)
                            pulseFrames[button] =
                                std::max(pulseFrames[button], 2);
                    }
                } else if (event.type == SDL_MOUSEBUTTONDOWN) {
                    const int button =
                        buttonForPoint(event.button.x, event.button.y);
                    if (button >= 0) mouseHeld[button] = true;
                } else if (event.type == SDL_MOUSEBUTTONUP) {
                    mouseHeld.fill(false);
                }
            }
            SDL_PumpEvents();
            buttons = keyboardButtons(
                SDL_GetKeyboardState(nullptr), pulseFrames, mouseHeld);
            applyButtons(model.get(), buttons);
        }

        model->resetn = resetCycles == 0;
#ifdef BIT_NUT_FULL_SPEC
        if (model->resetn && externalResetEdge == 0)
            externalResetEdge = simulatedCycles + 1;
#endif
        if (resetCycles > 0) --resetCycles;

        model->clk = 0;
        model->eval();
        context.timeInc(1);
        model->clk = 1;
        model->eval();
        context.timeInc(1);
        ++simulatedCycles;

#ifdef BIT_NUT_FULL_SPEC
        if (model->debug_resetn_pixel && pixelResetReleaseEdge == 0)
            pixelResetReleaseEdge = simulatedCycles;
        if (model->debug_frontend_pressed != 0)
            sawDebouncedPress = true;
        debouncedButtonMask |=
            static_cast<uint8_t>(model->debug_frontend_pressed & 0x7u);
        const bool debouncedJump =
            (model->debug_frontend_pressed & 0x4u) != 0;
        if (debouncedJump && !previousDebouncedJump) {
            ++debouncedJumpPressCount;
            if (firstDebouncedJumpEdge == 0)
                firstDebouncedJumpEdge = simulatedCycles;
            if (debouncedJumpPressCount == 3) {
                thirdPressWasAirborneStage2 =
                    model->debug_jump_stage == 2 && priorFrameVyValid;
                thirdPressArmed = thirdPressWasAirborneStage2;
            }
        }
        previousDebouncedJump = debouncedJump;
        if (model->debug_jump_stage == 1)
            sawJumpStage1 = true;
        else if (model->debug_jump_stage == 2)
            sawJumpStage2 = true;
        else if (model->debug_jump_stage > 2)
            sawUnexpectedJumpStage = true;

        // frame_tick becomes visible when timing wraps to (0,0).  The state
        // machine consumes that level on the following edge, so inspect jump
        // velocity one cycle later.  This proves press #3 was not merely
        // observed: it reached an airborne stage-2 frame and only gravity
        // changed vy (+6), instead of incorrectly reloading the -70 impulse.
        if (previousDebugFrameTick) {
            const int currentFrameVy =
                signed11(model->debug_player_vy_q4);
            if (thirdPressArmed) {
                if (model->debug_jump_stage == 2 &&
                    currentFrameVy == priorFrameVy + 6) {
                    thirdRejectVerified = true;
                } else {
                    thirdRejectFailed = true;
                }
                thirdPressArmed = false;
            }
            priorFrameVy = currentFrameVy;
            priorFrameVyValid = true;
        }
        previousDebugFrameTick = model->debug_frame_tick;

        // Count one complete [frame_tick, next frame_tick) window.  This
        // checks the actual pipelined DE/HS/VS emitted by production RTL.
        if (model->debug_frame_tick) {
            if (timingWindowActive) {
                measuredPeriod =
                    simulatedCycles - previousFrameTickCycle;
                measuredActive = timingActiveCount;
                measuredHsyncLow = timingHsyncLowCount;
                measuredVsyncLow = timingVsyncLowCount;
                if (timingPeriodCount > 0 &&
                    (measuredPeriod != 420000 ||
                     measuredActive != 307200 ||
                     measuredHsyncLow != 50400 ||
                     measuredVsyncLow != 1600)) {
                    timingContractFailed = true;
                }
                ++timingPeriodCount;
            }
            timingWindowActive = true;
            previousFrameTickCycle = simulatedCycles;
            timingActiveCount = 0;
            timingHsyncLowCount = 0;
            timingVsyncLowCount = 0;
        }
        if (timingWindowActive) {
            if (model->pixel_valid) ++timingActiveCount;
            if (!model->debug_hsync_n) ++timingHsyncLowCount;
            if (!model->debug_vsync_n) ++timingVsyncLowCount;
        }
#endif

        if (model->debug_bank_event) bankLedFrames = 18;
        if (model->debug_menu_event) menuLedFrames = 18;

        if (model->pixel_valid) {
            if (pixelCount < kActivePixels) {
                framebuffer[pixelCount] =
                    0xFF000000u |
                    (static_cast<uint32_t>(model->rgb) & 0x00FFFFFFu);
            }
            ++pixelCount;
        }

        if (pixelCount == kActivePixels) {
            pixelCount = 0;
            ++completedFrames;
            for (int& frames : pulseFrames)
                if (frames > 0) --frames;
            if (bankLedFrames > 0) --bankLedFrames;
            if (menuLedFrames > 0) --menuLedFrames;

            if (options.headless) {
                if (options.contractSmoke) {
                    // Each transition starts at the end of active video and
                    // remains stable for at least one complete frame, so it
                    // must pass the real 4 ms debounce before frame sampling.
                    // Hold to start/chain jump 1, then release/re-press for
                    // jump 2, and try a third airborne press (which is denied).
                    // The two release gaps exercise BTN1 and BTN2 through the
                    // same active-low/synchronizer/debounce front-end.
                    buttons.fill(false);
                    if (completedFrames <= 2 ||
                        (completedFrames >= 5 &&
                         completedFrames <= 6) ||
                        (completedFrames >= 9 &&
                         completedFrames <= 10)) {
                        buttons[2] = true;
                    }
                    if (completedFrames >= 3 &&
                        completedFrames <= 4) {
                        buttons[0] = true;
                    }
                    if (completedFrames >= 7 &&
                        completedFrames <= 8) {
                        buttons[1] = true;
                    }
                } else {
                    // Release start, then exercise real right/jump inputs.
                    buttons.fill(false);
                    if (completedFrames == 2) {
                        buttons[1] = true;
                        buttons[2] = true;
                    }
                }
                applyButtons(model.get(), buttons);
            } else {
                const auto now = std::chrono::steady_clock::now();
                const double elapsed =
                    std::chrono::duration<double>(now - fpsStart).count();
                if (elapsed >= 1.0) {
                    fps = static_cast<double>(
                        completedFrames - fpsStartFrame) / elapsed;
                    fpsStart = now;
                    fpsStartFrame = completedFrames;
                }

                SDL_UpdateTexture(
                    texture.get(), nullptr, framebuffer.data(),
                    kRenderWidth * sizeof(uint32_t));
                renderVirtualBoard(
                    renderer.get(), buttons, model.get(),
                    resetCycles > 0, fps, bankLedFrames, menuLedFrames);
                const SDL_Rect video{
                    kVideoX, kVideoY, kVideoWidth, kVideoHeight
                };
                SDL_RenderCopy(
                    renderer.get(), texture.get(), nullptr, &video);

                const bool captureNow =
                    !options.screenshot.empty() && !screenshotSaved &&
                    ((options.frames > 0 &&
                      completedFrames >=
                          static_cast<uint64_t>(options.frames)) ||
                     (options.frames == 0 && completedFrames >= 2));
                if (captureNow) {
                    screenshotSaved =
                        saveRendererBmp(renderer.get(), options.screenshot);
                    if (!screenshotSaved) {
                        std::fprintf(
                            stderr, "Unable to save screenshot %s: %s\n",
                            options.screenshot.c_str(), SDL_GetError());
                    }
                }
                SDL_RenderPresent(renderer.get());

                char title[256];
#ifdef BIT_NUT_FULL_SPEC
                const char* simulationKind = "full-spec pixel RTL";
#else
                const char* simulationKind = "fast production RTL";
#endif
                std::snprintf(
                    title, sizeof(title),
                    "BIT NUT RUSH | 3-button %s | %s "
                    "HP%u SCORE%06u RISK%03u",
                    simulationKind,
                    modeName(model->debug_mode),
                    static_cast<unsigned>(model->debug_hp),
                    static_cast<unsigned>(model->debug_score),
                    static_cast<unsigned>(model->debug_risk));
                SDL_SetWindowTitle(window.get(), title);
            }

            if (options.frames > 0 &&
                completedFrames >= static_cast<uint64_t>(options.frames)) {
                running = false;
            }
        } else if (pixelCount > kActivePixels) {
            pixelCount = 0;
        }
    }

    int result = EXIT_SUCCESS;
    if (options.headless) {
        std::unordered_set<uint32_t> colors;
        for (const uint32_t pixel : framebuffer)
            colors.insert(pixel & 0x00FFFFFFu);
#ifdef BIT_NUT_FULL_SPEC
        const uint64_t resetReleaseEdges =
            externalResetEdge != 0 && pixelResetReleaseEdge >= externalResetEdge
                ? pixelResetReleaseEdge - externalResetEdge + 1
                : 0;
        const uint64_t firstDebounceQualification =
            firstDebouncedJumpEdge >= pixelResetReleaseEdge
                ? firstDebouncedJumpEdge - pixelResetReleaseEdge
                : 0;
        const bool fullContractOk =
            !options.contractSmoke ||
            (resetReleaseEdges == 4 &&
             timingPeriodCount > 0 &&
             !timingContractFailed &&
             measuredPeriod == 420000 &&
             measuredActive == 307200 &&
             measuredHsyncLow == 50400 &&
             measuredVsyncLow == 1600 &&
             sawDebouncedPress &&
             (debouncedButtonMask & 0x7u) == 0x7u &&
             firstDebounceQualification >= 100800 &&
             firstDebounceQualification <= 100804 &&
             debouncedJumpPressCount >= 3 &&
             sawJumpStage1 &&
             sawJumpStage2 &&
             thirdPressWasAirborneStage2 &&
             thirdRejectVerified &&
             !thirdRejectFailed &&
             !sawUnexpectedJumpStage);
#else
        const bool fullContractOk = true;
#endif
        if (completedFrames < static_cast<uint64_t>(options.frames) ||
            model->debug_mode != 1 || model->debug_hp == 0 ||
            colors.size() < 9 || !fullContractOk) {
            std::fprintf(
                stderr,
                "FAIL: frames=%llu mode=%u hp=%u colors=%zu",
                static_cast<unsigned long long>(completedFrames),
                static_cast<unsigned>(model->debug_mode),
                static_cast<unsigned>(model->debug_hp), colors.size());
#ifdef BIT_NUT_FULL_SPEC
            std::fprintf(
                stderr,
                " reset_edges=%llu periods=%llu period=%llu active=%llu "
                "hsync_low=%llu vsync_low=%llu debounce_cycles=%llu "
                "buttons=%u jump1=%u jump_presses=%u jump2=%u third_stage2=%u "
                "third_verified=%u third_failed=%u stage3=%u",
                static_cast<unsigned long long>(resetReleaseEdges),
                static_cast<unsigned long long>(timingPeriodCount),
                static_cast<unsigned long long>(measuredPeriod),
                static_cast<unsigned long long>(measuredActive),
                static_cast<unsigned long long>(measuredHsyncLow),
                static_cast<unsigned long long>(measuredVsyncLow),
                static_cast<unsigned long long>(
                    firstDebounceQualification),
                static_cast<unsigned>(debouncedButtonMask),
                static_cast<unsigned>(sawJumpStage1),
                debouncedJumpPressCount,
                static_cast<unsigned>(sawJumpStage2),
                static_cast<unsigned>(thirdPressWasAirborneStage2),
                static_cast<unsigned>(thirdRejectVerified),
                static_cast<unsigned>(thirdRejectFailed),
                static_cast<unsigned>(sawUnexpectedJumpStage));
            if (timingContractFailed)
                std::fputs(" timing_sticky_failed=1", stderr);
#endif
            std::fputc('\n', stderr);
            result = EXIT_FAILURE;
        } else {
            std::printf(
                "PASS: Verilator three-button board frames=%llu mode=%s "
                "hp=%u score=%u risk=%u colors=%zu\n",
                static_cast<unsigned long long>(completedFrames),
                modeName(model->debug_mode),
                static_cast<unsigned>(model->debug_hp),
                static_cast<unsigned>(model->debug_score),
                static_cast<unsigned>(model->debug_risk), colors.size());
#ifdef BIT_NUT_FULL_SPEC
            if (options.contractSmoke) {
                std::printf(
                    "PASS: full-spec contract reset=%llu edges "
                    "frame=%llu clocks active=%llu hsync-low=%llu "
                    "vsync-low=%llu debounce=%llu clocks buttons=111 "
                    "presses=%u "
                    "jump=1+2 third=blocked\n",
                    static_cast<unsigned long long>(resetReleaseEdges),
                    static_cast<unsigned long long>(measuredPeriod),
                    static_cast<unsigned long long>(measuredActive),
                    static_cast<unsigned long long>(measuredHsyncLow),
                    static_cast<unsigned long long>(measuredVsyncLow),
                    static_cast<unsigned long long>(
                        firstDebounceQualification),
                    debouncedJumpPressCount);
            }
#endif
        }
    } else if (!options.screenshot.empty() && !screenshotSaved) {
        result = EXIT_FAILURE;
    }

    model->final();
    return result;
}
