# Memory management and ownership

## Ownership vocabulary

Use these terms consistently in headers and reviews:

- **borrowed**: caller keeps lifetime responsibility
- **owned**: the named owner releases the resource with its matching destructor
- **transferred**: responsibility changes hands in the documented direction and only at the specified success point

## Ownership rule

Allocate and free in the same module and at the same level of abstraction.

## API naming pattern

- Constructors: `foo_create`, `foo_open`, `foo_new`
- Destructors: `foo_destroy`, `foo_close`, `foo_free`
- Init/deinit for stack objects: `foo_init`, `foo_deinit`

```c
/* caller-owned output buffer */
int foo_encode(const struct foo *in, uint8_t *out, size_t out_cap, size_t *out_len);

/* callee allocates, caller frees via foo_buffer_free */
int foo_encode_alloc(const struct foo *in, uint8_t **out, size_t *out_len);
void foo_buffer_free(uint8_t *p);
```

## Common safety rules

- Clearing an owning slot after `free` does not clear other aliases. Define when borrowers must stop using them.
- Give zero length an explicit representation. Do not rely on `realloc(ptr, 0)` to implement a portable release.
- Avoid large stack allocations.
- Ensure `calloc(count, size)` multiplication does not wrap.

## Allocation arithmetic guards

```c
if (count != 0 && size > SIZE_MAX / count) {
	return -1; /* overflow */
}
void *p = calloc(count, size);
```

## Resize without losing the owner

```c
#include <stdint.h>
#include <stdlib.h>

int resize_bytes(uint8_t **data, size_t n) {
    if (!data) return -1;
    if (!n) {
        free(*data);
        *data = NULL;
        return 0;
    }
    uint8_t *next = realloc(*data, n);
    if (!next) return -1;
    *data = next;
    return 0;
}
```

The slot must contain `NULL` or a compatible allocation. For a positive size, a failed [`realloc`](https://pubs.opengroup.org/onlinepubs/9799919799/functions/realloc.html) leaves the old allocation intact. On success recompute interior pointers from validated offsets even if the numeric address appears unchanged. Commit the new capacity only after success.

## Transfer-of-ownership pattern

Here `list_push_raw` must not consume the item on failure. Exercise that failure and check that exactly one owner remains.

```c
int list_push_take(struct list *lst, struct item **it) {
	if (!lst || !it || !*it) return -1;
	if (list_push_raw(lst, *it) != 0) return -1;
	*it = NULL;  /* transfer complete */
	return 0;
}
```

## Common anti-patterns

- Returning pointers to stack memory.
- Freeing memory through a different allocator family.
- Hidden ownership transfer without naming/docs.
- Freeing borrowed memory in callee.

## Quick checklist

- [ ] Every pointer parameter ownership is documented.
- [ ] Allocator/deallocator families match.
- [ ] Transfer-of-ownership functions null out caller handle when successful.
- [ ] Allocation size arithmetic is overflow-safe.

References:
- CERT C Memory Management (MEM): https://wiki.sei.cmu.edu/confluence/spaces/c/pages/87151930/Rec.+08.+Memory+Management+MEM
