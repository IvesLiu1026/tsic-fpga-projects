#define SDL_MAIN_HANDLED
#include <SDL.h>
#include <verilated.h>

#include "Vdino_full_spec_sim_top.h"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <thread>
#include <unordered_set>
#include <vector>

namespace {

using Model = Vdino_full_spec_sim_top;

constexpr int kVideoWidth = 640;
constexpr int kVideoHeight = 480;
constexpr int kActivePixels = kVideoWidth * kVideoHeight;
constexpr uint64_t kFrameClocks = 800ull * 525ull;
constexpr uint64_t kHsyncClocks = 96ull * 525ull;
constexpr uint64_t kVsyncClocks = 2ull * 800ull;
constexpr int kCanvasWidth = 1280;
constexpr int kCanvasHeight = 720;
constexpr int kScreenX = 36;
constexpr int kScreenY = 94;

struct Options {
	bool headless = false;
	bool smoke = false;
	bool uncapped = false;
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
	void operator()(SDL_Surface* value) const {
		if (value) SDL_FreeSurface(value);
	}
};

using WindowPtr = std::unique_ptr<SDL_Window, SdlDeleter>;
using RendererPtr = std::unique_ptr<SDL_Renderer, SdlDeleter>;
using TexturePtr = std::unique_ptr<SDL_Texture, SdlDeleter>;
using SurfacePtr = std::unique_ptr<SDL_Surface, SdlDeleter>;

void fillRect(SDL_Renderer* renderer, const SDL_Rect& rect, SDL_Color color) {
	SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
	SDL_RenderFillRect(renderer, &rect);
}

void outlineRect(SDL_Renderer* renderer, const SDL_Rect& rect, SDL_Color color) {
	SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
	SDL_RenderDrawRect(renderer, &rect);
}

std::array<uint8_t, 7> glyph(char value) {
	switch (value) {
		case 'A': return {14, 17, 17, 31, 17, 17, 17};
		case 'B': return {30, 17, 17, 30, 17, 17, 30};
		case 'C': return {14, 17, 16, 16, 16, 17, 14};
		case 'D': return {30, 17, 17, 17, 17, 17, 30};
		case 'E': return {31, 16, 16, 30, 16, 16, 31};
		case 'F': return {31, 16, 16, 30, 16, 16, 16};
		case 'G': return {14, 17, 16, 23, 17, 17, 14};
		case 'H': return {17, 17, 17, 31, 17, 17, 17};
		case 'I': return {31, 4, 4, 4, 4, 4, 31};
		case 'J': return {7, 2, 2, 2, 18, 18, 12};
		case 'K': return {17, 18, 20, 24, 20, 18, 17};
		case 'L': return {16, 16, 16, 16, 16, 16, 31};
		case 'M': return {17, 27, 21, 21, 17, 17, 17};
		case 'N': return {17, 25, 21, 19, 17, 17, 17};
		case 'O': return {14, 17, 17, 17, 17, 17, 14};
		case 'P': return {30, 17, 17, 30, 16, 16, 16};
		case 'Q': return {14, 17, 17, 17, 21, 18, 13};
		case 'R': return {30, 17, 17, 30, 20, 18, 17};
		case 'S': return {15, 16, 16, 14, 1, 1, 30};
		case 'T': return {31, 4, 4, 4, 4, 4, 4};
		case 'U': return {17, 17, 17, 17, 17, 17, 14};
		case 'V': return {17, 17, 17, 17, 17, 10, 4};
		case 'W': return {17, 17, 17, 21, 21, 21, 10};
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
		case '+': return {0, 4, 4, 31, 4, 4, 0};
		default: return {0, 0, 0, 0, 0, 0, 0};
	}
}

void drawText(
	SDL_Renderer* renderer,
	int x,
	int y,
	int scale,
	const std::string& text,
	SDL_Color color
) {
	SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
	for (const char raw : text) {
		const char value = raw >= 'a' && raw <= 'z'
			? static_cast<char>(raw - 32) : raw;
		const auto rows = glyph(value);
		for (int row = 0; row < 7; ++row) {
			for (int column = 0; column < 5; ++column) {
				if ((rows[row] & (1u << (4 - column))) == 0) continue;
				fillRect(
					renderer,
					SDL_Rect{x + column * scale, y + row * scale, scale, scale},
					color
				);
			}
		}
		x += 6 * scale;
	}
}

void fillCircle(
	SDL_Renderer* renderer,
	int centerX,
	int centerY,
	int radius,
	SDL_Color color
) {
	SDL_SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);
	for (int y = -radius; y <= radius; ++y) {
		int x = 0;
		while ((x + 1) * (x + 1) + y * y <= radius * radius) ++x;
		SDL_RenderDrawLine(renderer, centerX - x, centerY + y, centerX + x, centerY + y);
	}
}

