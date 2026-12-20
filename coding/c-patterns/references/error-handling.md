# C failure contracts

Use a status or error enum when callers need to distinguish failures. Document whether each output remains untouched, is reset, or transfers ownership on failure. When a pointer result uses `NULL` for failure, define a distinct representation for a valid empty result.

## Preserve the original failure

In C11 and later, [`errno` is thread-local](https://pubs.opengroup.org/onlinepubs/9799919799/functions/errno.html), not an implicit success flag. A successful call can leave a stale value. Check the function's documented return first. For ambiguous returns such as `strtol`, clear `errno` before the call and also check the end pointer. Save the error before logging, cleanup or crossing threads. Some APIs return the error number directly.

## Single-exit cleanup

This POSIX example returns zero or a saved error number. An empty file is a defined failure here. The output changes only after both reading and closing succeed.

```c
#include <errno.h>
#include <stdio.h>

int first_byte(const char *path, unsigned char *out) {
    if (!path || !out) return EINVAL;
    FILE *in = fopen(path, "rb");
    if (!in) return errno;

    int ch = fgetc(in);
    int rc = 0;
    if (ch == EOF) {
        rc = ferror(in) ? errno : ENODATA;
    }
    if (fclose(in) == EOF && rc == 0) rc = errno;
    if (rc == 0) *out = (unsigned char)ch;
    return rc;
}
```

With multiple resources, unwind in reverse acquisition order. Keep the first error, but propagate a failed flush or close if it is the only failure. Do not retry `fclose` on a stream after it returns. If mapping to module-specific errors, retain an unknown-error case and the original code rather than mapping every unrecognized failure to invalid input.

Test missing, empty and one-byte inputs including `0xff`. Initialize the output to a sentinel and verify it survives each failure. Inject a cleanup error separately from a primary failure.

[POSIX fgetc](https://pubs.opengroup.org/onlinepubs/9799919799/functions/fgetc.html) · [POSIX fclose](https://pubs.opengroup.org/onlinepubs/9799919799/functions/fclose.html)
