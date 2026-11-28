# Negative to Positive — Lightroom Classic plugin

A non-destructive Lightroom Classic plug-in prototype for converting scanned
**color negatives with an orange mask** into positive images using editable
Develop point curves. It does not create TIFF/PSD files or modify the original.

## What this prototype does

- Appears in **Library > Plug-in Extras > Convert Color Negative to Positive...**
- Applies editable RGB point curves to selected photos.
- Uses the measured RGB value of the clear film edge/base to normalize the
  inversion per channel.
- Lets you sample a pixel from the rendered preview in a separate eyedropper
  window. Sampling does not change the photo.
- Can estimate the RGB base by searching the full preview for bright, less
  saturated orange pixels and averaging the strongest candidates when the dialog
  opens. 
-Required a Python installation with Python executable in path

## Important limitations

This is an early prototype, not a finished automatic film-conversion engine.
The automatic base RGB estimate is heuristic and may select orange scene content
instead of the film mask. The included Python helper can estimate values from a
rendered preview; inspect the result and use the eyedropper to sample the film
edge when available.

## Download release


## Install

1. Install Python from official sources, http://www.python.org
2. Add Pillow library to Python

```bash
python -m pip install Pillow
```

3. Unzip the downloaded package
4. In Lightroom Classic open **File > Plug-in Manager**.
5. Click **Add**, select the `NegativeToPositive.lrplugin` folder, and finish.
6. In Library, select a negative scans.
7. Optionally create a virtual copy to work on
8. Choose **Library > Plug-in Extras > Convert Color Negative to Positive...**
9. Click Apply to save the conversion to the photo in Lightroom

## Important information



## Reversing the conversion

The plugin only replaces the point curves. To undo, use Lightroom's Undo
immediately after applying, or reset the Point Curve in Develop. If you have
made other curve edits afterward, restore your previous curve/preset rather
than resetting all Develop settings.
