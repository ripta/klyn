# svg-layers.html

Klyn `svg-layers.html` displays a layered SVG and lets you show or hide each
layer.

## How It Works

Open a file with the button, or drop it anywhere on the page. The file is read
in the browser. Nothing is uploaded.

To load a file over HTTP, use the `?from=URL` query parameter:

```
/svg-layers.html?from=https://example.com/layered.svg
```

The other server must allow cross-origin requests.

## Layers

The panel lists the topmost layer first.

- The checkbox shows or hides a layer.
- **Only** hides everything else. Click it again to go back.
- **Show all** and **Hide all** apply to every layer.

SVG has no layer element, so the page works out what counts as one:

- Each drawn element directly under the root is a layer. This is usually a `<g>`.
- If the root holds a single wrapper group, the page looks inside it.
- Inkscape sublayers are listed under their parent.

Layers the file hides start out unchecked.

Each layer shows what it draws. That is an image format, such as PNG, for
embedded bitmaps, or "vector" for shapes and text.

## Limits

The SVG runs in a sandboxed frame. Its scripts do not run, and it cannot load
anything from the network. Images must be embedded in the file as `data:` URLs.
