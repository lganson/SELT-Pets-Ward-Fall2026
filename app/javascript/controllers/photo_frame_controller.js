import { Controller } from "@hotwired/stimulus"

// Lays out a post's photos (1–3) uncropped, whatever their aspect ratios.
// Each tile gets its photo's own ratio as --ratio (used for flex-grow and
// aspect-ratio), and the gallery gets --ratio-sum, so every photo in the row
// shares one height and the row fills the column exactly. The CSS caps that
// height, so a portrait photo comes out as a tall, narrower image instead of
// a cropped banner.
//
// Without JavaScript, the tiles fall back to 4:3 with object-fit: contain:
// letterboxed, never cropped.
const FALLBACK_RATIO = 4 / 3
// Keeps one panorama from squeezing a portrait neighbour into a sliver. The
// image still shows in full (object-fit: contain), just with a little letterbox.
const MIN_RATIO = 0.5
const MAX_RATIO = 2.5
const REVEAL_TIMEOUT_MS = 1500

export default class extends Controller {
  static targets = ["image"]

  connect() {
    this.element.classList.add("is-measuring")
    // Don't hold the photos back forever if one is slow or never loads.
    this.revealTimer = setTimeout(() => this.reveal(), REVEAL_TIMEOUT_MS)
    this.measure()
  }

  disconnect() {
    clearTimeout(this.revealTimer)
  }

  measure() {
    let sum = 0
    let max = 0
    let allLoaded = true

    this.imageTargets.forEach((img) => {
      const loaded = img.complete && img.naturalWidth > 0 && img.naturalHeight > 0
      if (!img.complete) allLoaded = false

      const ratio = loaded ? this.clamp(img.naturalWidth / img.naturalHeight) : FALLBACK_RATIO
      const tile = img.closest(".post-gallery__tile") || img.parentElement
      tile.style.setProperty("--ratio", ratio.toFixed(4))
      sum += ratio
      max = Math.max(max, ratio)
    })

    this.element.style.setProperty("--ratio-sum", sum.toFixed(4))
    // Phones show several photos as a swipe strip at one shared height, set by the widest photo.
    this.element.style.setProperty("--ratio-max", max.toFixed(4))
    if (allLoaded) this.reveal()
  }

  reveal() {
    clearTimeout(this.revealTimer)
    this.element.classList.remove("is-measuring")
  }

  clamp(ratio) {
    return Math.min(MAX_RATIO, Math.max(MIN_RATIO, ratio))
  }
}
