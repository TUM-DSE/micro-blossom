/*
 * Circuit-level service responses from the accelerator RTL (host, not firmware).
 *
 * Request lines on stdin are "<case-id> <request hex>", as for circuit_hosted_harness.c, and
 * responses leave on stdout as "CASE <case-id> <response hex>" plus a DECODE summary line.
 *
 * The decode outputs (status, correction edges, accelerator operations) of each syndrome are
 * the ones the production decoder produced against the generated accelerator RTL in the
 * co-simulation; argv[1] is the table circuit_model.py rtl-table writes from that run. The
 * record itself is built by the firmware's microblossom_service_make_response from the
 * request header, so route fields, round and sequence echo exactly as the request carries them.
 * A syndrome that is not in the table is an error: nothing is decoded here.
 *
 * service_test.c is included unchanged for its provider mock and for the same linkage as the
 * hosted harness; only its main() is renamed away.
 */
#define main microblossom_service_test_main
#include "service_test.c"
#undef main

#include <stdio.h>
#include <stdlib.h>

#define RTL_ROWS_MAX 256u

struct rtl_row {
    uint16_t defect_count;
    uint16_t defects[MICROBLOSSOM_MAX_DEFECTS];
    uint16_t status;
    uint16_t edge_count;
    uint16_t edges[MICROBLOSSOM_MAX_CORRECTION_EDGES];
    uint16_t operations;
};

static struct rtl_row rows[RTL_ROWS_MAX];
static size_t row_count;

static int hex_nibble(int c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

/* "-" is the empty list; otherwise comma-separated decimal values. Returns the count, or -1. */
static long parse_list(const char *text, uint16_t *out, size_t capacity) {
    size_t n = 0;
    const char *p = text;
    if (strcmp(text, "-") == 0) return 0;
    for (;;) {
        char *end;
        unsigned long value;
        if (n >= capacity) return -1;
        value = strtoul(p, &end, 10);
        if (end == p || value > 65535ul) return -1;
        out[n++] = (uint16_t)value;
        if (*end == '\0') break;
        if (*end != ',') return -1;
        p = end + 1;
    }
    return (long)n;
}

static int load_table(const char *path) {
    static char defects_text[4096], edges_text[4096];
    char line[8192];
    FILE *file = fopen(path, "r");
    if (file == NULL) return 0;
    while (fgets(line, sizeof line, file) != NULL) {
        unsigned status, edge_count, operations;
        struct rtl_row *row;
        long defects, edges;
        if (row_count >= RTL_ROWS_MAX) goto fail;
        if (sscanf(line, "%4095s %u %u %4095s %u", defects_text, &status, &edge_count, edges_text,
                   &operations) != 5) goto fail;
        row = &rows[row_count];
        defects = parse_list(defects_text, row->defects, MICROBLOSSOM_MAX_DEFECTS);
        edges = parse_list(edges_text, row->edges, MICROBLOSSOM_MAX_CORRECTION_EDGES);
        if (defects < 0 || edges < 0 || edges != (long)edge_count || status > 65535u ||
            operations > 65535u) goto fail;
        row->defect_count = (uint16_t)defects;
        row->edge_count = (uint16_t)edges;
        row->status = (uint16_t)status;
        row->operations = (uint16_t)operations;
        ++row_count;
    }
    fclose(file);
    return row_count > 0u;
fail:
    fclose(file);
    return 0;
}

static const struct rtl_row *find_row(const uint8_t *request) {
    uint16_t count = (uint16_t)(request[QSHELL_HEADER_BYTES + 6u] |
                                (request[QSHELL_HEADER_BYTES + 7u] << 8));
    size_t i, r;
    for (r = 0u; r < row_count; ++r) {
        const struct rtl_row *row = &rows[r];
        if (row->defect_count != count) continue;
        for (i = 0u; i < count; ++i) {
            const uint8_t *at = request + QSHELL_HEADER_BYTES + 40u + 2u * i;
            if ((uint16_t)(at[0] | (at[1] << 8)) != row->defects[i]) break;
        }
        if (i == count) return row;
    }
    return NULL;
}

int main(int argc, char **argv) {
    static char case_id[128];
    static char request_hex[2 * MICROBLOSSOM_REQUEST_PACKET_BYTES + 8];
    static uint8_t request[MICROBLOSSOM_REQUEST_PACKET_BYTES];
    static uint8_t reply[MICROBLOSSOM_RESPONSE_PACKET_BYTES];

    if (argc != 2 || !load_table(argv[1])) {
        fprintf(stderr, "circuit_rtl_harness: RTL table %s missing or malformed\n",
                argc == 2 ? argv[1] : "(none)");
        return 2;
    }
    while (scanf("%127s %s", case_id, request_hex) == 2) {
        size_t i, length = strlen(request_hex) / 2;
        const struct rtl_row *row;
        size_t reply_length;
        if (length != MICROBLOSSOM_REQUEST_PACKET_BYTES) {
            fprintf(stderr, "request %s is %zu bytes, expected %u\n", case_id, length,
                    (unsigned)MICROBLOSSOM_REQUEST_PACKET_BYTES);
            return 2;
        }
        for (i = 0u; i < length; ++i) {
            request[i] = (uint8_t)((hex_nibble(request_hex[2 * i]) << 4) | hex_nibble(request_hex[2 * i + 1]));
        }
        row = find_row(request);
        if (row == NULL) {
            fprintf(stderr, "request %s: no RTL decode for this syndrome in the table\n", case_id);
            return 4;
        }
        reply_length = microblossom_service_make_response(request, length, reply, sizeof(reply), row->status,
                                                          row->edges, row->edge_count, row->operations);
        if (reply_length != MICROBLOSSOM_RESPONSE_PACKET_BYTES) {
            fprintf(stderr, "response for %s has %zu bytes\n", case_id, reply_length);
            return 3;
        }
        printf("CASE %s ", case_id);
        for (i = 0u; i < reply_length; ++i) {
            printf("%02x", reply[i]);
        }
        printf("\nDECODE %s status=%u edges=%u ops=%u\n", case_id, (unsigned)row->status,
               (unsigned)row->edge_count, (unsigned)row->operations);
        fflush(stdout);
    }
    return 0;
}