const char* stateName(unsigned state) {
	switch (state) {
		case 0: return "TITLE";
		case 1: return "SKIN";
		case 2: return "START";
		case 3: return "PLAY";
		case 4: return "PAUSE";
		case 5: return "OVER WIPE";
		case 6: return "GAME OVER";
		default: return "UNKNOWN";
	}
}

SDL_Rect buttonRect(int index) {
	return SDL_Rect{742 + index * 122, 542, 108, 108};
}

int buttonForPoint(int x, int y) {
	for (int index = 0; index < 4; ++index) {
		const SDL_Rect rect = buttonRect(index);
		if (x >= rect.x && x < rect.x + rect.w &&
			y >= rect.y && y < rect.y + rect.h) {
			return index;
		}
	}
	return -1;
}

void drawLed(
	SDL_Renderer* renderer,
	int x,
	int y,
	bool active,
	SDL_Color on,
	const std::string& label
) {
	fillCircle(
		renderer,
		x,
		y,
		8,
		active ? on : SDL_Color{30, 47, 44, 255}
	);
	drawText(
		renderer,
		x + 16,
		y - 4,
		1,
		label,
		active ? SDL_Color{220, 241, 224, 255}
			   : SDL_Color{93, 120, 110, 255}
	);
}

void drawButton(
	SDL_Renderer* renderer,
	int index,
	bool pressed,
	const std::string& label,
	const std::string& pin,
	SDL_Color accent
) {
	const SDL_Rect base = buttonRect(index);
	fillRect(renderer, SDL_Rect{base.x + 4, base.y + 6, base.w, base.h},
		SDL_Color{0, 0, 0, 120});
	fillRect(renderer, base, SDL_Color{29, 39, 46, 255});
	outlineRect(renderer, base, SDL_Color{84, 107, 111, 255});
	const int capY = base.y + (pressed ? 25 : 19);
	fillCircle(
		renderer,
		base.x + base.w / 2,
		capY + 22,
		24,
		pressed ? accent : SDL_Color{76, 91, 91, 255}
	);
	outlineRect(
		renderer,
		SDL_Rect{base.x + 14, base.y + 72, base.w - 28, 1},
		SDL_Color{76, 101, 104, 255}
	);
	drawText(renderer, base.x + 14, base.y + 80, 1, label,
		pressed ? accent : SDL_Color{177, 196, 190, 255});
	drawText(renderer, base.x + 30, base.y + 96, 1, "PIN " + pin,
		SDL_Color{86, 111, 110, 255});
}

uint32_t toArgb(uint32_t bgr) {
	const uint32_t red = bgr & 0xffu;
	const uint32_t green = (bgr >> 8) & 0xffu;
	const uint32_t blue = (bgr >> 16) & 0xffu;
	return 0xff000000u | (red << 16) | (green << 8) | blue;
}

