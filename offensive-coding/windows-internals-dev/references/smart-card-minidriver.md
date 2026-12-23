# Smart Card Minidriver — Card in Place

Load when a smart card is in a reader on the target and the private key must not or cannot be exported: read the public card files, take the PIN, and sign or decrypt through the card minidriver as the user who owns the card session. Structures and flags: [cardmod.h](https://github.com/microsoft/win32metadata/blob/main/generation/WinSDK/AdditionalHeaders/cpdk/cardmod.h); entry-point contracts: [Smart Card Minidriver Specification v7.07](https://download.microsoft.com/download/3/3/2/332fd70b-f04d-470a-a135-040350b9563f/sc-minidriver_specs_v7.07.docx).

## What a card in place gives a standard user

- The private key never leaves the card. The user's own processes sign and decrypt with it for TLS client authentication, VPN, SSH or PKINIT without exporting anything; code running in the same position gets the same operations.
- Enumeration needs no privilege: `SCardEstablishContext(SCARD_SCOPE_USER, ...)` then `SCardListReaders`. Neither API documents a privilege and the `SCardListReaders` return table has no access-denied value.
- The Microsoft Smart Card KSP is `%SystemRoot%\System32\scksp.dll` ("Microsoft Smart Card Key Storage Provider"); it loads the card's minidriver and drives it through the `CARD_DATA` function pointers.

## Card file system (readable without the PIN)

Access condition E(R) is Everyone-read; the specification prescribes it for every file below and a minidriver that virtualises the file system must reproduce it. `pfnCardReadFile` returns the whole file.

| Path | Content |
|---|---|
| `<root>\cardid` | Card identifier |
| `<root>\cardcf` | Cache file |
| `<root>\cardapps` | Application directory: `mscp` is index 0 |
| `mscp\cmapfile` | Array of `CONTAINER_MAP_RECORD` — `WCHAR wszGuid[40]`, `BYTE bFlags`, `BYTE bReserved`, `WORD wSigKeySizeBits`, `WORD wKeyExchangeKeySizeBits`; maps container GUID to index |
| `mscp\kscNN` | Signature certificate of container `NN` |
| `mscp\kxcNN` | Key-exchange certificate of container `NN` |
| `mscp\msroots` | Enterprise trusted roots (PKCS #7 certificate store) |

A container's certificates and keys share that index. `bContainerIndex` in `CARD_SIGNING_INFO` is that index; a nonexistent one makes `CardSignData` return `SCARD_E_NO_KEY_CONTAINER`.

## Entry points

- `CardReadFile` (`CARD_DATA.pfnCardReadFile`): reads the entire file at the given path into the caller's buffer.
- `CardAuthenticateEx` (`pfnCardAuthenticateEx`): PIN verification; the PIN arrives in `pbPinData`, also when `CARD_PIN_SILENT_CONTEXT` is set.
- `CardSignData` (`pfnCardSignData`): signs a block of unpadded data — padding happens on the card or through the `pfnCspPadData` callback. Every minidriver must support it.

## Signing: `CARD_SIGNING_INFO`

- Key selection is `bContainerIndex` (BYTE) plus `dwKeySpec`; the structure has no key-identifier member.
- Padding: set `CARD_PADDING_INFO_PRESENT` (0x40000000) in `dwSigningFlags` (version 2 of the structure); `pPaddingInfo` then points to the type named by `dwPaddingType` — `CARD_PADDING_PKCS1` → `BCRYPT_PKCS1_PADDING_INFO`, `CARD_PADDING_PSS` → `BCRYPT_PSS_PADDING_INFO`. Without the flag the structure is the basic version and no padding parameters are passed.
- OAEP is not a signing mode: `CARD_PADDING_OAEP` (0x8) belongs to `CARD_RSA_DECRYPT_INFO` in `CardRSADecrypt`, where `pPaddingInfo` is a `BCRYPT_OAEP_PADDING_INFO`.

## Offensive mechanics

- PIN capture: hook `CardAuthenticateEx` in the minidriver loaded by the process that owns the card session (browser, VPN client, SSH agent) and log `pbPinData`; the hook leaves the session authenticated, so that process keeps using the card.
- Signature relay: with the PIN, or from inside a process holding the unlocked session, call `CardSignData` on attacker-chosen data and relay the returned signature to the service that demanded it.
- Shown end to end on OpenVPN TLS client authentication only. Active Directory (PKINIT) and SSH were named as targets, not shown.
