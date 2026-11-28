#!/bin/bash
# Test video for spike S5: 150 s, 30 fps, 640x360, H.264 + AAC in an MP4.
# Top row of 14 blocks of 16x16 pixels (x 0..223, y 0..15) holds the frame number N as a
# binary barcode, most significant bit first, 255 (white) = 1, 0 (black) = 0, chroma neutral.
# Audio: a steady 440 Hz tone plus a 2 kHz click (20 ms, decaying) at the start of every second.
# 48000 Hz because the default output device opens only at its own mix rate (see RESULT.md).
OUT="${1:-<scratchpad>/s5/s5_test.mp4}"
/c/ProgramData/chocolatey/bin/ffmpeg.exe -y \
 -f lavfi -i "testsrc2=size=640x360:rate=30:duration=150" \
 -f lavfi -i "aevalsrc='0.15*sin(2*PI*440*t)+0.7*sin(2*PI*2000*t)*lt(mod(t,1),0.02)*(1-mod(t,1)/0.02)':s=48000:d=150:c=stereo" \
 -vf "format=yuv420p,geq=lum='if(lt(Y,16)*lt(X,224),255*mod(floor(N/pow(2,13-floor(X/16))),2),lum(X,Y))':cb='if(lt(Y,8)*lt(X,112),128,cb(X,Y))':cr='if(lt(Y,8)*lt(X,112),128,cr(X,Y))'" \
 -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p -r 30 -g 30 \
 -c:a aac -b:a 128k -ar 48000 -t 150 -movflags +faststart "$OUT"
