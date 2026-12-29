#include <webp/encode.h>
#include <webp/decode.h>
#include <array>
#include <iostream>
#include <cstring>

int main() {
    constexpr int width=64, height=48;
    std::array<uint8_t,width*height*4> rgba{};
    for(int y=0;y<height;++y) for(int x=0;x<width;++x) {
        const int offset=(y*width+x)*4;
        rgba[offset]=static_cast<uint8_t>(x*3);
        rgba[offset+1]=static_cast<uint8_t>(y*5);
        rgba[offset+2]=static_cast<uint8_t>((x+y)%11*23);
        rgba[offset+3]=static_cast<uint8_t>((x*7+y*13)%256);
    }
    WebPConfig config{};
    if(!WebPConfigInit(&config) || !WebPConfigLosslessPreset(&config,9)) return 1;
    config.exact=1;config.thread_level=1;
    if(!WebPValidateConfig(&config))return 2;
    WebPPicture pic{};
    if(!WebPPictureInit(&pic))return 3;
    pic.width=width;pic.height=height;pic.use_argb=1;
    if(!WebPPictureImportRGBA(&pic,rgba.data(),width*4)){WebPPictureFree(&pic);return 4;}
    WebPMemoryWriter writer{};
    WebPMemoryWriterInit(&writer);
    pic.writer=WebPMemoryWrite;
    pic.custom_ptr=&writer;
    bool success=WebPEncode(&config,&pic)!=0;
    WebPPictureFree(&pic);
    if(!success || writer.size==0){WebPMemoryWriterClear(&writer);return 5;}
    int decodedWidth=0,decodedHeight=0;
    auto *decoded=WebPDecodeRGBA(writer.mem,writer.size,&decodedWidth,&decodedHeight);
    bool identical=decoded && decodedWidth==width && decodedHeight==height
        && std::memcmp(decoded,rgba.data(),rgba.size())==0;
    if(decoded && !identical) {
      for(size_t i=0;i<rgba.size();++i) if(decoded[i]!=rgba[i]) {
        std::cerr << "First mismatch: byte=" << i << " src=" << int(rgba[i]) << " out=" << int(decoded[i]) << " at pixel " << i/4 << " channel " << i%4 << "\n";
        break;
      }
    }
    if(decoded)WebPFree(decoded);
    std::cout << "Lossless RGBA verification " << (identical?"passed":"failed") << " (" << writer.size << " bytes)\n";
    WebPMemoryWriterClear(&writer);
    return identical?0:6;
}
