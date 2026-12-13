# RealWuhan — App Icon Prompt (direction v4: "Two Rivers, One Pin")

Complete restart of the icon concept. The pagoda/tower direction is retired:
two generated attempts drifted into generic "lantern/cake" shapes, and the
faithful-tower route keeps failing because the tower's identity lives in its
roof curvature, which simple geometry flattens.

New direction: **the confluence**. Wuhan exists because the Yangtze and the
Han river meet here, splitting the city into three towns. Two broad river
bands crossing at an angle, with one bright point at the junction — the city,
the "you are here". It is three shapes total, reads at 60 px, is unique to
Wuhan, and gives Liquid Glass clean overlapping planes to light up.

HIG rules encoded here (from developer.apple.com/design/HIG app-icons,
Oct 2026 revision): layered background + foreground; filled overlapping
shapes with varied opacity; crisp non-feathered edges; simple background;
illustration not photo; no text; never bake in shadows/glows — the system
applies Liquid Glass dynamically; design default + dark + tinted variants
with identical geometry; vector layers into Icon Composer; 1024×1024.

---

## Primary prompt (v4)

> Layered iOS app icon, 1024×1024, designed for Apple Icon Composer and
> Liquid Glass rendering.
>
> Background layer: solid deep ink-black field #0E0F11, opaque, full bleed.
> No gradient, no texture, no vignette.
>
> Foreground layer one: two broad, filled river bands crossing diagonally —
> a wide band running from lower-left to upper-right (the Yangtze), and a
> narrower band entering from the left middle and merging into it (the Han
> river). Both bands are soft slate blue-gray (#3E4A57 at 85% opacity), with
> crisp straight edges and slightly rounded ends. Where they overlap, the
> color lightens naturally through transparency.
>
> Foreground layer two: a single solid white circle (#FFFFFF) placed exactly
> at the confluence point of the two bands — small, bold, perfectly round,
> like a "you are here" dot on a map. It is the only pure-white element.
>
> Composition: minimal, centered, generous black margins on all sides (the
> mark cluster occupies about 55% of the canvas). Flat vector, sharp edges,
> no outlines, no shadows, no glow, no gradients inside the shapes, no text.
> The system supplies all lighting effects.

## Variants

**Dark appearance** — identical geometry; background pure black #000000; the
wide band at 70% opacity, the narrow band at 55%, the white dot unchanged.

**Tinted appearance** — identical geometry; background #1B1C1F; both bands in
one warm gray at two opacities (70% / 45%); the dot becomes the same gray at
full opacity.

**Alternate concept (if the confluence reads too abstract)** — the same two
bands, but the white dot is replaced by a white rounded-square "city block"
at the junction, reading as an island between two rivers.

## Negative prompt

> pagoda, tower, temple, lantern, buildings, skyline, text, letters, numbers,
> watermark, baked-in shadows, baked-in glow, halo, blur, bevels, emboss,
> gradients inside shapes, 3D render, photo, thin hairlines, more than three
> shapes, blue-purple neon, transparent background, pre-rounded corners

## Production pipeline

1. Generate at 1024×1024; pick the cleanest confluence.
2. Trace to two vector bands + one circle (SVG/PDF).
3. Import layers into Icon Composer: background solid #0E0F11; band layer;
   dot layer. Set opacities in Icon Composer, not in the artwork.
4. Export default / dark / tinted; verify at 60 px in the Icon Composer
   preview and on a device Home Screen.
