/*
 * ke7_sparse_tool — tiny sparse-chunk dump/restore helper for Android block devices.
 *
 * The KE7's userdata partition is 52 GB but only ~5.5 GB is in use, and adb/USB
 * throughput is only ~12 MB/s. Dumping/restoring the raw partition takes over an
 * hour; this helper skips all-zero 1 MiB chunks and carries a CRC32 per chunk.
 *
 * Record format (little-endian, streamed over stdout/stdin):
 *   uint64 offset
 *   uint32 length   (0 = end of stream; then offset = total device size)
 *   uint32 crc32    (CRC32 of data)
 *   uint8  data[length]
 *
 * Usage:
 *   ke7_sparse_tool dump <device>
 *   ke7_sparse_tool restore <device> [--verify]
 *
 * Build: aarch64-linux-gnu-gcc -O2 -static -s -o ke7_sparse_tool ke7_sparse_tool.c
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#define CHUNK (1024u * 1024u)      /* 1 MiB granularity */
#define READBUFSZ (4u * CHUNK)     /* 4 MiB raw read buffer */

static uint32_t crc_table[256];
static void crc32_init(void) {
    for (uint32_t i = 0; i < 256; i++) {
        uint32_t c = i;
        for (int k = 0; k < 8; k++)
            c = (c & 1) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
        crc_table[i] = c;
    }
}
static uint32_t crc32_update(uint32_t crc, const uint8_t *p, size_t n) {
    crc = ~crc;
    while (n--) crc = crc_table[(crc ^ *p++) & 0xFF] ^ (crc >> 8);
    return ~crc;
}
static int all_zero(const uint8_t *p, size_t n) {
    const uint64_t *q = (const uint64_t *)p;
    size_t i;
    for (i = 0; i < n / 8; i++)
        if (q[i]) return 0;
    for (i = (n / 8) * 8; i < n; i++)
        if (p[i]) return 0;
    return 1;
}
static void put_le32(uint8_t *p, uint32_t v) {
    p[0] = v; p[1] = v >> 8; p[2] = v >> 16; p[3] = v >> 24;
}
static void put_le64(uint8_t *p, uint64_t v) {
    for (int i = 0; i < 8; i++) p[i] = v >> (8 * i);
}
static uint32_t get_le32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static uint64_t get_le64(const uint8_t *p) {
    uint64_t v = 0;
    for (int i = 0; i < 8; i++) v |= (uint64_t)p[i] << (8 * i);
    return v;
}
static int write_all(int fd, const void *buf, size_t n) {
    const uint8_t *p = buf;
    while (n) {
        ssize_t w = write(fd, p, n);
        if (w < 0) { if (errno == EINTR) continue; return -1; }
        p += w; n -= w;
    }
    return 0;
}
static ssize_t read_full(int fd, void *buf, size_t n) {
    uint8_t *p = buf;
    size_t got = 0;
    while (got < n) {
        ssize_t r = read(fd, p + got, n - got);
        if (r < 0) { if (errno == EINTR) continue; return -1; }
        if (r == 0) break;
        got += r;
    }
    return got;
}
static int do_dump(const char *path) {
    int fd = open(path, O_RDONLY);
    if (fd < 0) { perror("open"); return 1; }
    off_t total = lseek(fd, 0, SEEK_END);
    if (total < 0) { perror("lseek"); close(fd); return 1; }
    if (lseek(fd, 0, SEEK_SET) < 0) { perror("lseek"); close(fd); return 1; }
    uint8_t *buf = malloc(READBUFSZ);
    if (!buf) { perror("malloc"); close(fd); return 1; }
    uint64_t off = 0, chunks = 0, sent = 0, scanned = 0;
    while (1) {
        ssize_t n = read_full(fd, buf, READBUFSZ);
        if (n < 0) { perror("read"); free(buf); close(fd); return 1; }
        if (n == 0) break;
        for (ssize_t pos = 0; pos < n; pos += CHUNK) {
            size_t len = (size_t)((n - pos) < CHUNK ? (n - pos) : CHUNK);
            const uint8_t *chunk = buf + pos;
            if (!all_zero(chunk, len)) {
                uint8_t hdr[16];
                uint32_t crc = crc32_update(0, chunk, len);
                put_le64(hdr, (uint64_t)(off + pos));
                put_le32(hdr + 8, (uint32_t)len);
                put_le32(hdr + 12, crc);
                if (write_all(1, hdr, 16) || write_all(1, chunk, len)) {
                    fprintf(stderr, "write stdout failed: %s\n", strerror(errno));
                    free(buf); close(fd); return 1;
                }
                chunks++; sent += len;
            }
        }
        off += n; scanned += n;
        if (off >= total) break;
    }
    uint8_t hdr[16];
    put_le64(hdr, (uint64_t)total);
    put_le32(hdr + 8, 0);
    put_le32(hdr + 12, 0);
    if (write_all(1, hdr, 16)) { perror("write"); free(buf); close(fd); return 1; }
    fprintf(stderr, "dump done: total=%llu scanned=%llu chunks=%llu sent=%llu\n",
            (unsigned long long)total, (unsigned long long)scanned,
            (unsigned long long)chunks, (unsigned long long)sent);
    free(buf); close(fd);
    return 0;
}

