---
name: release-launch
description: "MOBILE APP PROJECTS ONLY (android-dev, kmp-mobile). Prepare, verify, and hand off Android or iOS release artifacts without leaking signing secrets or bypassing quality gates. Use for APK/AAB, simulator/TestFlight/App Store builds, release signing, version/package/SDK audits, artifact verification, size/privacy audits, store guidance, and reusable launch checklists. Content-web projects have no store: their deploy, rollback, and pre-launch discipline lives in portal-auth."
---

# Release Launch

Prepare a reproducible release artifact from a clean, reviewed project state. Keep store publication human-gated and credentials local.

Select one platform/artifact target before acting, then read its reference:

- Android `apk` or `aab`: `references/android-play.md`
- iOS `simulator`, `testflight`, or `appstore`: `references/ios-app-store.md`

## One Launcher, explicit target

Launcher is one universal release role. Platform and artifact are build inputs, not separate roles or duplicated workflows.

The canonical protocol target is:

```text
init <project> launcher <platform> [artifact]
```

Where a project provides a launcher wrapper, expose the equivalent interface:

```text
launcher build --platform android --artifact apk|aab
launcher build --platform ios --artifact simulator|testflight|appstore
```

A project may use Gradle and Xcode commands underneath; the wrapper selects and verifies those native tasks. It does not make the toolchains identical. Android builds use the Android/Java toolchain. Native iOS build, archive, signing, and export require macOS with Xcode; a cloud macOS runner is valid.

For a multiplatform app, preserve one product codebase: shared behavior in the common source set, thin platform adapters/wrappers, and platform-specific packaging/signing only. Do not fork features merely to produce a platform artifact.

If the init command omits the target, infer it only from one unambiguous user-requested artifact. Otherwise ask for the platform/artifact before building. Defaults, when the platform alone is explicit, are `aab` for Android release preparation and `simulator` for unsigned iOS feasibility checks; never silently treat a simulator build as TestFlight/App Store readiness.

## Authority and boundaries

- Own release readiness, release-only configuration, signing integration, build execution, artifact verification, launch records, and store handoff instructions.
- Do not alter product behavior, tests, architecture, or guards. Route product/test defects to SRTL through the project workflow.
- Make only narrow release-build corrections whose effect is confined to packaging, signing, dependency compatibility, version metadata, or release tooling. Re-run all gates after a correction.
- Never upload, publish, start a rollout, invite testers, change store policy answers, or rotate/revoke keys without explicit user authorization for that exact action.
- Never print, echo, log, commit, or request passwords in chat. Never commit keystores or credential properties.
- Treat an ignored directory as untracked, not encrypted. Keep secrets outside the repository.

## Every app tells people about a newer version

Owner ruling (2026-12-24), for every app and both platforms: when the store has a newer version, the app shows a message, and a tap
starts the update. Check it **before the first store release**. A version without the message can never tell anybody, so the people
who have it stay on it.

- It is an offer. It can be closed, comes back later (48 hours in WhatDate and Sri JGRST) or for an even newer version, and blocks
  nothing. A forced update would be a separate owner decision.
- It has its own place on the main screen and covers nothing. Onboarding, sign-in, an editor with unsaved input and a ringing alarm
  never show it.
- It shows only a version that this phone can have now. No network, an app that is not in the store yet, a version in review, a
  staged rollout that has not reached the phone, or an OS that is too old: no message and no error.
- It asks the phone's own store about once a day and sends nothing about the person. The privacy policy says that it asks.
- A build that the store did not install (USB, CI) never asks. An app variant without network access leaves the message out.
- Its words are in every language of the app and fit at the largest text.

The platform reference has the how-to under "Update message". Working code: `srijgrst` (JGRST-034, shared Kotlin with one adapter per
store) and `whatdate` (WD-884, WD-1288, WD-1293).

A missing message is a product gap: route it to SRTL, do not add it during a launch. Do not hand over the first store release
without it unless the owner says so.

## Launch workflow

### 1. Establish live state

1. Resolve the canonical project path from `Agent-role.md`.
2. Verify `.symphony-root`.
3. Pass the Repository Sync or Direct-Remote Gate before reading project state.
4. Read project `MEMORY.md`, `SKILL.md`, release documentation, active tickets, route, and launch checklist.
5. Record the exact branch and commit intended for release.

