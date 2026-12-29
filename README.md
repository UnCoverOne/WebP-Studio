# WebP Studio 6.0

A fully redesigned **Qt Quick / QML** Windows image converter, powered by **native libwebp 1.6.0**. No PowerShell or external encoder process is launched.

## Features

- Responsive frameless application shell with dark liquid-glass-inspired materials by default, alternative light theme, resizable inspector, consistent keyboard-accessible controls and a centralized theme.
- Drag-and-drop images or folders, modern Windows multi-file picker, thumbnails and removal controls.
- Pixel Perfect lossless encoding, near-lossless and lossy options; selectable compression effort.
- Exact transparent RGB preservation, lossless decode verification, skip larger output, collision-safe filenames.
- Background file discovery and batched queue insertion, bounded parallel conversion (up to two encodes; one for large images), cancellation between images, incremental batch statistics and persistent settings.
- Offline operation; native static libwebp linking and packaged Qt dependencies.

## Build

**Windows:** Qt 6.8.3 MSVC 2022 x64 with Qt Shader Tools, Visual Studio 2022 C++, CMake 3.24+.

```powershell
cmake -S . -B build -G "Visual Studio 17 2022" -A x64
cmake --build build --config Release
windeployqt --release --qmldir qml --dir dist build/Release/WebPStudio.exe
```

GitHub Actions builds the project and runs the native lossless RGBA verification test before uploading the application. It uploads a portable ZIP artifact at **Actions → Windows Qt build**. The first artifact may need testing on a Windows machine before a release is labelled stable.

Native `libwebp.lib` and `libwebpmux.lib` are taken from the user-supplied Google libwebp 1.6.0 Windows x64 distribution. These are statically linked; licensing details are in the upstream [WebP repository](https://github.com/webmproject/libwebp).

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
- `src/converter.cpp`: local image discovery and encoding. The native codec and pixel verification remain unchanged; background import and bounded workers keep UI operations responsive.

The inspector stacks below the queue on narrow windows. Ctrl+O opens files, Ctrl+Enter converts, and Ctrl+, toggles the inspector. Existing persisted appearance preferences are respected.
