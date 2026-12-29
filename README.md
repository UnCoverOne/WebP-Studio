# WebP Studio 6.0

A fully redesigned **Qt Quick / QML** Windows image converter, powered by **native libwebp 1.6.0**. No PowerShell or external encoder process is launched.

## Download for Windows

[**Windows x64 installer (.exe)**](https://github.com/UnCoverOne/WebP-Studio/releases/latest/download/WebPStudio-Setup-x64.exe) · [**Windows x64 portable (.zip)**](https://github.com/UnCoverOne/WebP-Studio/releases/latest/download/WebPStudio-Windows-x64.zip)

These links follow the newest successfully built main-branch release. Extract the entire portable ZIP before launching WebPStudio.exe. If the first release has not been published yet, see the [Windows build history](https://github.com/UnCoverOne/WebP-Studio/actions/workflows/windows.yml?query=branch%3Amain) or the [previous successful portable build](https://github.com/UnCoverOne/WebP-Studio/actions/runs/52532604424/artifacts/18149099315) (GitHub Actions artifacts may expire).

## Features

- Responsive frameless application shell with dark liquid-glass-inspired materials by default, alternative light theme, resizable inspector, consistent keyboard-accessible controls and a centralized theme.
- Drag-and-drop images or folders, modern Windows multi-file picker, thumbnails and removal controls.
- Lossless effort presets (Fast 2, Balanced 5 default, Optimized 7, Maximum 9), near-lossless and lossy encoding; custom compression effort.
- Exact transparent RGB preservation, independent lossless decode verification enabled by default (optional opt-out), skip larger output, collision-safe filenames.
- Background file discovery, memory-aware multicore scheduling, batched GUI updates, independent collision-safe writes, cancellation between images, incremental batch statistics and persistent settings.
- Offline operation; native static libwebp linking and packaged Qt dependencies.

## Build

**Windows:** Qt 6.8.3 MSVC 2022 x64 with Qt Shader Tools, Visual Studio 2022 C++, CMake 3.24+.

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
powershell -ExecutionPolicy Bypass -File packaging/deploy-windows.ps1
```

GitHub Actions builds the project and runs the native lossless RGBA verification test before uploading the application. It uploads a portable ZIP artifact at **Actions → Windows Qt build**. The workflow also produces a compressed per-user Windows installer. Windows builds should be tested before a release is labelled stable.

Native `libwebp.lib` is taken from the user-supplied Google libwebp 1.6.0 Windows x64 distribution. This is statically linked; licensing details are in the upstream [WebP repository](https://github.com/webmproject/libwebp).

**Note:** True optical background refraction is not yet implemented. The QML material system uses translucent gradients and a static rounded GPU specular shader. It does not continuously animate or render when idle. Lossless output preserves pixel values of decoded 8-bit sources, not original file bytes; JPEG cannot be made intrinsically lossless by converting it to WebP.

## Operational details

- A conversion of an existing JPEG to lossless WebP preserves the *decoded JPEG* pixels; it cannot reverse existing JPEG compression artifacts.
- Source files are never deleted or overwritten.
- No WebP output is emitted for a file whose output is equal or larger when *Skip larger results* is enabled.
- Transparency underneath fully transparent pixels is also checked with the exact RGB setting.
- Metadata/ICC/EXIF preservation and resize are not yet implemented and are **not claimed** as supported.
- Qt licensing requirements apply to distribution. Review LGPL or commercial terms and provide appropriate notices for distributed builds.

## Application shell and design system

- `qml/Theme.qml`: shared color, typography, spacing, shape and motion tokens.
- `qml/Main.qml`: adaptive layout, window resizing, dialog and shortcut routing.
- `qml/components/`: reusable glass controls, window chrome, queue, conversion inspector and status bar. Components consume the same theme and the feature panes receive the converter model through an explicit backend property.
- `src/converter.cpp`: local image discovery and encoding. The native libwebp codec is retained; the resource-aware scheduler, scanline background removal, direct output buffer and batched result delivery reduce avoidable work.

The inspector opens in a drawer on narrow or short windows. Ctrl+O opens files, Ctrl+Enter converts, and Ctrl+, opens application settings. Existing persisted appearance preferences are respected.

## Performance and distribution

Compression effort changes compression efficiency and time, not the decoded pixels of a lossless image. Balanced effort 5 is the default for new settings; an existing explicitly stored effort is preserved. Independent verification is enabled by default. Larger outputs that would be skipped are not decoded again. Turning verification off does not switch the encoder to lossy mode, but disables the independent pixel-equality check.

Performance profiles are independent of compression effort:
- **Eco:** up to two workers, conservative memory budget (20% of available memory, capped at 1 GiB).
- **Balanced:** reserve roughly one quarter of logical CPUs (at least one on multicore machines), up to 12 workers and 45% of available memory, capped at 4 GiB.
- **Maximum:** up to 24 workers or available logical CPUs and 65% of available memory, capped at 8 GiB.

Memory estimates account for dimensions, encoding mode/effort, verification and background removal. Admission checks available memory as workers finish; smaller images can proceed when a large image will not fit alongside them. One oversized job may run alone so the batch does not deadlock. Estimates and ceilings govern concurrency rather than strictly limiting process RAM; real codec allocations vary. libwebp internal threading is disabled for multi-worker batches. Cancellation stops new admissions; already-running images finish normally.

The lean Windows package uses app-local VC runtime DLLs when available, retains the supported input format plugins and Qt Quick Basic controls, and retains the QML dependencies selected by Qt while omitting developer tooling, translations and the legacy software OpenGL rasterizer. The regular D3D renderer remains available; users requiring the legacy rasterizer can dispatch the Windows build with the compatibility option or pass `-Compatibility` to the deployment script. For Qt Quick's separate CPU renderer, launch with `QT_QUICK_BACKEND=software` (glass shader highlights are unavailable in that mode). The portable ZIP and Inno Setup installer contain the same application runtime. Build logs display package sizes; actual performance and package savings are not guaranteed without measurements.


## Workspace overhaul

The unified workspace has sortable, filterable file queues, compact and comfortable lists, a thumbnail grid, multiselect (Ctrl and Shift), contextual operations, and a bounded-memory original/WebP comparison dialog. Conversion and global application settings are separate. The destination and conversion action are always visible in the bottom bar, and narrow or short windows use a temporary conversion drawer rather than vertically stacked panels.

Files track actual output paths and a conversion signature based on settings and source metadata. Convert all reuses a completed result only when this signature matches and the output still exists; Convert selected deliberately re-encodes the selected files using collision-safe new output names. Reading, processing, encoding, verifying and writing are reported by workers; pending files are marked Cancelled when a batch is stopped. Results include conversion, skip, error and cancellation counts and a throughput-based estimated time remaining after at least two completions. Comparisons are display previews with bounded decoder dimensions, not pixel-exact zoom tools.
