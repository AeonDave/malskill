# APK Crypto Patterns

Common cryptographic secret patterns in Android CTF challenges and how to extract and decrypt them.

---

## Contents

- [Trace the complete key dataflow](#trace-the-complete-key-dataflow)
- [Pattern 1 — AES with hardcoded SecretKeySpec](#pattern-1--aes-with-hardcoded-secretkeyspec-most-common)
- [Pattern 2 — Base64-encoded string](#pattern-2--base64-encoded-string-trivial)
- [Pattern 3 — XOR with hardcoded key](#pattern-3--xor-with-hardcoded-key)
- [Pattern 4 — RSA with hardcoded private key](#pattern-4--rsa-with-hardcoded-private-key-in-assets)
- [Pattern 5 — Android Keystore / Tee-backed keys](#pattern-5--android-keystore--tee-backed-keys)
- [Quick crypto identification from DEX strings](#quick-crypto-identification-from-dex-strings)

## Trace the complete key dataflow

Follow source literal/response field → hex/Base64 decode → hash/substring/concat → repeat/pad/truncate → charset encoding → cipher mode, IV, and feedback width. Keep text and bytes distinct, record intermediate lengths/prefixes, and validate each layer independently. Never replace the application's key builder with generic zero-padding or hashing.

## Pattern 1 — AES with hardcoded SecretKeySpec (most common)

**Indicators in jadx/strings:**
- `SecretKeySpec` class reference in DEX strings
- `Cipher.getInstance("AES/ECB/PKCS5Padding")` or `"AES/CBC/PKCS7Padding"`
- A short string literal (8–32 chars) passed directly to SecretKeySpec constructor
- Encrypted byte array or Base64 string in the same class

**Extraction:**
```bash
# From unzipped APK:
strings classes.dex | grep -E "^[A-Za-z0-9!@#$%^&*]{8,32}$" | head -20
# or from jadx output:
grep -r "SecretKeySpec\|\"AES" jadx_out/ -A3 | head -40
```

**AES with PKCS padding (ECB or CBC).** Use the mode and padding selected by the app. In the example, `key`, `iv` (CBC only) and `ciphertext` are already decoded bytes. Preserve the plaintext bytes until the consuming parser establishes their format. [PKCS padding rules](https://www.rfc-editor.org/rfc/rfc5652#section-6.3)

```python
from Crypto.Cipher import AES
from Crypto.Util.Padding import unpad

if mode == "ECB":
    cipher = AES.new(key, AES.MODE_ECB)
elif mode == "CBC":
    cipher = AES.new(key, AES.MODE_CBC, iv=iv)
else:
    raise ValueError(f"Unexpected mode for this example: {mode}")
plaintext = unpad(cipher.decrypt(ciphertext), AES.block_size)  # rejects malformed PKCS#7
```

Check the result against an independently known plaintext/ciphertext pair or bytes produced by the application's decoder for the same input. A wrong key can round-trip its own output. Valid padding alone cannot establish that the key or the recovered value is correct.

**Java AES/CFB/NoPadding:** confirm the provider's feedback width. PyCryptodome defaults CFB to 8 bits; use `segment_size=128` only when the Java/Android provider resolves the transformation to full-block CFB (`CFB8` maps to 8). Preserve the exact 16-byte IV and ciphertext length and skip unpadding. If Java repeats an input until 32 characters, truncates to 32, then UTF-8 encodes it, reproduce that exact sequence.

```python
from Crypto.Cipher import AES

def decrypt_java_cfb(seed: str, iv: bytes, ciphertext: bytes, *, segment_size: int) -> bytes:
    """This example assumes a nonempty ASCII seed (one Java char per byte)."""
    if not seed or not seed.isascii():
        raise ValueError("Check the app's UTF-16 slicing and byte encoding for this seed")
    key = (seed * ((32 + len(seed) - 1) // len(seed)))[:32].encode("utf-8")
    return AES.new(key, AES.MODE_CFB, iv=iv, segment_size=segment_size).decrypt(ciphertext)

# Use segment_size=128 only after confirming full-block CFB in the Java provider.
pt = decrypt_java_cfb(recovered_seed, recovered_iv, recovered_ciphertext, segment_size=128)
```

## Pattern 2 — Base64-encoded string (trivial)

```bash
strings classes.dex | grep -E "^[A-Za-z0-9+/]{20,}={0,2}$" | while read b; do
  echo "$b" | base64 -d 2>/dev/null | grep -a "flag{"
done
```

---

## Pattern 3 — XOR with hardcoded key

```python
key = b'<xor_key>'
ct  = bytes.fromhex('<hex_ciphertext>')
pt  = bytes(c ^ key[i % len(key)] for i, c in enumerate(ct))
print(pt)
```

---

## Pattern 4 — RSA with hardcoded private key in assets

```bash
find apk_out/assets/ -name "*.pem" -o -name "*.key" -o -name "private*"
# Decrypt with openssl or Python cryptography library
```

---

## Pattern 5 — Android Keystore / Tee-backed keys

For an Android Keystore key, report the alias and the operation it serves. An alias in the APK does not contain key bytes. Claim hardware backing only with evidence for that specific key, such as a `KeyInfo` security level of `TRUSTED_ENVIRONMENT` or `STRONGBOX`. Interpret a `doFinal` result using the operation selected at `Cipher.init`: encryption returns ciphertext, decryption returns plaintext. [Android Keystore](https://developer.android.com/privacy-and-security/keystore)

---

## Quick crypto identification from DEX strings

```bash
# Run these on classes.dex after unzip
strings classes.dex | grep -E "AES|DES|RSA|SHA|HMAC|Cipher|KeySpec|encrypt|decrypt" | sort -u | head -20
strings classes.dex | grep -E "^[A-Za-z0-9+/]{16,}={0,2}$" | sort -u | head -10
```
