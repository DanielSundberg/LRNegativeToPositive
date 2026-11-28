# Repository Guidelines

## Project Structure & Module Organization

This repository contains a small Lightroom Classic plug-in prototype and a Python helper:

- `NegativeToPositive.lrplugin/Info.lua` declares the plug-in metadata and Library menu entry.
- `NegativeToPositive.lrplugin/ConvertNegative.lua` implements the Lightroom conversion dialog and point-curve updates.
- `NegativeToPositive.lrplugin/negative_base_picker.py` opens the rendered preview in a separate window for pixel sampling.
- `NegativeToPositive.lrplugin/negative_preview_renderer.py` renders a converted JPEG preview without editing catalog photos.
- `NegativeToPositive.lrplugin/README.md` documents installation, usage, and limitations.
- `negative_base_analyzer.py` estimates film-base RGB values from scan borders.

There is no separate test or asset directory. Keep plug-in files inside the `.lrplugin` package and keep standalone analysis utilities at the repository root unless the project grows enough to justify a package structure.

## Build, Test, and Development Commands

There is no build system or automated test suite. Install the `.lrplugin` folder through Lightroom Classic's Plug-in Manager and exercise the menu action on virtual copies or other disposable test images.

The border analyzer requires Python 3 and Pillow. The dialog eyedropper also requires Python 3, Pillow, and Tkinter, with `python` available to Lightroom:

```bash
python -m pip install Pillow
python negative_base_analyzer.py "scan-with-film-edge.jpg"
```

Optional sampling controls are `--band` and `--exclude-corners`; run `python negative_base_analyzer.py --help` for details. After Lua changes, reload the plug-in in Plug-in Manager and verify behavior in Lightroom, including that the eyedropper returns the clicked preview pixel to the RGB fields.

## Coding Style & Naming Conventions

Follow the existing lightweight style: four spaces for Python indentation, descriptive `snake_case` names in Python, and readable Lua identifiers with consistent indentation. Keep the helper's command-line interface and its printed RGB format aligned with the README. Avoid adding dependencies unless the workflow requires them, and document any new setup steps.

## Testing Guidelines

No test framework or coverage target is configured. For analyzer changes, manually try a scan with a visible clear-film border and check edge cases such as insufficient sampled pixels and invalid `--band` values. For plug-in changes, confirm that selected photos receive the intended point curves and that unrelated Develop settings remain intact. Use copies or virtual copies for Lightroom checks.

## Commit & Pull Request Guidelines

Never create Git commits in this repository. The available history contains only an initial commit, so it does not establish a message convention. Pull requests should explain the user-visible change, list manual validation performed, link a related issue when applicable, and include screenshots for Lightroom dialog or workflow changes.

## Security & Configuration

Do not commit scans, Lightroom catalogs, credentials, or machine-specific paths. Treat analyzer input as local user data and keep sample images out of the repository unless explicitly cleared for sharing.
