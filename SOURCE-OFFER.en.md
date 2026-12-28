# Corresponding Source Notice (AGPL-3.0)

> Language / 语言: **English** | [简体中文](SOURCE-OFFER.md)

SKYOFFICE is a modified version of ONLYOFFICE Desktop Editors 10.0.0. Under the requirements of the GNU Affero General Public License v3.0 (AGPLv3), when distributing SKYOFFICE binaries, you must provide recipients with the complete **Corresponding Source**, or make a written commitment to provide it, including:

1. The complete upstream source code and build scripts/configuration actually used to produce that binary;
2. All modified and newly added files of SKYOFFICE (including self-written runtime scripts, UI code, themes, and icons);
3. Installation/build instructions (including third-party components subject to the AGPL, such as the AI Tools plugin).

## Contents Provided in This Repository

- `patches/`: **A complete mirror of all modified upstream files** (not just diffs), plus three `nested/*.patch` diffs. Public main currently has 63 upstream-modified mirror files: desktop-apps 41, desktop-sdk 4, sdkjs 4, web-apps 14. Among them, `desktop-sdk`'s `cefwrapper/client_app.h` (the CEF debugging-exit gate) is new on repository main and **is not in the published 1.0.2 source archive** (which keeps the count of 62 it was released with). In addition, `patches/extra-tools/` contains self-written local tools service source/test mirrors (`extra_tools_server.py`, `extra_tools.py`, `test_extra_tools_auth.py`, `test_extra_tools_host.py`) that are not upstream modifications; see `patches/UPSTREAM.md` for details.
- Self-written runtime scripts and resources: `app\DesktopEditors\extra-tools\*.py`, `*.ps1`, `launch.cmd`, as well as `editors\web-apps\apps\api\documents\oo_extras.js`, `oo_extra_ui.js`, the self-built plugin `{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}`, etc.; both the bundled source archive and `patches/` include these self-written files. The public repository's `patches\extra-tools\` provides auditable mirrors of `extra_tools_server.py`, `extra_tools.py`, `test_extra_tools_auth.py`, and `test_extra_tools_host.py`. The runtime random-token files `api-token.txt` and `oo_extra_token.js` are deployment credentials, **not source code, and must never enter version control or a source archive**.
- Bundled Python and its third-party packages: distributed under their respective upstream licenses, with license texts in `licenses/python/`; their source code can be obtained from the corresponding versions on upstream PyPI / GitHub, and they are not derivative works of ONLYOFFICE under the AGPL.
- Build/packaging/installation and maintenance scripts: `tools\stage_runtime.ps1`, `tools\release.ps1`, `tools\verify_release.ps1`, `tools\verify_installer.ps1`, `tools\bootstrap_innosetup.ps1`, `tools\collect_diag.ps1`, `installer\SKYOFFICE.iss`, and `installer\ChineseSimplified.isl`; the source archive also includes `DEVELOPMENT.md`, its English edition `DEVELOPMENT.en.md`, `BUILD-MANIFEST.json`, and the newly added runtime self-written `runtime-extras\`. The new `tools\set_extra_tools_token.ps1` helper on public repository main (runtime-token provisioning), `tools\enable_crash_dumps.ps1` (optional WER crash-dump diagnostics), and `tools\test_devtools_gate.py` (self-written regression test for the compile-time CEF debugging-entry gate) are not yet in the previously published 1.0.2 source archive; the next rebuild will include them automatically under the `tools\*.ps1`/`tools\*.py` rules.

## Obtaining the Upstream Source Code

| Component | Repository | Recorded Upstream Commit |
| --- | --- | --- |
| sdkjs | https://github.com/ONLYOFFICE/sdkjs | `9d21388` |
| build_tools | https://github.com/ONLYOFFICE/build_tools | `5a1f4bf` |
| core | https://github.com/ONLYOFFICE/core | `ed63e94d` |
| desktop-apps | https://github.com/ONLYOFFICE/desktop-apps | `332c190` |
| desktop-sdk | https://github.com/ONLYOFFICE/desktop-sdk | `ae6cf2a` |
| web-apps | No separate repository commit record (modified from the official 10.0.0 build output tree) | See `patches/UPSTREAM.md` |

The complete upstream source code can be obtained from the public repositories above at the corresponding commits; the official ONLYOFFICE build process is described in its build_tools documentation. SKYOFFICE's desktop DLL/EXE files were compiled in the original development environment following the upstream build process, with the modified source files authoritatively recorded in `patches/`.

## Compliance Items That Must Be Completed Before Official Release

Currently, this repository and `SKYOFFICE-1.0.2-source.zip` **contain only a mirror of the modified files, self-written scripts, packaging/installation scripts, and documentation; they do not contain the complete ONLYOFFICE upstream source tree**. Merely attaching this source package on the release page **is not, on its own, sufficient to satisfy AGPLv3's requirement for complete Corresponding Source**. Before making an official public distribution, choose one of the following approaches and verify that it is properly in place:

- Provide a complete Corresponding Source archive in the same release channel (for example: check out the upstream repositories at the recorded commits, then overlay the `patches/` mirror and self-written scripts; or directly archive the complete source from the original development build environment), including the source of the AGPL-covered AI Tools/AI Agent plugins (which may be taken from the corresponding source/build materials in the official addon package);
- Or provide a written source offer directed at non-commercial users in accordance with Section 6 of AGPLv3, and ensure the offer can be fulfilled within the compliance period;
- For the directly modified `web-apps` build output, retain a modifiable form of the Corresponding Source; since it comes from the official release build tree, obtain the build source for the corresponding version from ONLYOFFICE officially and overlay the modifications, avoiding providing only minified/obfuscated output.

In addition, Section 13 of the AGPL requires that, when a modified version is provided as a service over a network, remote users be given a means to obtain the source code (SKYOFFICE is currently a local desktop application and does not provide network services; this should be re-evaluated if online services are added in the future). **The terms regarding trademark authorization, code signing, WPS COM invocation, and redistribution of third-party plugins** should also be verified by the publisher before public release; this document does not constitute legal advice.

## Written Offer Template (Use Only If You Decide to Use the Offer Approach)

> The Corresponding Source for SKYOFFICE 1.0.2 is available from [release page / source archive URL]; if it is inaccessible, please submit a request via [contact channel], and we will provide a machine-readable copy of the complete Corresponding Source within a reasonable period in accordance with Section 6 of AGPLv3, charging no more than the cost of performing the source distribution.

Until the URL/contact channel has been finalized, do not remove the notice in this section or publicly claim that all AGPL obligations have been fulfilled.
