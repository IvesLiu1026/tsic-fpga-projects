#define SDL_MAIN_HANDLED
#include <SDL.h>
#include <verilated.h>

#include "Vsky_unlock_full_spec_sim_top.h"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <unordered_set>
#include <vector>

namespace {

using Model = Vsky_unlock_full_spec_sim_top;

constexpr int kVideoWidth = 640;
constexpr int kVideoHeight = 480;
constexpr int kActivePixels = kVideoWidth * kVideoHeight;
constexpr uint64_t kFrameClocks = 800ull * 525ull;
constexpr uint64_t kHsyncClocks = 96ull * 525ull;
constexpr uint64_t kVsyncClocks = 2ull * 800ull;
constexpr int kCanvasWidth = 1280;
constexpr int kCanvasHeight = 720;
constexpr int kScreenX = 48;
constexpr int kScreenY = 96;

struct Options {
	bool headless = false;
	bool smoke = false;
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

void outlineRect(
	SDL_Renderer* renderer,
	const SDL_Rect& rect,
	SDL_Color color
) {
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
		const char value =
			raw >= 'a' && raw <= 'z' ? static_cast<char>(raw - 32) : raw;
		const auto rows = glyph(value);
		for (int row = 0; row < 7; ++row) {
			for (int column = 0; column < 5; ++column) {
				if ((rows[row] & (1u << (4 - column))) == 0) continue;
				const SDL_Rect pixel{
					x + column * scale,
					y + row * scale,
					scale,
					scale
				};
				SDL_RenderFillRect(renderer, &pixel);
			}
		}
		x += 6 * scale;
	}
}

SDL_Rect buttonRect(int index) {
	return SDL_Rect{756 + index * 158, 522, 132, 124};
}

int buttonForPoint(int x, int y) {
	for (int index = 0; index < 3; ++index) {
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
	fillRect(
		renderer,
		SDL_Rect{x, y, 16, 16},
		active ? on : SDL_Color{36, 49, 52, 255}
	);
	outlineRect(renderer, SDL_Rect{x, y, 16, 16}, SDL_Color{152, 172, 169, 255});
	drawText(
		renderer,
		x + 24,
		y + 3,
		1,
		label,
		active ? SDL_Color{218, 239, 232, 255}
			   : SDL_Color{99, 119, 119, 255}
	);
}

void drawButton(
	SDL_Renderer* renderer,
	int index,
	bool pressed,
	const std::string& label,
	const std::string& pin
) {
	const std::array<SDL_Color, 3> accents{{
		SDL_Color{62, 188, 255, 255},
		SDL_Color{62, 188, 255, 255},
		SDL_Color{255, 188, 74, 255}
	}};
	const SDL_Rect base = buttonRect(index);
	fillRect(
		renderer,
		SDL_Rect{base.x + 4, base.y + 7, base.w, base.h},
		SDL_Color{0, 0, 0, 110}
	);
	fillRect(renderer, base, SDL_Color{32, 42, 50, 255});
	outlineRect(renderer, base, SDL_Color{91, 114, 121, 255});
	const int capY = base.y + (pressed ? 32 : 25);
	const SDL_Rect cap{base.x + 32, capY, 68, 48};
	fillRect(
		renderer,
		cap,
		pressed ? accents[index] : SDL_Color{75, 87, 93, 255}
	);
	outlineRect(renderer, cap, SDL_Color{191, 206, 207, 255});
	drawText(
		renderer,
		base.x + 18,
		base.y + 82,
		1,
		label,
		pressed ? accents[index] : SDL_Color{176, 193, 195, 255}
	);
	drawText(
		renderer,
		base.x + 42,
		base.y + 100,
		1,
		"PIN " + pin,
		SDL_Color{97, 119, 122, 255}
	);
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
	const std::array<bool, 3>& buttons,
	const Model& model,
	uint64_t frameClocks,
	uint64_t activeClocks
) {
	fillRect(
		renderer,
		SDL_Rect{0, 0, kCanvasWidth, kCanvasHeight},
		SDL_Color{5, 12, 18, 255}
	);
	SDL_SetRenderDrawColor(renderer, 16, 31, 40, 255);
	for (int x = 0; x < kCanvasWidth; x += 32)
		SDL_RenderDrawLine(renderer, x, 0, x, kCanvasHeight);
	for (int y = 0; y < kCanvasHeight; y += 32)
		SDL_RenderDrawLine(renderer, 0, y, kCanvasWidth, y);

	drawText(renderer, 34, 22, 3, "SKY UNLOCK", SDL_Color{225, 241, 243, 255});
	drawText(
		renderer,
		390,
		29,
		1,
		"FULL-SPEC PIXEL RTL VIRTUAL BOARD",
		SDL_Color{83, 201, 231, 255}
	);

	fillRect(
		renderer,
		SDL_Rect{kScreenX - 24, kScreenY - 32, 688, 544},
		SDL_Color{18, 27, 34, 255}
	);
	outlineRect(
		renderer,
		SDL_Rect{kScreenX - 24, kScreenY - 32, 688, 544},
		SDL_Color{84, 112, 120, 255}
	);
	fillRect(
		renderer,
		SDL_Rect{kScreenX - 8, kScreenY - 8, 656, 496},
		SDL_Color{0, 3, 6, 255}
	);
	SDL_UpdateTexture(
		texture,
		nullptr,
		framebuffer.data(),
		kVideoWidth * static_cast<int>(sizeof(uint32_t))
	);
	const SDL_Rect videoRect{
		kScreenX,
		kScreenY,
		kVideoWidth,
		kVideoHeight
	};
	SDL_RenderCopy(renderer, texture, nullptr, &videoRect);
	SDL_SetRenderDrawBlendMode(renderer, SDL_BLENDMODE_BLEND);
	SDL_SetRenderDrawColor(renderer, 6, 18, 24, 42);
	for (int y = kScreenY + 2; y < kScreenY + kVideoHeight; y += 4)
		SDL_RenderDrawLine(renderer, kScreenX, y, kScreenX + kVideoWidth, y);
	SDL_SetRenderDrawBlendMode(renderer, SDL_BLENDMODE_NONE);
	drawText(
		renderer,
		kScreenX,
		kScreenY + kVideoHeight + 14,
		1,
		"MONITOR: PRODUCTION RTL RGB ONLY",
		SDL_Color{94, 131, 139, 255}
	);

	const SDL_Rect pcb{748, 82, 480, 276};
	fillRect(renderer, SDL_Rect{754, 90, 480, 276}, SDL_Color{0, 0, 0, 120});
	fillRect(renderer, pcb, SDL_Color{11, 87, 61, 255});
	outlineRect(renderer, pcb, SDL_Color{58, 183, 126, 255});
	SDL_SetRenderDrawColor(renderer, 31, 133, 91, 255);
	for (int x = 772; x < 1206; x += 26)
		SDL_RenderDrawLine(renderer, x, 102, 1200 - (x % 19), 333);
	for (int x = 766; x < 1215; x += 24) {
		fillRect(renderer, SDL_Rect{x, 88, 8, 8}, SDL_Color{207, 173, 70, 255});
		fillRect(renderer, SDL_Rect{x, 344, 8, 8}, SDL_Color{207, 173, 70, 255});
	}

	fillRect(renderer, SDL_Rect{886, 142, 126, 100}, SDL_Color{17, 22, 25, 255});
	outlineRect(
		renderer,
		SDL_Rect{886, 142, 126, 100},
		SDL_Color{87, 100, 103, 255}
	);
	drawText(renderer, 906, 174, 2, "GOWIN", SDL_Color{213, 225, 222, 255});
	drawText(renderer, 901, 207, 1, "GW1NSR-4C", SDL_Color{124, 148, 147, 255});

	fillRect(renderer, SDL_Rect{790, 148, 58, 40}, SDL_Color{173, 180, 177, 255});
	drawText(renderer, 802, 163, 1, "27M", SDL_Color{38, 46, 47, 255});
	fillRect(renderer, SDL_Rect{1121, 137, 69, 54}, SDL_Color{141, 151, 153, 255});
	fillRect(renderer, SDL_Rect{1172, 148, 18, 32}, SDL_Color{22, 29, 32, 255});
	drawText(renderer, 1104, 204, 1, "HDMI", SDL_Color{205, 223, 217, 255});
	fillRect(renderer, SDL_Rect{724, 147, 48, 50}, SDL_Color{142, 153, 157, 255});
	fillRect(renderer, SDL_Rect{724, 160, 15, 24}, SDL_Color{24, 31, 34, 255});
	drawText(renderer, 760, 293, 2, "TANG NANO 4K", SDL_Color{230, 241, 233, 255});

	drawLed(
		renderer, 1039, 151, model.debug_resetn_pixel,
		SDL_Color{71, 230, 131, 255}, "PWR"
	);
	drawLed(
		renderer, 1039, 180, model.pixel_valid,
		SDL_Color{64, 199, 255, 255}, "RGB"
	);
	drawLed(
		renderer, 1039, 209, model.debug_unlocked,
		SDL_Color{255, 190, 69, 255},
		model.debug_unlocked ? "ARMED" : "LOCK"
	);

	SDL_SetRenderDrawColor(renderer, 42, 71, 79, 255);
	SDL_RenderDrawLine(renderer, 748, 386, 1228, 386);
	drawText(renderer, 756, 402, 1, "PIXEL CLOCK 25.2 MHZ", SDL_Color{96, 139, 147, 255});
	drawText(
		renderer,
		756,
		423,
		1,
		"FRAME " + std::to_string(frameClocks) + " / ACTIVE " +
			std::to_string(activeClocks),
		SDL_Color{96, 139, 147, 255}
	);
	drawText(
		renderer,
		756,
		447,
		2,
		"HP " + std::to_string(model.debug_hp) +
			"  SCORE " + std::to_string(model.debug_score),
		SDL_Color{222, 233, 231, 255}
	);
	drawText(
		renderer,
		756,
		478,
		1,
		model.debug_unlocked ? "WEAPON ARMED" : "FIND CORE TO UNLOCK FIRE",
		model.debug_unlocked
			? SDL_Color{255, 193, 77, 255}
			: SDL_Color{255, 111, 123, 255}
	);

	drawButton(renderer, 0, buttons[0], "LEFT", "13");
	drawButton(renderer, 1, buttons[1], "RIGHT", "17");
	drawButton(renderer, 2, buttons[2], "ACTION", "18");
	drawText(
		renderer,
		754,
		672,
		1,
		"LEFT+ACTION UP / RIGHT+ACTION DOWN / ACTION FIRE",
		SDL_Color{105, 145, 151, 255}
	);
	drawText(
		renderer,
		34,
		684,
		1,
		"MODELS RESET + 3X SYNC/DEBOUNCE + MAPPER + GAME + SVO ENC",
		SDL_Color{79, 116, 124, 255}
	);
}

Options parseOptions(int argc, char** argv) {
	Options options;
	for (int index = 1; index < argc; ++index) {
		const std::string arg = argv[index];
		if (arg == "--headless") {
			options.headless = true;
		} else if (arg == "--smoke") {
			options.smoke = true;
		} else if (arg == "--frames" && index + 1 < argc) {
			options.frames = std::max(1, std::atoi(argv[++index]));
		} else if (arg == "--screenshot" && index + 1 < argc) {
			options.screenshot = argv[++index];
		} else if (arg == "--help") {
			std::puts(
				"SKY UNLOCK full-spec three-button RTL virtual board\n"
				"  --headless          run without opening a window\n"
				"  --smoke             exercise LEFT/RIGHT/ACTION/chords\n"
				"  --frames N          stop after N complete RTL frames\n"
				"  --screenshot FILE   save the virtual board as BMP\n"
				"Keys: A/Left=LEFT, D/Right=RIGHT, Space/Enter=ACTION\n"
				"Mouse: click the three board buttons; R=reset; Q/Esc=quit"
			);
			std::exit(EXIT_SUCCESS);
		}
	}
	if (options.headless) options.smoke = true;
	if (options.smoke) options.frames = std::max(options.frames, 48);
	return options;
}

std::array<bool, 3> smokeButtons(uint64_t completedFrames) {
	std::array<bool, 3> buttons{};
	if (completedFrames < 6) {
		buttons[0] = true;
	} else if (completedFrames >= 12 && completedFrames < 18) {
		buttons[1] = true;
	} else if (completedFrames >= 24 && completedFrames < 30) {
		buttons[0] = true;
		buttons[2] = true;
	} else if (completedFrames >= 36 && completedFrames < 42) {
		buttons[1] = true;
		buttons[2] = true;
	} else if (completedFrames >= 44) {
		buttons[2] = true;
	}
	return buttons;
}

void applyButtons(Model* model, const std::array<bool, 3>& buttons) {
	model->btn_left = buttons[0];
	model->btn_right = buttons[1];
	model->btn_action = buttons[2];
}

RendererPtr createRenderer(SDL_Window* window) {
	RendererPtr renderer{
		SDL_CreateRenderer(
			window,
			-1,
			SDL_RENDERER_ACCELERATED | SDL_RENDERER_PRESENTVSYNC
		)
	};
	if (!renderer)
		renderer.reset(SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE));
	return renderer;
}

bool saveRendererBmp(SDL_Renderer* renderer, const std::string& path) {
	SurfacePtr surface{
		SDL_CreateRGBSurfaceWithFormat(
			0,
			kCanvasWidth,
			kCanvasHeight,
			32,
			SDL_PIXELFORMAT_ARGB8888
		)
	};
	if (!surface) return false;
	if (SDL_RenderReadPixels(
			renderer,
			nullptr,
			SDL_PIXELFORMAT_ARGB8888,
			surface->pixels,
			surface->pitch
		) != 0) {
		return false;
	}
	return SDL_SaveBMP(surface.get(), path.c_str()) == 0;
}

bool renderHeadlessBmp(
	const std::string& path,
	const std::vector<uint32_t>& framebuffer,
	const std::array<bool, 3>& buttons,
	const Model& model,
	uint64_t frameClocks,
	uint64_t activeClocks
) {
	SurfacePtr surface{
		SDL_CreateRGBSurfaceWithFormat(
			0,
			kCanvasWidth,
			kCanvasHeight,
			32,
			SDL_PIXELFORMAT_ARGB8888
		)
	};
	if (!surface) return false;
	RendererPtr renderer{SDL_CreateSoftwareRenderer(surface.get())};
	if (!renderer) return false;
	TexturePtr texture{
		SDL_CreateTexture(
			renderer.get(),
			SDL_PIXELFORMAT_ARGB8888,
			SDL_TEXTUREACCESS_STREAMING,
			kVideoWidth,
			kVideoHeight
		)
	};
	if (!texture) return false;
	renderVirtualBoard(
		renderer.get(),
		texture.get(),
		framebuffer,
		buttons,
		model,
		frameClocks,
		activeClocks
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
	std::array<bool, 3> buttons{};
	std::array<bool, 3> mouseButtons{};

	WindowPtr window;
	RendererPtr renderer;
	TexturePtr texture;
	if (!options.headless) {
		window.reset(SDL_CreateWindow(
			"SKY UNLOCK - Tang Nano 4K full-spec RTL virtual board",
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
			renderer.get(),
			SDL_PIXELFORMAT_ARGB8888,
			SDL_TEXTUREACCESS_STREAMING,
			kVideoWidth,
			kVideoHeight
		));
		if (!texture) {
			std::fprintf(stderr, "SDL_CreateTexture failed: %s\n", SDL_GetError());
			return EXIT_FAILURE;
		}
	}

	bool running = true;
	int resetCycles = 16;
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
	unsigned minPlayerY = 1023;
	unsigned maxPlayerY = 0;
	bool screenshotSaved = false;

	if (options.smoke) buttons = smokeButtons(0);
	model->clk = 0;
	model->resetn = 0;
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
					if (code == SDL_SCANCODE_Q || code == SDL_SCANCODE_ESCAPE) {
						running = false;
					} else if (code == SDL_SCANCODE_R) {
						resetCycles = 16;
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
			buttons[0] =
				keys[SDL_SCANCODE_A] || keys[SDL_SCANCODE_LEFT] ||
				mouseButtons[0];
			buttons[1] =
				keys[SDL_SCANCODE_D] || keys[SDL_SCANCODE_RIGHT] ||
				mouseButtons[1];
			buttons[2] =
				keys[SDL_SCANCODE_SPACE] || keys[SDL_SCANCODE_RETURN] ||
				mouseButtons[2];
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

		pressedMask |= static_cast<uint8_t>(model->debug_pressed & 0x7u);
		minPlayerX = std::min(minPlayerX, static_cast<unsigned>(model->debug_player_x));
		maxPlayerX = std::max(maxPlayerX, static_cast<unsigned>(model->debug_player_x));
		minPlayerY = std::min(minPlayerY, static_cast<unsigned>(model->debug_player_y));
		maxPlayerY = std::max(maxPlayerY, static_cast<unsigned>(model->debug_player_y));

		const bool frameStart = model->frame_start;
		if (frameStart && !previousFrameStart) {
			if (timingWindow) {
				measuredFrameClocks =
					simulatedCycles - previousFrameStartCycle;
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
					if (options.smoke)
						buttons = smokeButtons(completedFrames);
					applyButtons(model.get(), buttons);

					if (!options.headless) {
						renderVirtualBoard(
							renderer.get(),
							texture.get(),
							framebuffer,
							buttons,
							*model,
							measuredFrameClocks,
							measuredActiveClocks
						);
						SDL_RenderPresent(renderer.get());
						if (!options.screenshot.empty() &&
							!screenshotSaved &&
							(options.frames == 0 ||
							 completedFrames >=
								static_cast<uint64_t>(options.frames))) {
							screenshotSaved =
								saveRendererBmp(renderer.get(), options.screenshot);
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

	if (options.headless && !options.screenshot.empty()) {
		screenshotSaved = renderHeadlessBmp(
			options.screenshot,
			framebuffer,
			buttons,
			*model,
			measuredFrameClocks,
			measuredActiveClocks
		);
	}

	std::unordered_set<uint32_t> colors;
	for (const uint32_t pixel : framebuffer)
		colors.insert(pixel & 0x00ffffffu);

	const bool smokeOk =
		!options.smoke ||
		(completedFrames >= static_cast<uint64_t>(options.frames) &&
		 !timingFailed &&
		 measuredFrameClocks == kFrameClocks &&
		 measuredActiveClocks == kActivePixels &&
		 measuredHsyncClocks == kHsyncClocks &&
		 measuredVsyncClocks == kVsyncClocks &&
		 pressedMask == 0x7u &&
		 minPlayerX < 304 &&
		 maxPlayerX >= 304 &&
		 minPlayerY < 360 &&
		 maxPlayerY >= 360 &&
		 model->debug_hp > 0 &&
		 colors.size() >= 8);
	const bool screenshotOk =
		options.screenshot.empty() || screenshotSaved;

	if (!smokeOk || !screenshotOk) {
		std::fprintf(
			stderr,
			"FAIL: frames=%llu frame=%llu active=%llu hs=%llu vs=%llu "
			"buttons=%u x=%u..%u y=%u..%u hp=%u colors=%zu screenshot=%u\n",
			static_cast<unsigned long long>(completedFrames),
			static_cast<unsigned long long>(measuredFrameClocks),
			static_cast<unsigned long long>(measuredActiveClocks),
			static_cast<unsigned long long>(measuredHsyncClocks),
			static_cast<unsigned long long>(measuredVsyncClocks),
			static_cast<unsigned>(pressedMask),
			minPlayerX,
			maxPlayerX,
			minPlayerY,
			maxPlayerY,
			static_cast<unsigned>(model->debug_hp),
			colors.size(),
			static_cast<unsigned>(screenshotSaved)
		);
		model->final();
		return EXIT_FAILURE;
	}

	if (options.smoke) {
		std::printf(
			"PASS: SKY UNLOCK full-spec RTL board frames=%llu hp=%u "
			"score=%u colors=%zu buttons=111 x=%u..%u y=%u..%u\n",
			static_cast<unsigned long long>(completedFrames),
			static_cast<unsigned>(model->debug_hp),
			static_cast<unsigned>(model->debug_score),
			colors.size(),
			minPlayerX,
			maxPlayerX,
			minPlayerY,
			maxPlayerY
		);
		std::printf(
			"PASS: 800x525 frame=%llu active=%llu hsync=%llu vsync=%llu "
			"with reset + 3x 200000-cycle conditioner + mapper\n",
			static_cast<unsigned long long>(measuredFrameClocks),
			static_cast<unsigned long long>(measuredActiveClocks),
			static_cast<unsigned long long>(measuredHsyncClocks),
			static_cast<unsigned long long>(measuredVsyncClocks)
		);
	}
	if (screenshotSaved)
		std::printf("PASS: saved virtual-board screenshot %s\n", options.screenshot.c_str());

	model->final();
	return EXIT_SUCCESS;
}
