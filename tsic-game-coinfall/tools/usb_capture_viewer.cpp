#include <SDL.h>

#include <atomic>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fcntl.h>
#include <memory>
#include <mutex>
#include <poll.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <vector>

namespace {

constexpr int kCaptureWidth = 640;
constexpr int kCaptureHeight = 480;
constexpr std::size_t kFrameBytes =
    static_cast<std::size_t>(kCaptureWidth) * kCaptureHeight * 4;

constexpr char kFfmpegPath[] = "/opt/homebrew/bin/ffmpeg";
constexpr char kCaptureLog[] = "/tmp/coinfall-usb-capture.log";
constexpr int kFrameReadTimeoutMs = 1000;
constexpr unsigned kIdenticalFrameLimit = 120;

struct CaptureState {
    std::atomic<bool> stop{false};
    std::atomic<bool> connected{false};
    std::mutex frame_mutex;
    std::vector<uint8_t> latest_frame;
    uint64_t frame_serial = 0;
};

struct CaptureProcess {
    pid_t pid = -1;
    int read_fd = -1;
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

void sleepBeforeReconnect(CaptureState& state) {
    for (int i = 0; i < 20 && !state.stop.load(); ++i)
        std::this_thread::sleep_for(std::chrono::milliseconds(25));
}

CaptureProcess startCapture() {
    int pipe_fds[2];
    if (pipe(pipe_fds) != 0) return {};

    const pid_t pid = fork();
    if (pid < 0) {
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        return {};
    }

    if (pid == 0) {
        const int log_fd = open(
            kCaptureLog, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        dup2(pipe_fds[1], STDOUT_FILENO);
        if (log_fd >= 0) dup2(log_fd, STDERR_FILENO);
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        if (log_fd >= 0) close(log_fd);

        execl(
            kFfmpegPath,
            kFfmpegPath,
            "-nostdin",
            "-hide_banner",
            "-loglevel", "error",
            "-fflags", "nobuffer",
            "-flags", "low_delay",
            "-f", "avfoundation",
            "-pixel_format", "nv12",
            "-framerate", "60.00024",
            "-video_size", "640x480",
            "-i", "USB Video:none",
            "-an", "-sn", "-dn",
            "-pix_fmt", "bgra",
            "-fps_mode", "passthrough",
            "-flush_packets", "1",
            "-f", "rawvideo",
            "pipe:1",
            static_cast<char*>(nullptr));
        _exit(127);
    }

    close(pipe_fds[1]);
    return {pid, pipe_fds[0]};
}

void stopCapture(CaptureProcess& process) {
    if (process.read_fd >= 0) {
        close(process.read_fd);
        process.read_fd = -1;
    }
    if (process.pid <= 0) return;

    kill(process.pid, SIGTERM);
    for (int i = 0; i < 20; ++i) {
        const pid_t result = waitpid(process.pid, nullptr, WNOHANG);
        if (result == process.pid || (result < 0 && errno == ECHILD)) {
            process.pid = -1;
            return;
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(25));
    }

    kill(process.pid, SIGKILL);
    while (waitpid(process.pid, nullptr, 0) < 0 && errno == EINTR) {}
    process.pid = -1;
}

bool readFrame(int fd, std::vector<uint8_t>& frame,
               const CaptureState& state) {
    std::size_t offset = 0;
    while (offset < frame.size() && !state.stop.load()) {
        pollfd descriptor{fd, POLLIN, 0};
        int ready;
        do {
            ready = poll(&descriptor, 1, kFrameReadTimeoutMs);
        } while (ready < 0 && errno == EINTR && !state.stop.load());
        if (ready <= 0 ||
            (descriptor.revents & (POLLERR | POLLHUP | POLLNVAL)) != 0)
            return false;

        const ssize_t count = read(
            fd, frame.data() + offset, frame.size() - offset);
        if (count < 0 && errno == EINTR) continue;
        if (count <= 0) return false;
        offset += static_cast<std::size_t>(count);
    }
    return offset == frame.size();
}

uint64_t frameFingerprint(const std::vector<uint8_t>& frame) {
    uint64_t hash = 1469598103934665603ULL;
    for (std::size_t i = 0; i < frame.size(); i += 16) {
        hash ^= frame[i];
        hash *= 1099511628211ULL;
    }
    return hash;
}

void captureLoop(CaptureState& state) {
    while (!state.stop.load()) {
        CaptureProcess process = startCapture();
        if (process.pid <= 0 || process.read_fd < 0) {
            state.connected.store(false);
            sleepBeforeReconnect(state);
            continue;
        }

        std::vector<uint8_t> frame(kFrameBytes, 0);
        uint64_t previous_fingerprint = 0;
        unsigned identical_frames = 0;
        while (!state.stop.load() &&
               readFrame(process.read_fd, frame, state)) {
            const uint64_t fingerprint = frameFingerprint(frame);
            if (fingerprint == previous_fingerprint) {
                ++identical_frames;
                if (identical_frames >= kIdenticalFrameLimit) break;
            } else {
                previous_fingerprint = fingerprint;
                identical_frames = 0;
            }
            {
                std::lock_guard<std::mutex> lock(state.frame_mutex);
                state.latest_frame.swap(frame);
                ++state.frame_serial;
            }
            state.connected.store(true);
        }

        state.connected.store(false);
        stopCapture(process);
        if (!state.stop.load()) sleepBeforeReconnect(state);
    }
}

RendererPtr createRenderer(SDL_Window* window) {
    RendererPtr renderer{
        SDL_CreateRenderer(window, -1, SDL_RENDERER_ACCELERATED)};
    if (!renderer)
        renderer.reset(SDL_CreateRenderer(window, -1, SDL_RENDERER_SOFTWARE));
    return renderer;
}

}  // namespace

int main() {
    if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_EVENTS) != 0) {
        std::fprintf(stderr, "SDL_Init failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }
    std::atexit(SDL_Quit);
    SDL_DisableScreenSaver();
    SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY, "0");

    WindowPtr window{SDL_CreateWindow(
        "COINFALL - USB HDMI - RECONNECTING",
        SDL_WINDOWPOS_CENTERED,
        SDL_WINDOWPOS_CENTERED,
        960,
        720,
        SDL_WINDOW_SHOWN | SDL_WINDOW_RESIZABLE |
            SDL_WINDOW_ALLOW_HIGHDPI)};
    if (!window) {
        std::fprintf(stderr, "SDL_CreateWindow failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }

    RendererPtr renderer = createRenderer(window.get());
    if (!renderer) {
        std::fprintf(stderr, "SDL_CreateRenderer failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }
    SDL_RenderSetLogicalSize(renderer.get(), kCaptureWidth, kCaptureHeight);

    TexturePtr texture{SDL_CreateTexture(
        renderer.get(),
        SDL_PIXELFORMAT_ARGB8888,
        SDL_TEXTUREACCESS_STREAMING,
        kCaptureWidth,
        kCaptureHeight)};
    if (!texture) {
        std::fprintf(stderr, "SDL_CreateTexture failed: %s\n", SDL_GetError());
        return EXIT_FAILURE;
    }

    CaptureState capture;
    capture.latest_frame.assign(kFrameBytes, 0);
    std::thread capture_thread(captureLoop, std::ref(capture));

    bool running = true;
    bool shown_connected = false;
    uint64_t displayed_serial = 0;
    std::vector<uint8_t> display_frame(kFrameBytes, 0);

    while (running && !capture.stop.load()) {
        SDL_Event event;
        while (SDL_PollEvent(&event)) {
            if (event.type == SDL_QUIT) {
                running = false;
            } else if (event.type == SDL_KEYDOWN && !event.key.repeat &&
                       (event.key.keysym.scancode == SDL_SCANCODE_ESCAPE ||
                        event.key.keysym.scancode == SDL_SCANCODE_Q)) {
                running = false;
            }
        }

        const bool connected = capture.connected.load();
        if (connected != shown_connected) {
            SDL_SetWindowTitle(
                window.get(),
                connected
                    ? "COINFALL - USB HDMI - PHYSICAL BUTTONS ONLY"
                    : "COINFALL - USB HDMI - RECONNECTING");
            shown_connected = connected;
        }

        bool have_new_frame = false;
        {
            std::lock_guard<std::mutex> lock(capture.frame_mutex);
            if (capture.frame_serial != displayed_serial) {
                display_frame = capture.latest_frame;
                displayed_serial = capture.frame_serial;
                have_new_frame = true;
            }
        }

        if (have_new_frame) {
            SDL_UpdateTexture(
                texture.get(), nullptr, display_frame.data(),
                kCaptureWidth * 4);
            SDL_SetRenderDrawColor(renderer.get(), 0, 0, 0, 255);
            SDL_RenderClear(renderer.get());
            SDL_RenderCopy(renderer.get(), texture.get(), nullptr, nullptr);
            SDL_RenderPresent(renderer.get());
        } else {
            SDL_Delay(2);
        }
    }

    capture.stop.store(true);
    if (capture_thread.joinable()) capture_thread.join();
    return EXIT_SUCCESS;
}