struct rec { uint64_t off; uint32_t len; uint32_t crc; };

static int do_restore(const char *path, int verify) {
    int fd = open(path, O_RDWR);
    if (fd < 0) {
        fd = open(path, O_RDWR | O_CREAT, 0644);
        if (fd < 0) { perror("open"); return 1; }
    }
    uint8_t *buf = malloc(CHUNK);
    if (!buf) { perror("malloc"); close(fd); return 1; }
    struct rec *recs = NULL;
    size_t nrec = 0, cap = 0;
    uint64_t total = 0, chunks = 0, written = 0;
    for (;;) {
        uint8_t hdr[16];
        ssize_t r = read_full(0, hdr, 16);
        if (r != 16) {
            if (r == 0) { fprintf(stderr, "unexpected EOF in header\n"); }
            else fprintf(stderr, "short header (%zd)\n", r);
            free(buf); free(recs); close(fd); return 1;
        }
        uint64_t off = get_le64(hdr);
        uint32_t len = get_le32(hdr + 8);
        uint32_t crc = get_le32(hdr + 12);
        if (len == 0) { total = off; break; }
        if (len > CHUNK) { fprintf(stderr, "bad len %u\n", len); free(buf); free(recs); close(fd); return 1; }
        if (read_full(0, buf, len) != (ssize_t)len) { fprintf(stderr, "short data\n"); free(buf); free(recs); close(fd); return 1; }
        if (crc32_update(0, buf, len) != crc) { fprintf(stderr, "crc mismatch at off %llu\n", (unsigned long long)off); free(buf); free(recs); close(fd); return 1; }
        if (pwrite(fd, buf, len, (off_t)off) != (ssize_t)len) { perror("pwrite"); free(buf); free(recs); close(fd); return 1; }
        if (nrec == cap) { cap = cap ? cap * 2 : 1024; recs = realloc(recs, cap * sizeof(*recs)); if (!recs) { perror("realloc"); return 1; } }
        recs[nrec].off = off; recs[nrec].len = len; recs[nrec].crc = crc; nrec++;
        chunks++; written += len;
    }
    struct stat st;
    if (fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && total > 0) {
        if (ftruncate(fd, (off_t)total)) { perror("ftruncate"); }
    }
    if (fsync(fd)) { perror("fsync"); }
    if (verify) {
        uint64_t bad = 0;
        for (size_t i = 0; i < nrec; i++) {
            if (pread(fd, buf, recs[i].len, (off_t)recs[i].off) != (ssize_t)recs[i].len) { bad++; continue; }
            if (crc32_update(0, buf, recs[i].len) != recs[i].crc) bad++;
        }
        if (bad) { fprintf(stderr, "verify FAILED: %llu/%zu chunks bad\n", (unsigned long long)bad, nrec); free(buf); free(recs); close(fd); return 1; }
        fprintf(stderr, "verify OK: %zu chunks\n", nrec);
    }
    fprintf(stderr, "restore done: total=%llu chunks=%llu written=%llu\n",
            (unsigned long long)total, (unsigned long long)chunks, (unsigned long long)written);
    free(buf); free(recs); close(fd);
    return 0;
}

int main(int argc, char **argv) {
    crc32_init();
    if (argc < 3) {
        fprintf(stderr, "usage: %s dump <device> | restore <device> [--verify]\n", argv[0]);
        return 2;
    }
    if (!strcmp(argv[1], "dump")) return do_dump(argv[2]);
    if (!strcmp(argv[1], "restore")) {
        int verify = (argc > 3 && !strcmp(argv[3], "--verify"));
        return do_restore(argv[2], verify);
    }
    fprintf(stderr, "unknown command %s\n", argv[1]);
    return 2;
}
