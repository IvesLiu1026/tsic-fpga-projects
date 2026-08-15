#include <SDL.h>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

#ifdef SPIDER_FULL_SPEC
#include "Vspider_full_spec_sim_top.h"
using Model = Vspider_full_spec_sim_top;
static constexpr int MODEL_W = 640;
static constexpr int MODEL_H = 480;
#else
#include "Vspider_fast_sim_top.h"
using Model = Vspider_fast_sim_top;
static constexpr int MODEL_W = 320;
static constexpr int MODEL_H = 240;
#endif

static constexpr int FB_W = 640;
static constexpr int FB_H = 480;
static constexpr int WINDOW_W = 980;
static constexpr int WINDOW_H = 540;

struct Options {
    bool headless = false;
    bool smoke = false;
    bool uncapped = false;
    int frames = 0;
    std::string screenshot;
};

static Options parseOptions(int argc, char **argv) {
    Options o;
    for (int i = 1; i < argc; ++i) {
        if (!std::strcmp(argv[i], "--headless")) o.headless = true;
        else if (!std::strcmp(argv[i], "--smoke")) o.smoke = true;
        else if (!std::strcmp(argv[i], "--uncapped")) o.uncapped = true;
        else if (!std::strcmp(argv[i], "--frames") && i + 1 < argc) o.frames = std::atoi(argv[++i]);
        else if (!std::strcmp(argv[i], "--screenshot") && i + 1 < argc) o.screenshot = argv[++i];
        else {
            std::fprintf(stderr,"unknown option: %s\n",argv[i]);
            std::exit(2);
        }
    }
    if (o.smoke && o.frames == 0) o.frames = 16;
    return o;
}

static void setReset(Model &m, bool released) {
#ifdef SPIDER_FULL_SPEC
    m.ext_resetn = released;
#else
    m.resetn = released;
#endif
}

static void setButtons(Model &m, bool left, bool action, bool right) {
    m.btn_left_pressed = left;
    m.btn_action_pressed = action;
    m.btn_right_pressed = right;
}

static void clock(Model &m) {
    m.clk = 0; m.eval();
    m.clk = 1; m.eval();
}

static void resetModel(Model &m) {
    setButtons(m,false,false,false);
    setReset(m,false);
    for (int i=0;i<12;++i) clock(m);
    setReset(m,true);
    for (int i=0;i<12;++i) clock(m);
}

static void fillCircle(SDL_Renderer *r, int cx, int cy, int radius) {
    for (int y=-radius;y<=radius;++y) {
        int span = static_cast<int>(std::sqrt(static_cast<double>(radius*radius-y*y)));
        SDL_RenderDrawLine(r,cx-span,cy+y,cx+span,cy+y);
    }
}

static bool circleHit(int x,int y,int cx,int cy,int radius) {
    const int dx=x-cx, dy=y-cy;
    return dx*dx+dy*dy <= radius*radius;
}

static void presentBoard(SDL_Renderer *renderer, SDL_Texture *texture,
                         const std::vector<uint32_t> &fb, const Model &m,
                         bool left, bool action, bool right) {
    SDL_UpdateTexture(texture,nullptr,fb.data(),FB_W*static_cast<int>(sizeof(uint32_t)));
    SDL_SetRenderDrawColor(renderer,3,6,17,255);
    SDL_RenderClear(renderer);
    SDL_Rect screen{20,30,640,480};
    SDL_RenderCopy(renderer,texture,nullptr,&screen);
    SDL_SetRenderDrawColor(renderer,57,64,78,255);
    SDL_Rect board{688,38,270,464};
    SDL_RenderFillRect(renderer,&board);
    SDL_SetRenderDrawColor(renderer,11,16,32,255);
    SDL_Rect pcb{704,54,238,430};
    SDL_RenderFillRect(renderer,&pcb);
    SDL_SetRenderDrawColor(renderer,48,58,92,255);
    SDL_Rect chip{748,104,150,92};
    SDL_RenderFillRect(renderer,&chip);
    SDL_SetRenderDrawColor(renderer,89,100,123,255);
    for (int i=0;i<7;++i) SDL_RenderDrawLine(renderer,722,226+i*20,925,226+i*20);
    const int cx[3]={744,823,902};
    const bool pressed[3]={left,action,right};
    for (int i=0;i<3;++i) {
        if (pressed[i]) SDL_SetRenderDrawColor(renderer,57,217,237,255);
        else SDL_SetRenderDrawColor(renderer,154,163,179,255);
        fillCircle(renderer,cx[i],444,25);
        SDL_SetRenderDrawColor(renderer,3,6,17,255);
        fillCircle(renderer,cx[i],444,16);
    }
    SDL_SetRenderDrawColor(renderer,m.debug_mode_spider?226:57,
                           m.debug_mode_spider?58:217,
                           m.debug_mode_spider?69:237,255);
    fillCircle(renderer,910,82,8);
    SDL_RenderPresent(renderer);
}

