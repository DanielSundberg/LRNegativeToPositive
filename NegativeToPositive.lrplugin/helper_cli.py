#!/usr/bin/env python3
"""Dispatch Lightroom requests to the bundled preview and sampling helpers."""
import sys


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in {"render", "estimate", "pick"}:
        raise SystemExit("Usage: NegativeToPositiveHelper {render|estimate|pick} ...")

    operation = sys.argv[1]
    original_args = sys.argv[2:]
    sys.argv = [operation + ".py", *original_args]
    error_path = sys.argv[2] + ".error" if len(sys.argv) >= 3 else None
    try:
        if error_path:
            with open(error_path, "w", encoding="utf-8") as output:
                output.write("Helper started; operation=%s; arguments=%r" %
                             (operation, original_args))
        # Keep imports inside the reporting block. A missing/broken bundled
        # dependency must still leave Lightroom an actionable error message.
        if operation == "estimate":
            import negative_base_orange_sampler
            run = negative_base_orange_sampler.main
        elif operation == "pick":
            import negative_base_picker
            run = negative_base_picker.main
        else:
            import negative_preview_renderer
            run = negative_preview_renderer.main
        run()
        if error_path:
            try:
                import os
                os.remove(error_path)
            except OSError:
                pass
    except (Exception, SystemExit) as error:
        # Windowed PyInstaller builds have no console, so preserve a useful
        # diagnostic beside the requested result file for Lightroom to show.
        if error_path:
            try:
                with open(error_path, "w", encoding="utf-8") as output:
                    import traceback
                    output.write(str(error) or error.__class__.__name__)
                    output.write("\n\n")
                    output.write(traceback.format_exc())
            except OSError:
                pass
        raise


if __name__ == "__main__":
    main()
