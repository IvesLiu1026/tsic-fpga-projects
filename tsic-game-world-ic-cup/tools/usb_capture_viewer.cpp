#include <SDL.h>

#include <algorithm>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cctype>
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
#include <string>
#include <vector>

namespace {

constexpr int kCaptureWidth = 640;
constexpr int kCaptureHeight = 480;
constexpr std::size_t kFrameBytes =
    static_cast<std::size_t>(kCaptureWidth) * kCaptureHeight * 4;

#ifndef TSIC_FFMPEG_PATH
#define TSIC_FFMPEG_PATH "/opt/homebrew/bin/ffmpeg"
#endif

constexpr char kFfmpegPath[] = TSIC_FFMPEG_PATH;
constexpr char kCaptureLog[] = "/tmp/world-ic-cup-usb-capture.log";
constexpr int kFrameReadTimeoutMs = 1000;
constexpr int kDeviceProbeTimeoutMs = 3000;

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

struct VideoDevice {
    int index = -1;
    std::string name;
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

const char* ffmpegPath() {
    const char* override_path = std::getenv("TSIC_FFMPEG_PATH");
    return override_path && override_path[0] != '\0'
        ? override_path
        : kFfmpegPath;
}

void sleepBeforeReconnect(CaptureState& state) {
    for (int i = 0; i < 20 && !state.stop.load(); ++i)
        std::this_thread::sleep_for(std::chrono::milliseconds(25));
}

CaptureProcess startCapture(const VideoDevice& device) {
    int pipe_fds[2];
    if (pipe(pipe_fds) != 0) return {};

    const std::string input = std::to_string(device.index) + ":none";

    const pid_t pid = fork();
    if (pid < 0) {
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        return {};
    }

    if (pid == 0) {
        const char* const ffmpeg_path = ffmpegPath();
        const int log_fd = open(
            kCaptureLog, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        dup2(pipe_fds[1], STDOUT_FILENO);
        if (log_fd >= 0) dup2(log_fd, STDERR_FILENO);
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        if (log_fd >= 0) close(log_fd);

        execl(
            ffmpeg_path,
            ffmpeg_path,
            "-nostdin",
            "-hide_banner",
            "-loglevel", "error",
            "-fflags", "nobuffer",
            "-flags", "low_delay",
            "-f", "avfoundation",
            "-pixel_format", "nv12",
            "-framerate", "60.00024",
            "-video_size", "640x480",
            "-i", input.c_str(),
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

std::string lowercase(std::string value) {
    std::transform(
        value.begin(), value.end(), value.begin(),
        [](unsigned char ch) { return static_cast<char>(std::tolower(ch)); });
    return value;
}

std::string trim(std::string value) {
    const auto is_space = [](unsigned char ch) { return std::isspace(ch); };
    value.erase(
        value.begin(),
        std::find_if(value.begin(), value.end(),
                     [&](unsigned char ch) { return !is_space(ch); }));
    value.erase(
        std::find_if(value.rbegin(), value.rend(),
                     [&](unsigned char ch) { return !is_space(ch); })
            .base(),
        value.end());
    return value;
}

bool contains(const std::string& value, const char* needle) {
    return value.find(needle) != std::string::npos;
}

std::vector<VideoDevice> parseVideoDevices(const std::string& output) {
    std::vector<VideoDevice> devices;
    bool reading_video_devices = false;
    std::size_t line_start = 0;

    while (line_start <= output.size()) {
        const std::size_t line_end = output.find('\n', line_start);
        const std::string line = output.substr(
            line_start,
            line_end == std::string::npos
                ? std::string::npos
                : line_end - line_start);
        const std::string lower_line = lowercase(line);

        if (contains(lower_line, "avfoundation video devices:")) {
            reading_video_devices = true;
        } else if (contains(lower_line, "avfoundation audio devices:")) {
            reading_video_devices = false;
        } else if (reading_video_devices) {
            std::size_t open = 0;
            while ((open = line.find('[', open)) != std::string::npos) {
                const std::size_t close = line.find(']', open + 1);
                if (close == std::string::npos) break;

                const std::string index_text =
                    line.substr(open + 1, close - open - 1);
                const bool numeric = !index_text.empty() &&
                    std::all_of(
                        index_text.begin(), index_text.end(),
                        [](unsigned char ch) { return std::isdigit(ch); });
                if (numeric) {
                    const std::string name = trim(line.substr(close + 1));
                    if (!name.empty()) {
                        devices.push_back({std::atoi(index_text.c_str()), name});
                    }
                    break;
                }
                open = close + 1;
            }
        }

        if (line_end == std::string::npos) break;
        line_start = line_end + 1;
    }
    return devices;
}

int captureDeviceScore(const VideoDevice& device) {
    const std::string name = lowercase(device.name);
    const char* rejected_terms[] = {
        "facetime", "capture screen", "screen capture", "built-in",
        "built in", "macbook", "continuity", "desk view", "iphone",
        "ipad", "studio display camera", "virtual camera"};
    for (const char* term : rejected_terms) {
        if (contains(name, term)) return -1;
    }

    const bool has_capture_hint =
        contains(name, "usb") || contains(name, "hdmi") ||
        contains(name, "capture") || contains(name, "uvc") ||
        contains(name, "video") || contains(name, "cam link") ||
        contains(name, "ezcap") || contains(name, "ms2109");
    if (contains(name, "camera") && !has_capture_hint) return -1;

    int score = 1;
    if (contains(name, "hdmi")) score += 100;
    if (contains(name, "capture card") ||
        contains(name, "video capture")) score += 90;
    if (contains(name, "usb video")) score += 80;
    if (contains(name, "cam link") || contains(name, "ezcap") ||
        contains(name, "ms2109")) score += 75;
    if (contains(name, "usb")) score += 60;
    if (contains(name, "capture")) score += 50;
    if (contains(name, "uvc")) score += 40;
    if (contains(name, "video")) score += 20;
    return score;
}

std::string listAvfoundationDevices(const CaptureState& state) {
    int pipe_fds[2];
    if (pipe(pipe_fds) != 0) return {};

    const pid_t pid = fork();
    if (pid < 0) {
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        return {};
    }

    if (pid == 0) {
        const char* const ffmpeg_path = ffmpegPath();
        const int null_fd = open("/dev/null", O_WRONLY);
        if (null_fd >= 0) dup2(null_fd, STDOUT_FILENO);
        dup2(pipe_fds[1], STDERR_FILENO);
        close(pipe_fds[0]);
        close(pipe_fds[1]);
        if (null_fd >= 0) close(null_fd);

        execl(
            ffmpeg_path,
            ffmpeg_path,
            "-nostdin",
            "-hide_banner",
            "-f", "avfoundation",
            "-list_devices", "true",
            "-i", "",
            static_cast<char*>(nullptr));
        _exit(127);
    }

    close(pipe_fds[1]);
    std::string output;
    bool child_reaped = false;
    bool pipe_closed = false;
    const auto deadline = std::chrono::steady_clock::now() +
        std::chrono::milliseconds(kDeviceProbeTimeoutMs);

    while (!state.stop.load() && !pipe_closed &&
           std::chrono::steady_clock::now() < deadline) {
        pollfd descriptor{pipe_fds[0], POLLIN, 0};
        int ready;
        do {
            ready = poll(&descriptor, 1, 100);
        } while (ready < 0 && errno == EINTR && !state.stop.load());

        if (ready > 0 &&
            (descriptor.revents & (POLLIN | POLLHUP | POLLERR)) != 0) {
            char buffer[4096];
            const ssize_t count = read(pipe_fds[0], buffer, sizeof(buffer));
            if (count > 0) {
                output.append(buffer, static_cast<std::size_t>(count));
            } else if (count == 0) {
                pipe_closed = true;
            } else if (errno != EINTR) {
                pipe_closed = true;
            }
        }

        if (!child_reaped) {
            const pid_t result = waitpid(pid, nullptr, WNOHANG);
            child_reaped = result == pid || (result < 0 && errno == ECHILD);
        }
    }

    close(pipe_fds[0]);
    if (!child_reaped) {
        kill(pid, SIGTERM);
        for (int i = 0; i < 20; ++i) {
            const pid_t result = waitpid(pid, nullptr, WNOHANG);
            if (result == pid || (result < 0 && errno == ECHILD)) {
                child_reaped = true;
                break;
            }
            std::this_thread::sleep_for(std::chrono::milliseconds(25));
        }
    }
    if (!child_reaped) {
        kill(pid, SIGKILL);
        while (waitpid(pid, nullptr, 0) < 0 && errno == EINTR) {}
    }
    return output;
}

VideoDevice detectCaptureDevice(const CaptureState& state) {
    const std::vector<VideoDevice> devices =
        parseVideoDevices(listAvfoundationDevices(state));
    VideoDevice best;
    int best_score = -1;
    for (const VideoDevice& device : devices) {
        const int score = captureDeviceScore(device);
        if (score > best_score) {
            best = device;
            best_score = score;
        }
    }
    return best;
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

void captureLoop(CaptureState& state) {
    while (!state.stop.load()) {
        const VideoDevice device = detectCaptureDevice(state);
        if (device.index < 0) {
            state.connected.store(false);
            sleepBeforeReconnect(state);
            continue;
        }

        std::fprintf(
            stderr, "Using AVFoundation video device [%d] %s\n",
            device.index, device.name.c_str());
        CaptureProcess process = startCapture(device);
        if (process.pid <= 0 || process.read_fd < 0) {
            state.connected.store(false);
            sleepBeforeReconnect(state);
            continue;
        }

        std::vector<uint8_t> frame(kFrameBytes, 0);
        while (!state.stop.load() &&
               readFrame(process.read_fd, frame, state)) {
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
        "WORLD IC CUP - USB HDMI - RECONNECTING",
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
                    ? "WORLD IC CUP - USB HDMI - PHYSICAL BUTTONS ONLY"
                    : "WORLD IC CUP - USB HDMI - RECONNECTING");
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