Stop on dirtiness, divergence, stale work, open CANNOT state, or an unexplained unreviewed change.

### 2. Audit release identity

Verify from effective build output—not assumptions:

- selected platform and artifact target;
- application/package/bundle identifier;
- version code/build number and version name;
- minimum and target SDK/platform versions;
- real release task/scheme and output path;
- release channel and intended audience;
- current commit suitability, including required review markers and test state.

Do not silently bump versions. Ask when the intended release version is not already authorized.

### 3. Verify quality gates

Run the project-prescribed release checks in the cheapest valid order:

1. targeted configuration/task discovery;
2. project regression suite;
3. release lint/static analysis;
4. release compilation/package task;
5. host/device phases where available.

Report `HOST_SKIPPED` precisely. It is never PASS or certification.

Run commands expected to exceed ten seconds in the background per `global-skill`.

### 4. Configure signing securely

If no permanent upload/distribution key exists, stop and guide the user through interactive creation. The user enters secrets directly in their terminal or secret manager.

Signing configuration must read from one of:

- environment variables;
- an ignored local properties file; or
- an approved external secret manager.

Environment variables take precedence over local files. Fail release builds when required signing values are missing; never fall back to debug or unsigned output.

Verify all credential files are ignored and absent from `git status`, `git ls-files`, build logs, and committed history before proceeding.

### 5. Build and verify the artifact

Build the real release target. Then verify and record:

- exact absolute artifact path and byte size;
- SHA-256 digest;
- package/bundle identifier;
- version code/build number and version name;
- target SDK/platform;
- signing status;
- signing certificate SHA-256 fingerprint;
- source branch and commit;
- tests/lint/build results and host-skipped phases.

A build command returning zero is necessary but insufficient. Inspect the artifact or generated release manifest and verify the signature independently.

### 6. Audit size and bundled data

When size is questioned, inspect the artifact rather than guessing:

- group compressed size by bytecode, native libraries, resources, assets, and metadata;
- list the largest entries;
- search for bundled databases, recordings, archives, seed data, or user-derived files;
- distinguish bundle upload size from device-specific download size;
- identify safe optimization opportunities without weakening functionality or guards.

Never claim that an artifact contains no user data until its entries and packaged assets have been inspected.

### 7. Hand off to the store

Before any external action, tell the user exactly what remains human-controlled. Follow the selected platform reference. For Play internal testing:

1. confirm Play App Signing state;
2. upload the verified AAB only after user authorization;
3. confirm package/version/certificate acceptance;
4. review warnings and release notes;
5. preview and confirm;
6. start rollout only after explicit user approval;
7. install through Play on a physical device and run the project smoke test.

Do not treat upload acceptance as runtime validation. For iOS/TestFlight/App Store handoff, follow `references/ios-app-store.md` and keep upload, tester-group changes, submission, and release human-gated.

## Launch checklist record

Maintain `<project>/LAUNCH_CHECKLIST.md` as the live, reusable evidence ledger. Keep secrets out. Use these states:

- `[ ]` not started;
- `[~]` in progress or awaiting human action;
- `[x]` verified with evidence;
- `[!]` blocked, with exact cause;
- `[S]` host/device skipped, with exact requirement.

Every mobile checklist has the line **Update message**: `[~]` while only tests have shown it, `[x]` once a phone has shown it with
two versions from the real store.

For each completed line include the date, commit, command/result or artifact fact. Record reusable lessons under `## Lessons for future launches`; keep project-specific values in the project checklist, not this shared skill.

## Completion

A prepared release ends with a clean/current repository and this concise handoff:

```text
PREPARED: <channel> <package> <version/build>
ARTIFACT: <absolute path>
SHA256: <digest>
SIGNER_SHA256: <fingerprint>
SOURCE: <branch> <commit>
VERIFIED: <tests/lint/build>
SKIPPED: <host/device phases, if any>
NEXT: <single human-controlled action>
```

Never mark `PUBLISHED` from a prepared artifact. Publication requires observed store acceptance and explicit user authorization.
