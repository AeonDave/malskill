# QNX Neutrino Workflow (7.1 and 8.x, x86_64 and aarch64le)

Load when the target is QNX Neutrino: Linux syscall payloads do not apply — every operation is a message, and the ability model decides what the payload may map, spawn and load.

## 1) Process model

- Process creation is a message to the process manager, a component of `procnto` ([QNX 8.0 Programmer's Guide: Process creation](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.prog/topic/process_PROCCREATION.html), [procnto](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.utilities/topic/p/procnto.html)); there is no `execve` kernel call.
- The system connection is coid `0x40000000`: `SYSMGR_COID` is `_NTO_SIDE_CHANNEL`, the first side channel, and side-channel ids come from a different space than file descriptors ([ConnectAttach](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/c/connectattach.html)). The value is a header constant; the 8.0 docs do not print it.
- A plain fd used as coid reaches that fd's resource manager; the messaging primitives are used the same way on it.

## 2) Calls

- `long MsgSend(int coid, const void *smsg, size_t sbytes, void *rmsg, size_t rbytes)` ([MsgSend](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/m/msgsend.html)). libc `MsgSend()` returns `-1` and sets `errno`; `MsgSend_r()` and a raw kernel call return the negative errno; any other value is the reply status.
- The kernel accesses the buffers itself: an unmapped buffer address returns `EFAULT` (`-14` from the raw call; [errno](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/e/errno.html)) instead of faulting, so a send doubles as an address probe.
- The kernel-call number, the register ABI of the raw call and the spawn message layout are not published and release-specific (they differ between 7.1 and 8.x): disassemble `MsgSend()` and `spawn()` in the target's own libc on the exact release before writing a loader.
- `execve()` needs non-NULL `argv` and `argv[0]` ([execve](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/e/execve.html)).

## 3) Library discovery

- `struct _thread_local_storage` lives on the thread's stack and `__tls()` returns it (`<sys/storage.h>`; [Thread information](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.prog/topic/process_Thread_info.html)). The field offsets inside it are release-specific: read them from the libc of the target, not from another release's layout.

## 4) AArch64 cache maintenance

- Run the D/I cache-maintenance sequence before branching into code the loader has just written: instruction sequence and the `CTR_EL0` line-size extraction are in [platform-workflows.md](platform-workflows.md) (aarch64 pitfalls checklist).

## 5) Abilities

- RWX mapping is governed by `prot_write_and_exec` (not privileged per the Abilities Reference; `map_fixed` covers only `MAP_FIXED`); `exec*`, `spawn*` and `posix_spawn` need `SPAWN`; `dlopen()` needs `PROT_EXEC` and `MAP_FIXED` plus a trusted library or `UNTRUSTED_EXEC` ([Abilities Reference](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.security.system/topic/manual/abilities_reference.html), [dlopen](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/d/dlopen.html)).
- `procmgr_ability()` changes the abilities in-process (ROOT and NONROOT domains); a security policy is the other source ([procmgr_ability](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.lib_ref/topic/p/procmgr_ability.html)).
- Read the live set with `pidin -p <pid> abilities` ([pidin](https://www.qnx.com/developers/docs/8.0/com.qnx.doc.neutrino.utilities/topic/p/pidin.html)): `R` held when euid 0, `N` held when euid non-zero, `L` locked, `I` inherited by spawn or exec, `D` custom ability with unknown default, `*` always denied until `procmgr_ability_create()`; output beyond basic needs `PROCMGR_AID_XPROCESS_QUERY`, full output also `PROCMGR_AID_XPROCESS_MEM_READ`.
- Mappings: `/proc/<pid>/pmap`, created by `procnto` with its `-u` mask (default `0066`); access follows POSIX permissions and process-manager abilities.