void renderVirtualBoard(
	SDL_Renderer* renderer,
	SDL_Texture* texture,
	const std::vector<uint32_t>& framebuffer,
	const std::array<bool, 4>& buttons,
	const Model& model,
	uint64_t frameClocks,
	uint64_t activeClocks
) {
	fillRect(renderer, SDL_Rect{0, 0, kCanvasWidth, kCanvasHeight},
		SDL_Color{7, 10, 15, 255});
	SDL_SetRenderDrawColor(renderer, 24, 26, 32, 255);
	for (int x = 0; x < kCanvasWidth; x += 32)
		SDL_RenderDrawLine(renderer, x, 0, x, kCanvasHeight);
	for (int y = 0; y < kCanvasHeight; y += 32)
		SDL_RenderDrawLine(renderer, 0, y, kCanvasWidth, y);

	drawText(renderer, 34, 22, 3, "DINO GAME", SDL_Color{238, 212, 140, 255});
	drawText(renderer, 332, 29, 1, "PRODUCTION PIXEL RTL VIRTUAL BOARD",
		SDL_Color{104, 205, 170, 255});

	fillRect(renderer, SDL_Rect{kScreenX - 20, kScreenY - 28, 680, 536},
		SDL_Color{20, 23, 28, 255});
	outlineRect(renderer, SDL_Rect{kScreenX - 20, kScreenY - 28, 680, 536},
		SDL_Color{91, 96, 102, 255});
	fillRect(renderer, SDL_Rect{kScreenX - 8, kScreenY - 8, 656, 496},
		SDL_Color{0, 0, 0, 255});
	SDL_UpdateTexture(texture, nullptr, framebuffer.data(),
		kVideoWidth * static_cast<int>(sizeof(uint32_t)));
	const SDL_Rect videoRect{kScreenX, kScreenY, kVideoWidth, kVideoHeight};
	SDL_RenderCopy(renderer, texture, nullptr, &videoRect);
	SDL_SetRenderDrawBlendMode(renderer, SDL_BLENDMODE_BLEND);
	SDL_SetRenderDrawColor(renderer, 8, 4, 12, 36);
	for (int y = kScreenY + 2; y < kScreenY + kVideoHeight; y += 4)
		SDL_RenderDrawLine(renderer, kScreenX, y, kScreenX + kVideoWidth, y);
	SDL_SetRenderDrawBlendMode(renderer, SDL_BLENDMODE_NONE);
	drawText(renderer, kScreenX, 602, 1, "HDMI MONITOR: RTL RGB + SVO TIMING",
		SDL_Color{105, 117, 121, 255});

	const SDL_Rect pcb{726, 78, 510, 292};
	fillRect(renderer, SDL_Rect{734, 87, 510, 292}, SDL_Color{0, 0, 0, 120});
	fillRect(renderer, pcb, SDL_Color{12, 91, 60, 255});
	outlineRect(renderer, pcb, SDL_Color{62, 190, 127, 255});
	SDL_SetRenderDrawColor(renderer, 33, 140, 94, 255);
	for (int x = 748; x < 1212; x += 28)
		SDL_RenderDrawLine(renderer, x, 98, 1208 - (x % 23), 344);
	for (int x = 746; x < 1219; x += 24) {
		fillRect(renderer, SDL_Rect{x, 84, 8, 8}, SDL_Color{215, 177, 65, 255});
		fillRect(renderer, SDL_Rect{x, 356, 8, 8}, SDL_Color{215, 177, 65, 255});
	}

	fillRect(renderer, SDL_Rect{886, 142, 132, 104}, SDL_Color{18, 22, 24, 255});
	outlineRect(renderer, SDL_Rect{886, 142, 132, 104},
		SDL_Color{91, 103, 101, 255});
	drawText(renderer, 906, 174, 2, "GOWIN", SDL_Color{219, 230, 220, 255});
	drawText(renderer, 901, 209, 1, "GW1NSR-4C", SDL_Color{127, 151, 142, 255});
	fillRect(renderer, SDL_Rect{776, 150, 62, 42}, SDL_Color{177, 184, 177, 255});
	drawText(renderer, 789, 166, 1, "27M", SDL_Color{37, 45, 43, 255});
	fillRect(renderer, SDL_Rect{1134, 134, 76, 58}, SDL_Color{143, 151, 151, 255});
	fillRect(renderer, SDL_Rect{1190, 147, 20, 32}, SDL_Color{23, 29, 29, 255});
	drawText(renderer, 1124, 207, 1, "HDMI", SDL_Color{215, 226, 219, 255});
	fillRect(renderer, SDL_Rect{704, 148, 45, 52}, SDL_Color{150, 157, 153, 255});
	fillRect(renderer, SDL_Rect{704, 162, 16, 24}, SDL_Color{24, 31, 30, 255});
	drawText(renderer, 761, 303, 2, "TANG NANO 4K", SDL_Color{236, 244, 228, 255});

	drawLed(renderer, 1048, 153, model.debug_resetn_pixel,
		SDL_Color{72, 235, 132, 255}, "PWR");
	drawLed(renderer, 1048, 182, model.pixel_valid,
		SDL_Color{73, 192, 255, 255}, "RGB");
	drawLed(renderer, 1048, 211, model.debug_obj_valid != 0,
		SDL_Color{255, 178, 71, 255}, "OBJECT");

	SDL_SetRenderDrawColor(renderer, 42, 57, 61, 255);
	SDL_RenderDrawLine(renderer, 726, 392, 1236, 392);
	drawText(renderer, 738, 409, 1, "PIXEL CLOCK 25.2 MHZ",
		SDL_Color{91, 125, 121, 255});
	drawText(renderer, 738, 431, 1,
		"FRAME " + std::to_string(frameClocks) + " / ACTIVE " +
			std::to_string(activeClocks),
		SDL_Color{91, 125, 121, 255});
	drawText(renderer, 738, 456, 2,
		std::string("STATE ") + stateName(model.debug_game_state),
		SDL_Color{232, 220, 178, 255});
	drawText(renderer, 738, 484, 1,
		"TIME " + std::to_string(model.debug_timer) +
			"  SCORE " + std::to_string(model.debug_score) +
			"  SKIN " + std::to_string(model.debug_selected_skin + 1),
		SDL_Color{189, 203, 191, 255});
	drawText(renderer, 738, 507, 1,
		"PLAYER X " + std::to_string(model.debug_player_x) +
			"  SLOTS " + std::to_string(model.debug_obj_valid),
		SDL_Color{116, 152, 143, 255});

	drawButton(renderer, 0, buttons[0], "LEFT", "13",
		SDL_Color{89, 190, 255, 255});
	drawButton(renderer, 1, buttons[1], "RIGHT", "17",
		SDL_Color{89, 190, 255, 255});
	drawButton(renderer, 2, buttons[2], "START", "15",
		SDL_Color{246, 194, 91, 255});
	drawButton(renderer, 3, buttons[3], "SKILL", "18",
		SDL_Color{235, 108, 121, 255});
	drawText(renderer, 34, 674, 1,
		"RTL: RESET + 4X SYNC/DEBOUNCE + GAME CORE + SVO ENC",
		SDL_Color{86, 109, 107, 255});
	drawText(renderer, 738, 674, 1,
		"A/D MOVE  ENTER START  P/Q/ESC SKILL  R RESET  X EXIT",
		SDL_Color{105, 139, 132, 255});
	drawText(renderer, 34, 697, 1,
		"PLL ANALOG / OSER10 / TMDS ELECTRICAL / CABLE ARE NOT MODELED",
		SDL_Color{83, 92, 96, 255});
}

