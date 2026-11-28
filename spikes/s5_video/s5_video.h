/* s5_video.h - spike S5 (simple_drums): video frames from Media Foundation as RGB32, a nearest-
   neighbor blit into a Cairo ARGB32 surface, a barcode read-back from that surface, a high
   resolution clock, and window placement. Spike-local: the simple_audio decoder opens only the
   audio stream, and simple_gui has no window position call. Reuses audio_mf.h for the
   Media Foundation includes (it raises WINVER around them; ISE builds with 0x0500). */

#ifndef S5_VIDEO_H
#define S5_VIDEO_H

#include "audio_mf.h"
#include <math.h>
#pragma comment(lib, "winmm.lib")
#pragma comment(lib, "user32.lib")

typedef struct {
    IMFSourceReader* reader;
    int width;
    int height;
    int bottom_up;        /* rows in the sample buffer run bottom to top */
    int row_bytes;        /* |stride| of the sample buffer */
    LONGLONG duration;    /* 100-nanosecond units */
} s5v_reader;

static void* s5v_open(const wchar_t* l_path, int* l_w, int* l_h, LONGLONG* l_duration) {
    s5v_reader* l_r;
    IMFSourceReader* l_reader = NULL;
    IMFAttributes* l_attr = NULL;
    IMFMediaType* l_want = NULL;
    IMFMediaType* l_got = NULL;
    PROPVARIANT l_var;
    UINT32 l_width = 0, l_height = 0, l_stride_u = 0;
    int l_stride;
    if (!l_path || !audio_mf_start()) return NULL;
    if (FAILED(MFCreateAttributes(&l_attr, 2))) return NULL;
    IMFAttributes_SetUINT32(l_attr, &MF_SOURCE_READER_ENABLE_VIDEO_PROCESSING, TRUE);
    if (FAILED(MFCreateSourceReaderFromURL(l_path, l_attr, &l_reader))) {
        IMFAttributes_Release(l_attr);
        return NULL;
    }
    IMFAttributes_Release(l_attr);
    IMFSourceReader_SetStreamSelection(l_reader, (DWORD)MF_SOURCE_READER_ALL_STREAMS, FALSE);
    IMFSourceReader_SetStreamSelection(l_reader, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, TRUE);
    if (FAILED(MFCreateMediaType(&l_want))) { IMFSourceReader_Release(l_reader); return NULL; }
    IMFMediaType_SetGUID(l_want, &MF_MT_MAJOR_TYPE, &MFMediaType_Video);
    IMFMediaType_SetGUID(l_want, &MF_MT_SUBTYPE, &MFVideoFormat_RGB32);
    if (FAILED(IMFSourceReader_SetCurrentMediaType(l_reader, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, NULL, l_want))) {
        IMFMediaType_Release(l_want);
        IMFSourceReader_Release(l_reader);
        return NULL;
    }
    IMFMediaType_Release(l_want);
    if (FAILED(IMFSourceReader_GetCurrentMediaType(l_reader, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, &l_got))) {
        IMFSourceReader_Release(l_reader);
        return NULL;
    }
    {   /* MFGetAttributeSize is C++ only: the frame size is one UINT64, width high, height low */
        UINT64 l_packed = 0;
        if (SUCCEEDED(IMFMediaType_GetUINT64(l_got, &MF_MT_FRAME_SIZE, &l_packed))) {
            l_width = (UINT32)(l_packed >> 32);
            l_height = (UINT32)(l_packed & 0xFFFFFFFFu);
        }
    }
    if (FAILED(IMFMediaType_GetUINT32(l_got, &MF_MT_DEFAULT_STRIDE, &l_stride_u))) {
        l_stride_u = (UINT32)(-(int)(l_width * 4));   /* RGB32 default: bottom-up */
    }
    IMFMediaType_Release(l_got);
    l_stride = (int)l_stride_u;
    if (l_width == 0 || l_height == 0) { IMFSourceReader_Release(l_reader); return NULL; }
    l_r = (s5v_reader*)calloc(1, sizeof(s5v_reader));
    if (!l_r) { IMFSourceReader_Release(l_reader); return NULL; }
    l_r->reader = l_reader;
    l_r->width = (int)l_width;
    l_r->height = (int)l_height;
    l_r->bottom_up = l_stride < 0;
    l_r->row_bytes = l_stride < 0 ? -l_stride : l_stride;
    PropVariantInit(&l_var);
    if (SUCCEEDED(IMFSourceReader_GetPresentationAttribute(l_reader, (DWORD)MF_SOURCE_READER_MEDIASOURCE, &MF_PD_DURATION, &l_var))) {
        if (l_var.vt == VT_UI8) l_r->duration = (LONGLONG)l_var.uhVal.QuadPart;
        PropVariantClear(&l_var);
    }
    *l_w = l_r->width;
    *l_h = l_r->height;
    *l_duration = l_r->duration;
    return l_r;
}

