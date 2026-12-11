// Offline orthographic rasterizer for the two sides of the winding wrapper.
// Output channels are printed-paper coverage, foil brightness and foil opacity.
#include <algorithm>
#include <cmath>
#include <cstdint>
struct Vertex { float x, y, z, u, v, paper, metal, glint; };
extern "C" void render(uint8_t* out, float* depth, int w, int h,
                       const Vertex* vertices, int rows, int cols, int openLeft, int openRight, float lip) {
    auto triangle = [&](const Vertex& a, const Vertex& b, const Vertex& c) {
        float bx=b.x-a.x, by=b.y-a.y, cx=c.x-a.x, cy=c.y-a.y;
        float det=bx*cy-by*cx;
        if (std::abs(det)<1e-5f) return;
        float inv=1.f/det;
        int x0=std::max(0,(int)std::floor(std::min({a.x,b.x,c.x})));
        int y0=std::max(0,(int)std::floor(std::min({a.y,b.y,c.y})));
        int x1=std::min(w-1,(int)std::ceil(std::max({a.x,b.x,c.x})));
        int y1=std::min(h-1,(int)std::ceil(std::max({a.y,b.y,c.y})));
        for (int y=y0;y<=y1;++y) for (int x=x0;x<=x1;++x) {
            float dx=x+.5f-a.x,dy=y+.5f-a.y;
            float j=(dx*cy-dy*cx)*inv, k=(bx*dy-by*dx)*inv, i=1-j-k;
            if (std::min({i,j,k})<-.0003f) continue;
            int index=y*w+x;
            float z=a.z*i+b.z*j+c.z*k;
            if (z<depth[index]) continue;
            depth[index]=z;
            float u=a.u*i+b.u*j+c.u*k, v=a.v*i+b.v*j+c.v*k;
            float rim=lip*(.9f+.26f*std::sin(85*v)+.17f*std::cos(177*v));
            bool printed=det>0 && !(openLeft && u<rim) && !(openRight && u>1-rim);
            auto byte=[](float value) { return (uint8_t)std::clamp(value,0.f,255.f); };
            uint8_t* p=out+index*3;
            if (printed) {
                p[0]=255; p[1]=14;
                p[2]=byte(255*(1-(a.paper*i+b.paper*j+c.paper*k)));
            } else {
                float grain=7*std::sin(16*u+3*v)+4*std::cos(29*u-4*v);
                float light=det>0 ? 1 : a.metal*i+b.metal*j+c.metal*k;
                p[0]=0; p[1]=byte((193+grain)*light+a.glint*i+b.glint*j+c.glint*k); p[2]=255;
            }
        }
    };
    for(int row=0;row+1<rows;++row) for(int col=0;col+1<cols;++col) {
        const Vertex* p=vertices+row*cols+col;
        triangle(p[0],p[1],p[cols]); triangle(p[1],p[cols+1],p[cols]);
    }
}
