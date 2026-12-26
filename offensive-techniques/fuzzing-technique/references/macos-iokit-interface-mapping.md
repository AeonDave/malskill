# macOS IOKit: map user-client selectors and argument sizes before fuzzing

Load when a macOS driver or kext is the target and every reachable `IOConnectCallMethod` selector with its argument sizes is needed before fuzzing. The return code of each probe is the oracle.

## Entry points

- Find the service with `IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching("<IOClass>"))` (first registered match) or `IOServiceAddMatchingNotification` (services not yet registered); both take a matching dictionary built with `IOServiceMatching`, `IOServiceNameMatching` or `IOBSDNameMatching` (SDK header `IOKitLib.h`).
- `IOServiceOpen(service, mach_task_self(), type, &connect)` returns the `io_connect_t`. The kernel passes `type` untouched to the driver's `newUserClient(owningTask, securityID, type, …)` override and, when that fails, instantiates the service's `IOUserClientClass` property for any `type`, handing `type` to that class's `initWithTask` ([IOService.cpp](https://github.com/apple-oss-distributions/xnu/blob/xnu-11417.101.15/iokit/Kernel/IOService.cpp)). Type 0 as the default client is driver convention, not a kernel rule: read each driver's `newUserClient` in the disassembly to learn which type yields which class; a service with neither an override nor `IOUserClientClass` opens with `kIOReturnUnsupported`.
- Before the driver runs, `mac_iokit_check_open_service(cred, service, type)` can deny the open with `kIOReturnNotPermitted` (`0xe00002e2`); that code says nothing about the type.
- `IOConnectCallMethod(connect, selector, input, inputCnt, inputStruct, inputStructCnt, output, &outputCnt, outputStruct, &outputStructCnt)` carries scalars and a struct in both directions; `IOConnectCallAsyncMethod` inserts `wake_port`, `reference`, `referenceCnt` after `selector` and reaches the method through the async variant of the legacy lookup or the `allowAsync` flag of a 2022 entry.

## Brokered reach (iOS)