Options parseOptions(int argc, char** argv) {
	Options options;
	for (int index = 1; index < argc; ++index) {
		const std::string arg = argv[index];
		if (arg == "--headless") {
			options.headless = true;
		} else if (arg == "--smoke") {
			options.smoke = true;
		} else if (arg == "--uncapped") {
			options.uncapped = true;
		} else if (arg == "--frames" && index + 1 < argc) {
			options.frames = std::max(1, std::atoi(argv[++index]));
		} else if (arg == "--screenshot" && index + 1 < argc) {
			options.screenshot = argv[++index];
		} else if (arg == "--help") {
			std::puts(
				"DINO GAME full-spec RTL virtual Tang Nano 4K\n"
				"  --headless          run without opening a window\n"
				"  --smoke             exercise all four debounced buttons\n"
				"  --frames N          stop after N complete RTL frames\n"
				"  --screenshot FILE   save the virtual board as BMP\n"
				"  --uncapped          disable interactive 60 Hz presentation cap\n"
				"Keys: A/Left, D/Right, Enter/Space, P/Q/Esc; R reset; X quit"
			);
			std::exit(EXIT_SUCCESS);
		} else {
			std::fprintf(stderr, "Unknown option: %s\n", arg.c_str());
			std::exit(2);
		}
	}
	if (options.smoke) options.frames = std::max(options.frames, 52);
	return options;
}

