import { Controller } from "@hotwired/stimulus"

// UI-only controller for scroll-triggered section reveals on the landing page.
// Respects prefers-reduced-motion.
export default class extends Controller {
  static targets = ["reveal"]

  connect() {
    this.reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.setupRevealObserver()
  }

  disconnect() {
    if (this.observer) this.observer.disconnect()
  }

  setupRevealObserver() {
    if (this.reducedMotion || !("IntersectionObserver" in window)) {
      this.revealTargets.forEach((el) => el.classList.add("is-visible"))
      return
    }

    this.observer = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible")
            this.observer.unobserve(entry.target)
          }
        })
      },
      { threshold: 0.12, rootMargin: "0px 0px -32px 0px" }
    )

    this.revealTargets.forEach((el) => this.observer.observe(el))
  }
}
