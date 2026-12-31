# 0007. Validate and release with GitHub Actions

Status: Proposed · 2026-12-31

## Context

Every change should be checked the same way, and a release should not depend on one person's Mac. The repository is private, where macOS runners cost more than Linux ones. There is no Developer ID certificate yet.

## Decision

- **CI** runs on pull requests and on `main`: formatting, tests, an app build, and checks on scripts and workflows. Only what needs macOS runs on macOS.
- **Release** runs when a `v1.2.3` tag is pushed. It runs CI first, then builds a universal app, signs it, notarizes it and publishes a DMG with its checksum. The tag is the only source of the version.
- Without signing secrets, the release is still built, but marked as a pre-release and described as not notarized.
- The steps live in `scripts/`, so they can be run locally. Workflows only call them.
- Actions come from GitHub only and are pinned by commit; Dependabot proposes updates.
- Only the job that publishes can write to the repository, and it does not see the signing secrets.

## Alternatives

- **Fastlane:** useful for the App Store; here it would add Ruby to replace three Apple commands.
- **Xcode Cloud:** needs a paid developer account from day one and an Xcode project.
- **Releasing from `main` automatically:** publishes versions nobody decided to publish.

## Consequences

- Gatekeeper blocks releases that are not notarized until the user allows them by hand, and macOS asks for Accessibility again after each update.
- CI cannot test the real gesture, which needs Accessibility permission. `LiveGestureTests` has to be run by hand.
- CodeQL is left out: on private repositories it needs a paid GitHub plan.
