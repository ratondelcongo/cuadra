# Releasing

```sh
git tag v1.2.3
git push origin v1.2.3
```

The [Release workflow](../.github/workflows/release.yml) runs CI, builds a universal app and publishes a GitHub release with a DMG, its SHA-256 checksum and generated notes. A tag with a suffix, such as `v1.2.3-beta.1`, is published as a pre-release.

To rehearse without publishing, run the workflow by hand from the Actions tab: the DMG is left as an artifact of the run.

## Signing and notarization

Until these secrets exist, releases are signed ad hoc and marked as pre-releases. Gatekeeper blocks them, and users have to allow them in System Settings > Privacy & Security.

They need a paid [Apple Developer Program](https://developer.apple.com/programs/) membership. Add them in Settings > Secrets and variables > Actions:

| Secret | Contents |
|---|---|
| `DEVELOPER_ID_P12` | *Developer ID Application* certificate with its private key, exported as `.p12` and encoded with `base64 -i cert.p12` |
| `DEVELOPER_ID_P12_PASSWORD` | Password of the `.p12` |
| `NOTARY_KEY` | Contents of the App Store Connect API key (`.p8`) |
| `NOTARY_KEY_ID` | Key ID |
| `NOTARY_ISSUER_ID` | Issuer ID |

All five are needed. If only some are set, the release fails instead of publishing something half signed.

## Locally

```sh
VERSION=1.2.3 ./scripts/package-release.sh   # dist/Cuadra-1.2.3.dmg
```

Set `SIGN_IDENTITY`, `NOTARY_KEY_PATH`, `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID` to sign and notarize.