std::array<bool, 4> smokeButtons(uint64_t completedFrames) {
	std::array<bool, 4> buttons{};
	if (completedFrames >= 2 && completedFrames < 5) {
		buttons[2] = true;
	} else if (completedFrames >= 23 && completedFrames < 27) {
		buttons[0] = true;
	} else if (completedFrames >= 30 && completedFrames < 34) {
		buttons[1] = true;
	} else if (completedFrames >= 37 && completedFrames < 40) {
		buttons[3] = true;
	} else if (completedFrames >= 44 && completedFrames < 47) {
		buttons[3] = true;
	}
	return buttons;
}

void applyButtons(Model* model, const std::array<bool, 4>& buttons) {
	model->btn_left_pressed = buttons[0];
	model->btn_right_pressed = buttons[1];
	model->btn_start_pressed = buttons[2];
	model->btn_skill_pressed = buttons[3];
}

RendererPtr createRenderer(SDL_Window* window) {
	RendererPtr renderer{SDL_CreateRenderer(
		window, -1, SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC)};
	if (!renderer)
		renderer.reset(SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE));
	return renderer;
}

bool saveVirtualBoard(
	const std::string& path,
	const std::vector<uint32_t>& framebuffer,
	const std::array<bool, 4>& buttons,
	const Model& model,
	uint64_t frameClocks,
	uint64_t activeClocks
) {
	SurfacePtr surface{SDL_CreateRGBSurfaceWithFormat(
		0, kCanvasWidth, kCanvasHeight, 32, SDL_PIXELFORMAT_ARGB8888)};
	if (!surface) return false;
	RendererPtr renderer{SDL_CreateSoftwareRenderer(surface.get())};
	if (!renderer) return false;
	TexturePtr texture{SDL_CreateTexture(
		renderer.get(), SDL_PIXELFORMAT_ARGB8888,
		SDL_TEXTUREACCESS_STREAMING, kVideoWidth, kVideoHeight)};
	if (!texture) return false;
	renderVirtualBoard(
		renderer.get(), texture.get(), framebuffer, buttons, model,
		frameClocks, activeClocks
	);
	SDL_RenderPresent(renderer.get());
	return SDL_SaveBMP(surface.get(), path.c_str()) == 0;
}

}  // namespace

