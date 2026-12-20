# Ownership, lifetime and RAII

## Resource transfer

Acquire a resource into an owning member before the next operation that may throw. If construction fails, fully constructed members are destroyed but the incomplete object's destructor does not run. Prefer an existing owner with the correct release operation.

```cpp
#include <cstdio>
#include <memory>

struct CloseFile {
    void operator()(std::FILE* file) const noexcept { std::fclose(file); }
};
using File = std::unique_ptr<std::FILE, CloseFile>;

File open_input(const char* path) {
#ifdef _MSC_VER
    std::FILE* file = nullptr;
    if (::fopen_s(&file, path, "rb") != 0) return {};
    return File{file};
#else
    return File{std::fopen(path, "rb")};
#endif
}
```

Check the returned owner before use. `get()` borrows; `release()` relinquishes ownership without closing. A destructor cannot report a failed write or close to the caller. For outputs that need a durable success result, define a checked finalization operation and keep destruction non-throwing.

For a custom owner of an integer handle, a defaulted move copies the integer. Transfer it with `std::exchange` to the API's invalid sentinel, release the destination's prior resource on move assignment, and disable copying unless the API provides duplication. Test move construction, assignment into a nonempty owner and destruction of both objects.

## Views

```cpp
#include <string>
#include <string_view>

std::string_view prefix(const std::string& s) {
    return std::string_view{s}.substr(0, 4);
}
```

`s.substr(0, 4)` returns a temporary **string**; returning a view into it dangles. The view above borrows from the caller instead. It still dangles after `auto v = prefix(std::string{"temporary"});`. Return an owning string when callers need independent lifetime. A subview's `data()` need not end in a null terminator at its logical end.

A `span` carries a length, not an owner. Reallocation invalidates pointers into a vector even if the vector object survives. Prefer an index only if insertion, erasure and reordering cannot change what the index means.

## Callbacks

- If work may be dropped after destruction, capture `weak_from_this()` after shared ownership is established. Lock it once inside the callback and keep the resulting owner alive through the use. Calling it during construction can capture a permanently empty weak pointer.
- If work must finish, give the task ownership of its inputs or join it before destruction. A strong self-capture stored by the same object can form a cycle. Check which thread may release the last owner before joining in a destructor.
- Never create a second independent `shared_ptr` from an already-owned raw pointer. Share the existing control block. Synchronize access to the pointee separately.

[Temporary lifetime](https://eel.is/c++draft/class.temporary) · [Vector invalidation](https://eel.is/c++draft/vector.capacity) · [Shared ownership](https://eel.is/c++draft/util.smartptr.enab)
