# Review a cryptographic conformance claim

When two implementations agree, trace where each gets its input encoding and expected output. Both may use the same wrapper or derive their fixtures from the same library. Choose an independently published vector for the exact algorithm and parameters, preferably one with an intermediate result that distinguishes the candidate explanations.

For HKDF-SHA-256, RFC 5869 test case 1 supplies the input octets, the pseudorandom key after Extract (PRK), and the final output (OKM). If the PRK differs, inspect the decoded salt, input keying material and Extract operation first. If the PRK matches and the OKM differs, compare the context bytes, requested length, Expand operation and output encoding. Treat the displayed hex as a representation of octets. [RFC 5869, Appendix A.1](https://www.rfc-editor.org/rfc/rfc5869.html#appendix-A.1)

A match establishes agreement on that vector. If the decision depends on whether the calling protocol binds the intended context, inspect the bytes its caller supplies as `info` and the protocol's definition of that context. A claim about a protocol security proof calls for reviewing its assumptions and model. [RFC 5869, §3.2](https://www.rfc-editor.org/rfc/rfc5869.html#section-3.2) · [mathskill's proof review](https://github.com/AeonDave/mathskill/blob/main/skills/cryptography/math-provable-security/SKILL.md)
