# Negative to Positive — Lightroom Classic plugin (prototype)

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
  opens. The estimate can be rerun with its button. Orange objects or warm
  highlights may affect it; use the eyedropper to sample a visible film border
  when available.
- Provides an in-dialog **Apply conversion to preview** button to apply curves and refresh
  an approximate JPEG preview while tuning. This preview does not edit catalog
  photos; the dialog's final Apply action commits the curves, while Cancel
  discards the preview.
- Includes an Exposure slider (-5 to +5 stops); moving right brightens the
  converted image and refreshes the preview after adjustment. On final Apply,
  it offsets each selected photo's current Exposure setting.
- Includes a Temperature slider (-100 to +100) to cool or warm the converted
  preview and apply a relative white-balance adjustment to selected photos.
- Includes Whites and Blacks sliders (-100 to +100) for setting the converted
  image's highlight and shadow endpoints.
- Provides None, Natural Portrait, Warm Consumer, Vivid Color, Faded Vintage,
  Classic B&W, Sepia, Cross Process (E-6), Kodachrome, Polaroid Instant, and
  Blue-Green Glow looks with a 0-100% Strength control, initially set to 50%.
  None is the default style. Styles are starting-point adjustments layered after
  base conversion; the preview is approximate. Classic B&W always produces
  monochrome and uses Strength for added contrast. Sepia applies a warm split
  tone to monochrome; Strength controls tint intensity. Cross Process (E-6)
  gives a softer, pastel result with a light orange cast. Kodachrome emphasizes
  warm color and contrast; Polaroid Instant uses muted color, soft contrast,
  lifted blacks, and gentle tinting. Blue-Green Glow adds teal shadows, green
  highlights, and a soft highlight bloom in the preview.
- Supports batch application to selected photos from the same film/scan setup.

## Important limitations

This is an early prototype, not a finished automatic film-conversion engine.
The automatic base RGB estimate is heuristic and may select orange scene content
instead of the film mask. The included Python helper can estimate values from a
rendered preview; inspect the result and use the eyedropper to sample the film
edge when available.

It currently applies a simple channel-wise inversion and base normalization.
It does **not** yet model film stock, scanner/camera spectral response, density
curves, or scene-specific color correction. Expect to adjust white balance,
Exposure, Contrast, Blacks/Whites, and color in Develop. Different film stocks
and capture setups will need different base values.

The Lightroom Classic SDK's Develop setting write API is experimental and
availability/behavior can vary by Lightroom version. Test on copies/virtual
copies first. This prototype does not reset or overwrite unrelated Develop
adjustments; it changes only the point-curve settings.

## Install

1. Unzip the package.
2. In Lightroom Classic open **File > Plug-in Manager**.
3. Click **Add**, select the `NegativeToPositive.lrplugin` folder, and finish.
4. In Library, select one or more negative scans.
5. Choose **Library > Plug-in Extras > Convert Color Negative to Positive...**
6. Enter RGB film-base values and apply.

## Estimate the film base

Use the included `negative_base_analyzer.py` on a JPEG export that includes the
clear film edge. It samples a narrow border band and reports median RGB values.

The optional border analyzer requires Python 3 and Pillow. The dialog eyedropper
also requires Python 3, Pillow, and Tkinter, with `python` available to
Lightroom Classic.

```bash
python -m pip install Pillow
python negative_base_analyzer.py "scan-with-film-edge.jpg"
```

The RGB values are measured from the JPEG's rendered sRGB pixels, so use a
neutral, unedited export if possible. Avoid including the image itself or
border text/holders in the sampled band.

## Reversing the conversion

The plugin only replaces the point curves. To undo, use Lightroom's Undo
immediately after applying, or reset the Point Curve in Develop. If you have
made other curve edits afterward, restore your previous curve/preset rather
than resetting all Develop settings.
