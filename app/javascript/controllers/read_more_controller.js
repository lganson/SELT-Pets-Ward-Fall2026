import { Controller } from "@hotwired/stimulus"

// Instagram-style "See more": clamps long text to a few lines (CSS .is-clamped) and shows a toggle
// only when the text actually overflows. Expanding animates the height, so whatever sits below
// (and the panel around it) moves down smoothly with it. Without JS the full text just shows.
export default class extends Controller {
  static targets = ["content", "toggle"]

  connect() {
    this.expanded = false
    this.contentTarget.classList.add("is-clamped")
    this.check = this.check.bind(this)
    requestAnimationFrame(this.check)
    // Web fonts can change line breaks after first paint.
    if (document.fonts?.ready) document.fonts.ready.then(this.check)
    window.addEventListener("resize", this.check)
  }

  disconnect() {
    window.removeEventListener("resize", this.check)
  }

  // Shows the toggle only while there's hidden text (or the text is expanded).
  check() {
    if (this.expanded) return
    const overflowing = this.contentTarget.scrollHeight > this.contentTarget.clientHeight + 1
    this.toggleTarget.hidden = !overflowing
  }

  toggle(event) {
    event.preventDefault()
    const content = this.contentTarget
    const from = content.getBoundingClientRect().height

    this.expanded = !this.expanded
    content.classList.toggle("is-clamped", !this.expanded)
    const to = content.getBoundingClientRect().height

    this.toggleTarget.textContent = this.expanded ? "See less" : "See more"
    this.toggleTarget.setAttribute("aria-expanded", String(this.expanded))

    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return
    content.animate(
      [{ height: `${from}px`, overflow: "hidden" }, { height: `${to}px`, overflow: "hidden" }],
      { duration: 260, easing: "cubic-bezier(0.25, 1, 0.5, 1)" }
    )
  }
}