/* The next frame, top row first, BGRA with alpha 255, into `l_out' (width*height*4 bytes).
   1 with `*l_ts' (100 ns), 0 at the end, -1 on an error. `*l_bottom_up_flag' says whether the
   sample buffer ran bottom to top (rows were flipped). */
static int s5v_read(void* l_handle, unsigned char* l_out, LONGLONG* l_ts, int* l_bottom_up_flag) {
    s5v_reader* l_r = (s5v_reader*)l_handle;
    IMFSample* l_sample = NULL;
    IMFMediaBuffer* l_buffer = NULL;
    BYTE* l_bytes = NULL;
    DWORD l_flags = 0, l_length = 0, l_index = 0;
    LONGLONG l_time = 0;
    int l_y, l_x;
    if (!l_r || !l_out) return -1;
    *l_bottom_up_flag = l_r->bottom_up;
    for (;;) {
        l_sample = NULL;
        if (FAILED(IMFSourceReader_ReadSample(l_r->reader, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, 0,
                                              &l_index, &l_flags, &l_time, &l_sample))) return -1;
        if (l_flags & MF_SOURCE_READERF_ENDOFSTREAM) {
            if (l_sample) IMFSample_Release(l_sample);
            return 0;
        }
        if (!l_sample) continue;
        if (FAILED(IMFSample_ConvertToContiguousBuffer(l_sample, &l_buffer))) {
            IMFSample_Release(l_sample);
            return -1;
        }
        if (SUCCEEDED(IMFMediaBuffer_Lock(l_buffer, &l_bytes, NULL, &l_length))
            && l_length >= (DWORD)(l_r->row_bytes * l_r->height)) {
            for (l_y = 0; l_y < l_r->height; l_y++) {
                const unsigned char* l_row = l_bytes + (size_t)(l_r->bottom_up ? (l_r->height - 1 - l_y) : l_y) * l_r->row_bytes;
                unsigned int* l_dst = (unsigned int*)(l_out + (size_t)l_y * l_r->width * 4);
                const unsigned int* l_src = (const unsigned int*)l_row;
                for (l_x = 0; l_x < l_r->width; l_x++) l_dst[l_x] = l_src[l_x] | 0xFF000000u;
            }
            IMFMediaBuffer_Unlock(l_buffer);
            IMFMediaBuffer_Release(l_buffer);
            IMFSample_Release(l_sample);
            *l_ts = l_time;
            return 1;
        }
        IMFMediaBuffer_Release(l_buffer);
        IMFSample_Release(l_sample);
        return -1;
    }
}

static void s5v_close(void* l_handle) {
    s5v_reader* l_r = (s5v_reader*)l_handle;
    if (!l_r) return;
    if (l_r->reader) IMFSourceReader_Release(l_r->reader);
    free(l_r);
}

