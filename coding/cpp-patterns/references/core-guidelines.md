# C++ Core Guidelines for review

Cite the smallest rule that explains a concrete failure. State the affected lifetime or invariant and name the input, exception or interleaving that breaks it.

| Observation | Rule and decision |
|---|---|
| A constructor acquires two handles and the second can fail | [R.1](https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#rr-raii): wrap each acquisition before starting the next. Test failure after the first. |
| A function takes a smart pointer but never stores, copies or resets it | [R.30](https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#rr-smartptrparam): pass a reference or nullable pointer if only the object is needed. |
| A callback can outlive a local captured by reference | [F.53](https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#rf-value-capture): give the callback its own data or bound execution to the owner's lifetime. Copying a view does not copy its storage. |
| A lock spans a virtual call or callback | [CP.22](https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#rconc-unknown): capture the needed state under lock, call outside it, then revalidate before committing any dependent update. |
| A wait has no testable state transition | [CP.42](https://isocpp.github.io/CppCoreGuidelines/CppCoreGuidelines#rconc-wait): identify the predicate and test a notification that arrives before the waiter starts. |
