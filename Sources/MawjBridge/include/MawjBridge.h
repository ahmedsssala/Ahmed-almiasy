#ifndef MAWJ_BRIDGE_H
#define MAWJ_BRIDGE_H
#include <stdint.h>
typedef struct MawjToken MawjToken;
MawjToken *mawj_token_create(void);
void mawj_token_cancel(MawjToken *token);
void mawj_token_set_paused(MawjToken *token, int paused);
int mawj_wait_if_paused(MawjToken *token);
int mawj_is_cancelled(MawjToken *token);
void mawj_token_free(MawjToken *token);
void mawj_free(void *pointer);
typedef void (*MawjEvent)(const char *json, void *context);
char *mawj_download(const char *root, const char *request, MawjToken *token, MawjEvent event, void *context);
char *mawj_extract(const char *root, const char *request, MawjToken *token);
// Starts the interpreter and loads the extraction engine ahead of the first request. Release the result with mawj_free.
char *mawj_prewarm(const char *root);
// Where compiled Python modules are cached. Call before the first request; later calls have no effect.
void mawj_set_bytecode_cache(const char *path);
const char *mawj_ffmpeg_version(void);
typedef void (*MawjStatus)(int phase, double progress, void *context);
// Read local media only. Result is JSON owned by the caller; release with mawj_free.
char *mawj_probe_media(const char *path, MawjToken *token);
typedef struct { double start; double end; } MawjSegment;
typedef struct { double start; double end; const char *text; } MawjSubtitleCue;
// Remuxes one or two local files into `output` plus the chosen extension, leaving out `segments`. Returns a
// negative value and fills `error` on failure. `status` receives a ProcessingPhase and progress in 0...1 (or -1).
int mawj_remux(const char *first, const char *second, const char *output, int audio_only,
                MawjToken *token, void *context, char *error, int error_size,
                char *extension, int extension_size, const char *cover_path,
                const MawjSegment *segments, int segment_count,
                const MawjSubtitleCue *subtitles, int subtitle_count, const char *language, const char *subtitle_name,
                MawjStatus status);
#endif