/* Nearest-neighbor copy of a top-down BGRA frame onto a surface of `l_dw' by `l_dh' pixels. */
static void s5v_blit(const unsigned char* l_src, int l_sw, int l_sh, unsigned char* l_dst, int l_dw, int l_dh, int l_dstride) {
    int l_y, l_x;
    if (l_sw == l_dw && l_sh == l_dh) {
        for (l_y = 0; l_y < l_dh; l_y++) memcpy(l_dst + (size_t)l_y * l_dstride, l_src + (size_t)l_y * l_sw * 4, (size_t)l_sw * 4);
        return;
    }
    for (l_y = 0; l_y < l_dh; l_y++) {
        int l_sy = (int)(((double)l_y + 0.5) * l_sh / l_dh);
        const unsigned int* l_row = (const unsigned int*)(l_src + (size_t)l_sy * l_sw * 4);
        unsigned int* l_out = (unsigned int*)(l_dst + (size_t)l_y * l_dstride);
        for (l_x = 0; l_x < l_dw; l_x++) l_out[l_x] = l_row[(int)(((double)l_x + 0.5) * l_sw / l_dw)];
    }
}

/* The frame number in the top row of the picture, read from the SURFACE: 14 blocks of 16 x 16
   source pixels, most significant bit first, light = 1. -1 when a block is neither dark nor light. */
static int s5v_barcode(const unsigned char* l_data, int l_stride, int l_dw, int l_dh, int l_sw, int l_sh) {
    int l_k, l_value = 0;
    for (l_k = 0; l_k < 14; l_k++) {
        int l_x = (int)(((double)(l_k * 16 + 8) + 0.5) * l_dw / l_sw);
        int l_y = (int)(((double)8 + 0.5) * l_dh / l_sh);
        const unsigned char* l_p = l_data + (size_t)l_y * l_stride + (size_t)l_x * 4;
        int l_lum = (l_p[0] + l_p[1] + l_p[2]) / 3;
        if (l_lum > 200) l_value = l_value * 2 + 1;
        else if (l_lum < 56) l_value = l_value * 2;
        else return -1;
    }
    return l_value;
}

static double s5v_now(void) {
    LARGE_INTEGER l_f, l_c;
    QueryPerformanceFrequency(&l_f);
    QueryPerformanceCounter(&l_c);
    return (double)l_c.QuadPart / (double)l_f.QuadPart;
}

typedef struct { DWORD pid; HWND found; } s5v_find;

static BOOL CALLBACK s5v_enum(HWND l_h, LPARAM l_p) {
    s5v_find* l_f = (s5v_find*)l_p;
    DWORD l_pid = 0;
    GetWindowThreadProcessId(l_h, &l_pid);
    if (l_pid == l_f->pid && IsWindowVisible(l_h) && GetWindow(l_h, GW_OWNER) == NULL) {
        l_f->found = l_h;
        return FALSE;
    }
    return TRUE;
}

/* The first visible top-level window of this process; NULL when none. */
static HWND s5v_own_window(void) {
    s5v_find l_f;
    l_f.pid = GetCurrentProcessId();
    l_f.found = NULL;
    EnumWindows(s5v_enum, (LPARAM)&l_f);
    return l_f.found;
}

/* Move our window to (x, y) without sizing, restacking or activating it; fills `l_rect' with
   left, top, right, bottom and `l_fg' with 1 when it is the foreground window. 1 when found. */
static int s5v_place(int l_x, int l_y, int* l_rect, int* l_fg) {
    HWND l_h = s5v_own_window();
    RECT l_r;
    if (!l_h) return 0;
    SetWindowPos(l_h, NULL, l_x, l_y, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
    GetWindowRect(l_h, &l_r);
    l_rect[0] = l_r.left; l_rect[1] = l_r.top; l_rect[2] = l_r.right; l_rect[3] = l_r.bottom;
    *l_fg = (GetForegroundWindow() == l_h) ? 1 : 0;
    return 1;
}

#endif