int main(int argc, char** argv) {
	const Options options = parseOptions(argc, argv);
	SDL_SetMainReady();
	if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS) != 0) {
		std::fprintf(stderr, "SDL_Init failed: %s\n", SDL_GetError());
		return EXIT_FAILURE;
	}
	std::atexit(SDL_Quit);

	VerilatedContext context;
	context.commandArgs(argc, argv);
	auto model = std::make_unique<Model>(&context);
	std::vector<uint32_t> framebuffer(kActivePixels, 0xff000000u);
	std::array<bool, 4> buttons{};
	std::array<bool, 4> mouseButtons{};

	WindowPtr window;
	RendererPtr renderer;
	TexturePtr texture;
	if (!options.headless) {
		window.reset(SDL_CreateWindow(
			"DINO GAME - production RTL virtual Tang Nano 4K",
			SDL_WINDOWPOS_CENTERED,
			SDL_WINDOWPOS_CENTERED,
			kCanvasWidth,
			kCanvasHeight,
			SDL_WINDOW_SHOWN | SDL_WINDOW_ALLOW_HIGHDPI
		));
		if (!window) {
			std::fprintf(stderr, "SDL_CreateWindow failed: %s\n", SDL_GetError());
			return EXIT_FAILURE;
		}
		renderer = createRenderer(window.get());
		if (!renderer) {
			std::fprintf(stderr, "SDL_CreateRenderer failed: %s\n", SDL_GetError());
			return EXIT_FAILURE;
		}
		SDL_RenderSetLogicalSize(renderer.get(), kCanvasWidth, kCanvasHeight);
		texture.reset(SDL_CreateTexture(
			renderer.get(), SDL_PIXELFORMAT_ARGB8888,
			SDL_TEXTUREACCESS_STREAMING, kVideoWidth, kVideoHeight
		));
		if (!texture) {
			std::fprintf(stderr, "SDL_CreateTexture failed: %s\n", SDL_GetError());
			return EXIT_FAILURE;
		}
	}

	bool running = true;
	int resetCycles = 32;
	uint64_t simulatedCycles = 0;
	uint64_t completedFrames = 0;
	uint64_t previousFrameStartCycle = 0;
	uint64_t measuredFrameClocks = 0;
	uint64_t measuredActiveClocks = 0;
	uint64_t measuredHsyncClocks = 0;
	uint64_t measuredVsyncClocks = 0;
	uint64_t windowActiveClocks = 0;
	uint64_t windowHsyncClocks = 0;
	uint64_t windowVsyncClocks = 0;
	bool timingWindow = false;
	bool timingFailed = false;
	bool previousFrameStart = false;
	size_t activeIndex = 0;
	uint8_t pressedMask = 0;
	unsigned minPlayerX = 1023;
	unsigned maxPlayerX = 0;
	bool screenshotSaved = false;
	auto frameDeadline = std::chrono::steady_clock::now();

	if (options.smoke) buttons = smokeButtons(0);
	model->clk = 0;
	model->ext_resetn = 0;
	applyButtons(model.get(), buttons);
	model->eval();

	while (running && !context.gotFinish()) {
		if (!options.headless && (simulatedCycles & 0x7ffu) == 0) {
			SDL_Event event;
			while (SDL_PollEvent(&event)) {
				if (event.type == SDL_QUIT) {
					running = false;
				} else if (event.type == SDL_KEYDOWN && !event.key.repeat) {
					const auto code = event.key.keysym.scancode;
					if (code == SDL_SCANCODE_X) {
						running = false;
					} else if (code == SDL_SCANCODE_R) {
						resetCycles = 32;
						std::fill(framebuffer.begin(), framebuffer.end(), 0xff000000u);
					}
				} else if (event.type == SDL_MOUSEBUTTONDOWN) {
					const int index = buttonForPoint(event.button.x, event.button.y);
					if (index >= 0) mouseButtons[index] = true;
				} else if (event.type == SDL_MOUSEBUTTONUP) {
					mouseButtons.fill(false);
				}
			}
			SDL_PumpEvents();
			const Uint8* keys = SDL_GetKeyboardState(nullptr);
			buttons[0] = keys[SDL_SCANCODE_A] || keys[SDL_SCANCODE_LEFT] || mouseButtons[0];
			buttons[1] = keys[SDL_SCANCODE_D] || keys[SDL_SCANCODE_RIGHT] || mouseButtons[1];
			buttons[2] = keys[SDL_SCANCODE_SPACE] || keys[SDL_SCANCODE_RETURN] || mouseButtons[2];
			buttons[3] = keys[SDL_SCANCODE_P] || keys[SDL_SCANCODE_Q] ||
				keys[SDL_SCANCODE_ESCAPE] || keys[SDL_SCANCODE_BACKSPACE] || mouseButtons[3];
			applyButtons(model.get(), buttons);
		}

		model->ext_resetn = resetCycles == 0;
		if (resetCycles > 0) --resetCycles;

		model->clk = 0;
		model->eval();
		context.timeInc(1);
		model->clk = 1;
		model->eval();
		context.timeInc(1);
		++simulatedCycles;

		pressedMask |= static_cast<uint8_t>(model->debug_pressed & 0x0fu);
		minPlayerX = std::min(minPlayerX, static_cast<unsigned>(model->debug_player_x));
		maxPlayerX = std::max(maxPlayerX, static_cast<unsigned>(model->debug_player_x));

		const bool frameStart = model->frame_start;
		if (frameStart && !previousFrameStart) {
			if (timingWindow) {
				measuredFrameClocks = simulatedCycles - previousFrameStartCycle;
				measuredActiveClocks = windowActiveClocks;
				measuredHsyncClocks = windowHsyncClocks;
				measuredVsyncClocks = windowVsyncClocks;
				if (measuredFrameClocks != kFrameClocks ||
					measuredActiveClocks != kActivePixels ||
					measuredHsyncClocks != kHsyncClocks ||
					measuredVsyncClocks != kVsyncClocks ||
					activeIndex != kActivePixels) {
					timingFailed = true;
				} else {
					++completedFrames;
					if (options.smoke) {
						buttons = smokeButtons(completedFrames);
						applyButtons(model.get(), buttons);
					}
					if (!options.headless) {
						renderVirtualBoard(
							renderer.get(), texture.get(), framebuffer, buttons,
							*model, measuredFrameClocks, measuredActiveClocks
						);
						SDL_RenderPresent(renderer.get());
						if (!options.uncapped) {
							frameDeadline += std::chrono::microseconds(16667);
							std::this_thread::sleep_until(frameDeadline);
							if (std::chrono::steady_clock::now() - frameDeadline >
								std::chrono::seconds(1)) {
								frameDeadline = std::chrono::steady_clock::now();
							}
						}
					}
				}
			}
			timingWindow = true;
			previousFrameStartCycle = simulatedCycles;
			windowActiveClocks = 0;
			windowHsyncClocks = 0;
			windowVsyncClocks = 0;
			activeIndex = 0;
		}
		previousFrameStart = frameStart;

		if (timingWindow) {
			if (model->pixel_valid) {
				if (activeIndex < framebuffer.size())
					framebuffer[activeIndex] = toArgb(model->rgb);
				++activeIndex;
				++windowActiveClocks;
			}
			if (model->hsync) ++windowHsyncClocks;
			if (model->vsync) ++windowVsyncClocks;
		}

		if (options.frames > 0 &&
			completedFrames >= static_cast<uint64_t>(options.frames)) {
			running = false;
		}
	}

	if (!options.screenshot.empty()) {
		screenshotSaved = saveVirtualBoard(
			options.screenshot, framebuffer, buttons, *model,
			measuredFrameClocks, measuredActiveClocks
		);
	}

	std::unordered_set<uint32_t> colors;
	for (const uint32_t pixel : framebuffer)
		colors.insert(pixel & 0x00ffffffu);

	const bool smokeOk = !options.smoke || (
		completedFrames >= static_cast<uint64_t>(options.frames) &&
		!timingFailed &&
		measuredFrameClocks == kFrameClocks &&
		measuredActiveClocks == kActivePixels &&
		measuredHsyncClocks == kHsyncClocks &&
		measuredVsyncClocks == kVsyncClocks &&
		pressedMask == 0x0fu &&
		minPlayerX < maxPlayerX &&
		model->debug_game_state == 3 &&
		colors.size() >= 12
	);
	const bool screenshotOk = options.screenshot.empty() || screenshotSaved;

	if (!smokeOk || !screenshotOk) {
		std::fprintf(
			stderr,
			"FAIL: frames=%llu frame=%llu active=%llu hs=%llu vs=%llu "
			"buttons=%u state=%u x=%u..%u colors=%zu screenshot=%u\n",
			static_cast<unsigned long long>(completedFrames),
			static_cast<unsigned long long>(measuredFrameClocks),
			static_cast<unsigned long long>(measuredActiveClocks),
			static_cast<unsigned long long>(measuredHsyncClocks),
			static_cast<unsigned long long>(measuredVsyncClocks),
			static_cast<unsigned>(pressedMask),
			static_cast<unsigned>(model->debug_game_state),
			minPlayerX,
			maxPlayerX,
			colors.size(),
			static_cast<unsigned>(screenshotSaved)
		);
		model->final();
		return EXIT_FAILURE;
	}

	if (options.smoke) {
		std::printf(
			"PASS: DINO GAME full-spec RTL board frames=%llu state=%s "
			"timer=%u score=%u colors=%zu buttons=1111 x=%u..%u\n",
			static_cast<unsigned long long>(completedFrames),
			stateName(model->debug_game_state),
			static_cast<unsigned>(model->debug_timer),
			static_cast<unsigned>(model->debug_score),
			colors.size(),
			minPlayerX,
			maxPlayerX
		);
		std::printf(
			"PASS: 800x525 frame=%llu active=%llu hsync=%llu vsync=%llu "
			"with reset + 4x sync/debounce + game_core + svo_enc\n",
			static_cast<unsigned long long>(measuredFrameClocks),
			static_cast<unsigned long long>(measuredActiveClocks),
			static_cast<unsigned long long>(measuredHsyncClocks),
			static_cast<unsigned long long>(measuredVsyncClocks)
		);
	}
	if (screenshotSaved)
		std::printf("PASS: saved virtual-board screenshot %s\n",
			options.screenshot.c_str());

	model->final();
	return EXIT_SUCCESS;
}
