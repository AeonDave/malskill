# Concurrency in C++

## Cancellation and lifetime

A joinable [`std::jthread`](https://eel.is/c++draft/thread.jthread.cons) requests stop on its **own** stop source and joins on destruction. A lambda watching an unrelated token can hang on an early return or exception. A stop request alone does not wake an ordinary blocking read or `condition_variable::wait`.

For a cancellable wait, pass the injected token to the C++20 [`condition_variable_any` overload](https://eel.is/c++draft/thread.condvarany.intwait). The result reports the predicate, not whether cancellation was requested. Choose which wins if both occur.

```cpp
#include <condition_variable>
#include <mutex>
#include <stop_token>
#include <thread>

struct Gate {
    std::mutex mu;
    std::condition_variable_any cv;
    bool ready = false;

    bool wait(std::stop_token stop) {
        std::unique_lock lock(mu);
        cv.wait(lock, stop, [this] { return ready; });
        return ready && !stop.stop_requested();  // prefer an observed stop
    }

    void open() {
        {
            std::lock_guard lock(mu);
            ready = true;
        }
        cv.notify_all();
    }
};
```

`Gate` is a one-way latch. For a queue, consume an item under the same lock before releasing it. Run callbacks outside the lock. Declare the worker **after** the state it uses so it is destroyed first:

```cpp
void run(bool cancel) {
    Gate gate;
    std::jthread worker([&gate](std::stop_token stop) {
        if (!gate.wait(stop)) return;
        // Handle the ready state.
    });
    if (cancel) return;  // destruction requests stop and joins
    gate.open();
    worker.join();       // finish normally without requesting stop
}
```

Do not join while holding a lock the worker needs. A stop callback may run synchronously inside `request_stop()`; avoid holding locks it acquires. Test stop before the wait, while blocked, and during normal completion.

## Shared state

- Keep the predicate and its updates under the same mutex. Notifications are not stored events. Use a predicate wait for both early notifications and spurious wakeups.
- For distinct mutexes, `std::scoped_lock lock(a, b);` uses [deadlock avoidance](https://eel.is/c++draft/thread.lock.algorithm), not atomic acquisition of the pair. Do not pass the same nonrecursive mutex twice.
- A relaxed atomic counter counts updates without publishing other data. An acquire load of that counter cannot turn a relaxed increment into a release. To publish immutable data, initialize it before a release store and consume it only after an acquire load observing that publication. Reuse or concurrent mutation needs its own synchronization.

## Results and failures

Use [`std::async`](https://eel.is/c++draft/futures.async) when the caller owns the result and will call `get()` to observe exceptions. The default policy can defer execution until a non-timed wait or `get()`. Specify `std::launch::async` when deferred work is unacceptable. Discarding the last future for unfinished asynchronous work can block at the end of the expression and serialize consecutive calls. This is not a property of all futures.

An uncaught exception leaving a thread entry function terminates the process. Transport failures explicitly, for example through a promise. For race detection use a [separate TSan build](tooling-build.md#sanitizers); for a hang, capture all thread stacks and identify the waiter, predicate and missing wakeup.
