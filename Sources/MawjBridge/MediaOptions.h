#include "MawjBridge.h"
#ifdef __APPLE__
#include <AetherLibavformat/avformat.h>
#include <AetherLibavutil/base64.h>
#include <AetherLibavutil/intreadwrite.h>
#include <AetherLibavutil/mem.h>
#else
#include <libavformat/avformat.h>
#include <libavutil/base64.h>
#include <libavutil/intreadwrite.h>
#include <libavutil/mem.h>
#endif
typedef struct { double start, end; } MawjCut;
int mawj_prepare_segments(AVFormatContext *video, int video_index, double duration,
                          const MawjSegment *segments, int count, MawjToken *token,
                          MawjCut **cuts, int *cut_count);
double mawj_removed_before(const MawjCut *cuts, int count, double time, int *skip);
int mawj_add_artwork(AVFormatContext *output, const char *path, const char *extension, MawjToken *token, AVPacket **picture);
typedef struct {
    MawjSubtitleCue *cues;
    int count, index;
    AVStream *stream;
} MawjCaptions;
int mawj_add_subtitles(AVFormatContext *output, const char *extension,
                       const MawjSubtitleCue *cues, int count, const char *language, const char *name,
                       const MawjCut *cuts, int cut_count, double duration, MawjToken *token, MawjCaptions *captions);
int mawj_write_subtitle(AVFormatContext *output, MawjCaptions *captions);
