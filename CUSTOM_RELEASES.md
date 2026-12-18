# Custom releases and updates

Notchscape publishes source and signed update archives at
`Notchscape/Notchscape-app`.

Starting with 2.9.16 the app checks this Sparkle feed after activation:

`https://notchscape.github.io/updates/appcast.xml`

Update archives are signed with a dedicated Sparkle EdDSA key stored in the
local macOS Keychain under the account `boringNotch-custom`. The private key is
not committed to GitHub. `SUPublicEDKey` in `Notchscape/Info.plist` contains
only the matching public key.

For each future release:

1. Increase `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` for both the app
   and XPC helper targets.
2. Build the Release configuration with the same Apple signing identity.
3. Set `NOTCHSCAPE_BUILD_VARIANT=public` for the distribution package. Run `.github/scripts/package_notchscape_release.sh` with the signed
   `Notchscape.app`, the previous trusted app, and a new staging directory.
   It produces `Notchscape.zip` containing **Notchscape.app**, verifies the
   actual bundle/executable names, preserves signing trust, and rejects an old
   product hidden inside a newly named ZIP.
4. Build the manual installer from that same signed app with
   `Configuration/dmg/create_dmg.sh candidate.app staging/Notchscape.dmg Notchscape`.
   Use Python 3.12 and the hash-pinned dependencies in
   `Configuration/dmg/requirements.txt`. Mount the finished image, confirm the
   Applications shortcut targets `/Applications`, and rerun the bundle identity
   and code signature checks against the mounted app.
5. Run Sparkle's `generate_appcast` with `--account boringNotch-custom` and a
   download URL for the matching GitHub release tag.
6. With separate publication approval, publish the exact reviewed release
   from the organization bot, including its matching source, Mac installer,
   signed update ZIP and Windows companion. Verify anonymous downloads.
7. Publish the reviewed feed in the website repository only after the download
   is reachable. Check the signature against an installed, trusted release.
8. For the transition, append the bridge to the existing feed only after the
   new URL is live and verified. Keep all previous entries, repositories and
   download bytes available. Verify a real upgrade, relaunch and HUD as
   described in the [release checks](docs/HUD_RELEASE_CHECKS.md).

Never upload development-only Face Unlock components. A private draft does
not authorize publication or changing the active feed.