- A sandboxed iOS app has no direct `IOServiceOpen` on most drivers: a system daemon such as `mediaserverd` holds the entitlement and issues the `IOConnectCall*` for its clients, so the surface to map is the broker's IPC (XPC or Mach messages carrying the client's parameters), not the user-client selector table. Identify the daemon that opens the driver and mutate the parameters it forwards per unit — a value rejected at setup time may be accepted per frame.
- Put per-frame decode parameters in the mutated set: CVE-2018-4109 ([advisory](https://support.apple.com/en-us/HT208463); Graphics Driver, memory corruption from a crafted app, fixed in iOS 11.2.5) was reached through a media daemon's tile-decode call.

## Static map

- `ipsw kernel extract <kernelcache> --all -o <dir>` writes every KEXT as a standalone Mach-O; `--imports` on the same command resolves undefined symbols, so `newUserClient`, `getTargetAndMethodForIndex`, `externalMethod` and `dispatchExternalMethod` are named. `ipsw kernel kexts <kernelcache>` lists the bundle ids ([ipsw kernel guide](https://blacktop.github.io/ipsw/docs/guides/kernel)).
- In each `IOUserClient` / `IOUserClient2022` subclass read the selector table ([IOUserClient.h](https://github.com/apple-oss-distributions/xnu/blob/xnu-11417.101.15/iokit/IOKit/IOUserClient.h)):
  - Legacy: `getTargetAndMethodForIndex(&object, selector)` returns an `IOExternalMethod*` with `object`, `func`, `flags` (the `kIOUCScalarIStructI`-style type) and the two expected counts `count0`, `count1`.
  - Dispatch: an `IOExternalMethodDispatch` array (0x18 bytes: `function`, `checkScalarInputCount`, `checkStructureInputSize`, `checkScalarOutputCount`, `checkStructureOutputSize`) indexed by the subclass's `externalMethod` override, or an `IOExternalMethodDispatch2022` array (0x28 bytes, adds `allowAsync` and `checkEntitlement`) indexed by `IOUserClient2022::dispatchExternalMethod`.
- No public tool lists these tables (`ipsw` extracts KEXTs and names symbols only): reading them is a disassembly task.
- To name a consumer's virtual call on a shared object (the stripped iOS kext shows only a slot index), list the kexts that embed the provider's class or matching string (`grep -la '<string>' <dir>/*` on the extracted set), then read the name at that index from the macOS build of the provider class, which keeps symbols: the `vtable for'<Class>'` symbol starts the vtable and slot i follows the two header words (offset-to-top, RTTI); confirm the match by the function body, not the index alone: a getter's return value can feed a length argument at a downstream sink.

## Checks before the handler

In every path the kernel compares counts and sizes with the table entry before calling the method, first match wins ([IOUserClient.cpp](https://github.com/apple-oss-distributions/xnu/blob/xnu-11417.101.15/iokit/Kernel/IOUserClient.cpp) on xnu-11417.101.15; codes from [IOReturn.h](https://github.com/apple-oss-distributions/xnu/blob/xnu-11417.101.15/iokit/IOKit/IOReturn.h)). Rows follow the 2022 order; the legacy row is that path's own check:

| Condition | Return |
|---|---|
| 2022 dispatch: `selector >= dispatchArrayCount` | `kIOReturnBadArgument` `0xe00002c2` |
| Scalar-input count, struct-input size, scalar-output count or struct-output size differs from the entry | `kIOReturnBadArgument` |
| Entry field is `kIOUCVariableStructureSize` (`0xffffffff`) | any size accepted |
| Async call on a 2022 entry without `allowAsync` | `kIOReturnBadArgument` |
| 2022 `checkEntitlement` the caller lacks | `kIOReturnNotPrivileged` `0xe00002c1` |
| 2022 entry with NULL `function` | `kIOReturnNoCompletion` `0xe00002ea` |
| Legacy `getTargetAndMethodForIndex` (or its async variant) returns NULL | `kIOReturnUnsupported` `0xe00002c7` |

The legacy shim also logs `IOUserClient inputCount count mismatch` with both counts to the kernel log; the dispatch paths log nothing.

## Size oracle

1. Per connection type, call each selector with all four sizes at 0: `kIOReturnUnsupported` (legacy) or a `kIOReturnBadArgument` that persists at every count (2022) means no such selector.
2. Sweep one dimension at a time with the other three at 0, smallest first: scalar counts 0..16 (`kIOExternalMethodScalarInputCountMax`; the legacy shim has no case above 5), struct sizes upward, starting at the static map's value when there is one. The first value that stops returning `kIOReturnBadArgument` is the accepted size; the checks are equality, so no other value passes.
3. A selector still at `kIOReturnBadArgument` has two or more non-zero dimensions: nest the sweeps in kernel order (scalar input, struct input, scalar output, struct output). On a legacy client read `count0`/`count1` from the kernel-log line instead of sweeping.

## Runtime enumeration

- `ioreg -l -w0` walks the IOService plane with every property on one line: services show `IOClass` and `IOUserClientClass`, and each live user client appears under its service with `IOUserClientCreator`, the process that opened it.
- `ioscan [<class> [<min> [<max>]]]` ([Siguza/iokit-utils](https://github.com/Siguza/iokit-utils)) walks the plane, calls `IOServiceOpen` for every type in range and prints service class, type, the open's error string and the spawned user-client class: a successful open names the type-to-class pair without disassembly.
- `kmutil showloaded --list-only` names the kexts loaded on this boot; everything above sees only loaded and opened objects, so an unloaded driver never appears: map the static collection too and reconcile the two lists.

## Corpus capture

- Interpose `IOConnectCallMethod` and `IOConnectCallAsyncMethod` in the client processes named by `IOUserClientCreator` (an interposing dylib, or a debugger breakpoint on both symbols) and record per call the service, type, selector, the four sizes, the scalar values and the struct bytes.
- A harness that starts from empty arguments gets `kIOReturnBadArgument` on every selector with a non-zero check, and a wrong size never reaches the handler: recorded calls are the seeds, and mutation inside the recorded sizes is what reaches driver code.
