// Compares two recordings of the lists of rectangles (shared/sprites_draw.c with
// SPRITES_RECORD) and says where they differ first. Used by compare_rects.sh.
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { COUNT = 64000, FRAMES = 1050 };

int main(int argc, char **argv) {
    static int32_t list[2][COUNT][5];
    static const char *const name[] = {"x", "y", "width", "height", "color"};
    FILE *f[2];
    if (argc != 3) return 2;
    for (int i = 0; i < 2; i++) {
        f[i] = fopen(argv[i + 1], "rb");
        if (!f[i]) {
            perror(argv[i + 1]);
            return 2;
        }
    }
    for (int frame = 0; frame < FRAMES; frame++) {
        for (int i = 0; i < 2; i++) {
            const char *who = i == 0 ? "reference" : "program";
            int64_t count;
            if (fread(&count, sizeof count, 1, f[i]) != 1) {
                printf("%s: no list of frame %d\n", who, frame);
                return 1;
            }
            if (count != COUNT) {
                printf("%s: %" PRId64 " rectangles in frame %d\n", who, count, frame);
                return 1;
            }
            if (fread(list[i], sizeof list[i], 1, f[i]) != 1) {
                printf("%s: the list of frame %d ends early\n", who, frame);
                return 1;
            }
        }
        if (memcmp(list[0], list[1], sizeof list[0]) == 0) continue;
        for (int r = 0; r < COUNT; r++) {
            for (int k = 0; k < 5; k++) {
                if (list[0][r][k] == list[1][r][k]) continue;
                printf("frame %d, rectangle %d: %s is %" PRIu32 " and must be %" PRIu32 " (as 32 bits without a sign)\n", frame, r,
                       name[k], (uint32_t)list[1][r][k], (uint32_t)list[0][r][k]);
                return 1;
            }
        }
    }
    for (int i = 0; i < 2; i++) {
        if (fgetc(f[i]) != EOF || ferror(f[i])) {
            printf("%s: more than %d frames, or an error\n", i == 0 ? "reference" : "program", FRAMES);
            return 1;
        }
    }
    printf("all %d lists of rectangles are the same\n", FRAMES);
    return 0;
}