static void saveFramebuffer(const std::string &path, std::vector<uint32_t> &fb) {
    if (path.empty()) return;
    SDL_Surface *surface = SDL_CreateRGBSurfaceFrom(fb.data(),FB_W,FB_H,32,FB_W*4,
                                                    0x00ff0000,0x0000ff00,0x000000ff,0xff000000);
    if (!surface || SDL_SaveBMP(surface,path.c_str()) != 0) {
        std::fprintf(stderr,"failed screenshot %s: %s\n",path.c_str(),SDL_GetError());
        if (surface) SDL_FreeSurface(surface);
        std::exit(3);
    }
    SDL_FreeSurface(surface);
}

int main(int argc,char **argv) {
    const Options opt=parseOptions(argc,argv);
    Model model;
    resetModel(model);
    std::vector<uint32_t> framebuffer(FB_W*FB_H,0xff000000u);
    SDL_Window *window=nullptr;
    SDL_Renderer *renderer=nullptr;
    SDL_Texture *texture=nullptr;
    if (!opt.headless) {
        if (SDL_Init(SDL_INIT_VIDEO|SDL_INIT_EVENTS) != 0) {
            std::fprintf(stderr,"SDL init failed: %s\n",SDL_GetError()); return 2;
        }
        window=SDL_CreateWindow("SPIDER SURVIVAL | production RTL virtual Tang Nano 4K | A  SPACE  D | R reset",
                                SDL_WINDOWPOS_CENTERED,SDL_WINDOWPOS_CENTERED,WINDOW_W,WINDOW_H,0);
        renderer=SDL_CreateRenderer(window,-1,SDL_RENDERER_ACCELERATED);
        texture=SDL_CreateTexture(renderer,SDL_PIXELFORMAT_ARGB8888,
                                  SDL_TEXTUREACCESS_STREAMING,FB_W,FB_H);
        if (!window||!renderer||!texture) {
            std::fprintf(stderr,"SDL window failed: %s\n",SDL_GetError()); return 2;
        }
    }

    bool running=true, heldLeft=false, heldAction=false, heldRight=false;
    bool tapLeft=false, tapAction=false, tapRight=false;
    bool resetRequested=false;
    int completed=0;
    int maxPlayerX=0;
    int minAfterRight=511;
    const auto interval=std::chrono::microseconds(16667);
    auto deadline=std::chrono::steady_clock::now()+interval;

    while (running && (opt.frames==0 || completed<opt.frames)) {
        clock(model);
        if (!model.out_valid) continue;
        const int x=model.out_x;
        const int y=model.out_y;
        if (x>=0&&x<MODEL_W&&y>=0&&y<MODEL_H) {
            const uint32_t p=0xff000000u|static_cast<uint32_t>(model.out_rgb);
#ifdef SPIDER_FULL_SPEC
            framebuffer[y*FB_W+x]=p;
#else
            const int ox=x*2, oy=y*2;
            framebuffer[oy*FB_W+ox]=p; framebuffer[oy*FB_W+ox+1]=p;
            framebuffer[(oy+1)*FB_W+ox]=p; framebuffer[(oy+1)*FB_W+ox+1]=p;
#endif
        }
        if (x != MODEL_W-1 || y != MODEL_H-1) continue;

        ++completed;
        maxPlayerX=std::max(maxPlayerX,static_cast<int>(model.debug_player_x));
        if (completed>=9) minAfterRight=std::min(minAfterRight,static_cast<int>(model.debug_player_x));

        if (!opt.headless) {
            SDL_Event e;
            while (SDL_PollEvent(&e)) {
                if (e.type==SDL_QUIT) running=false;
                if (e.type==SDL_KEYDOWN && !e.key.repeat) {
                    const SDL_Keycode k=e.key.keysym.sym;
                    if (k==SDLK_q||k==SDLK_ESCAPE) running=false;
                    else if (k==SDLK_r) resetRequested=true;
                    else if (k==SDLK_a||k==SDLK_LEFT) {heldLeft=true;tapLeft=true;}
                    else if (k==SDLK_d||k==SDLK_RIGHT) {heldRight=true;tapRight=true;}
                    else if (k==SDLK_SPACE||k==SDLK_RETURN||k==SDLK_e) {heldAction=true;tapAction=true;}
                } else if (e.type==SDL_KEYUP) {
                    const SDL_Keycode k=e.key.keysym.sym;
                    if (k==SDLK_a||k==SDLK_LEFT) heldLeft=false;
                    else if (k==SDLK_d||k==SDLK_RIGHT) heldRight=false;
                    else if (k==SDLK_SPACE||k==SDLK_RETURN||k==SDLK_e) heldAction=false;
                } else if (e.type==SDL_MOUSEBUTTONDOWN) {
                    const int mx=e.button.x,my=e.button.y;
                    if (circleHit(mx,my,744,444,30)) {heldLeft=true;tapLeft=true;}
                    if (circleHit(mx,my,823,444,30)) {heldAction=true;tapAction=true;}
                    if (circleHit(mx,my,902,444,30)) {heldRight=true;tapRight=true;}
                } else if (e.type==SDL_MOUSEBUTTONUP) {
                    heldLeft=heldAction=heldRight=false;
                }
            }
        }

        bool autoLeft=false,autoAction=false,autoRight=false;
        if (opt.smoke) {
            autoAction=(completed==1);
            autoRight=(completed>=4&&completed<8);
            autoLeft=(completed>=9&&completed<12);
        }
        const bool left=heldLeft||tapLeft||autoLeft;
        const bool action=heldAction||tapAction||autoAction;
        const bool right=heldRight||tapRight||autoRight;
        setButtons(model,left,action,right);
        tapLeft=tapAction=tapRight=false;

        if (resetRequested) {
            resetModel(model);
            std::fill(framebuffer.begin(),framebuffer.end(),0xff000000u);
            resetRequested=false;
        }
        if (!opt.headless) presentBoard(renderer,texture,framebuffer,model,left,action,right);
        if (!opt.uncapped && !opt.headless) {
            std::this_thread::sleep_until(deadline);
            deadline+=interval;
        }
    }

    saveFramebuffer(opt.screenshot,framebuffer);
    int rc=0;
    if (opt.frames>0 && completed<opt.frames) {
        std::fprintf(stderr,"FAIL: requested %d frames, completed %d\n",opt.frames,completed); rc=1;
    }
    if (opt.smoke) {
        if (model.debug_game_state!=1 || model.debug_health!=3 || maxPlayerX<=40 || minAfterRight>=maxPlayerX) {
            std::fprintf(stderr,"FAIL: smoke state=%u health=%u maxX=%d minAfter=%d\n",
                         model.debug_game_state,model.debug_health,maxPlayerX,minAfterRight); rc=1;
        } else {
            std::printf("PASS: RTL board smoke frames=%d state=%u player_x=%u max_x=%d score=%u\n",
                        completed,model.debug_game_state,model.debug_player_x,maxPlayerX,model.debug_score);
        }
    }
    model.final();
    if (texture) SDL_DestroyTexture(texture);
    if (renderer) SDL_DestroyRenderer(renderer);
    if (window) SDL_DestroyWindow(window);
    if (!opt.headless) SDL_Quit();
    return rc;
}
