# Negative to Positive — Lightroom Classic plugin

A non-destructive Lightroom Classic plug-in prototype for converting scanned
**color negatives with an orange mask** into positive images using editable
Develop point curves. It does not create TIFF/PSD files or modify the original.

![Description of image](Screenshot1.png)

## What this prototype does

- Appears in **Library > Plug-in Extras > Convert Color Negative to Positive...**
- Applies editable RGB point curves to selected photos.
- Lets you sample a pixel from the rendered preview in a separate eyedropper
  window. Sampling does not change the photo.
- Can estimate the RGB base by searching the full preview for bright, less
  saturated orange pixels and averaging the strongest candidates when the dialog
  opens. 

## Important limitations

This is an early prototype, not a finished automatic film-conversion engine.
The automatic base RGB estimate is heuristic and may select orange scene content
instead of the film mask. The included Python helper can estimate values from a
rendered preview; inspect the result and use the eyedropper to sample the film
edge when available.

## Download release

### 0.2 - Initial public release

Download the plugin package from the project's [Releases page](https://github.com/DanielSundberg/LRNegativeToPositive/releases).

* LRNegativeToPositive-Windows-x86_64.zip also contains a Python runtime. 
* If you already have Python installed you can download only the smaller plugin files. 
  * Python must be added to your path, easiest way to verify this is to try to execute python in a terminal.
  *Also Pillow is required to be added to your Python installation.


```bash
python -m pip install Pillow
```


## Install

1. Download and unzip the package matching your operating system and Mac processor, if applicable.
2. In Lightroom Classic open **File > Plug-in Manager**.
3. Click **Add**, select the `NegativeToPositive.lrplugin` folder, and finish.
4. In Library, select one or more negative scans.
5. Optionally create a virtual copy to work on.
6. Choose **Library > Plug-in Extras > Convert Color Negative to Positive...**
7. Click Apply to save the conversion to the photo in Lightroom.

## Important information

After you close the conversion dialog with **Apply**, the converted photo is
available in Lightroom's Develop module. Its Develop settings remain editable;
the conversion is stored as RGB point curves plus any chosen starting
adjustments and film style settings. You can use the Basic panel sliders and
the Tone Curve panel to refine the result.

The inversion curves change how tonal sliders affect the positive because
Lightroom applies those adjustments together with the curves. 
* In particular,Exposure may appear to work in the opposite direction, and Whites and Blacks
affect the opposite ends of the positive
* Whites tends to change the positive shadows, while Blacks tends to change its highlights. 
* Temperature adjusts the color balance
* Contrast, Saturation, and any style-related controls
remain available for further refinement. Slider response depends on the image
and curve

Make small moves and judge the result on the photo. The RGB curves
can also be edited directly in the Tone Curve panel; changing them changes the
negative inversion itself.


## Reversing the conversion

The plugin only replaces the point curves. To undo, use Lightroom's Undo
immediately after applying, or reset the Point Curve in Develop. If you have
made other curve edits afterward, restore your previous curve/preset rather
than resetting all Develop settings.


## Building a release package

Build on the target platform with Python 3.12 installed. The script creates a
platform-specific zip under `dist/`:

```bash
python -m pip install -r requirements-build.txt
python build_release.py
```

Supported build hosts are Windows x86_64 and macOS arm64 or x86_64. Build on
each target platform because PyInstaller does not cross-compile. The macOS
helper currently needs to be code-signed and notarized before broad public
distribution.

