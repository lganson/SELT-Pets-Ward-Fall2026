import { Controller } from "@hotwired/stimulus"

// Smooth FLIP grid transitions when filtering or searching inside #browse_results:
// - Persisting cards glide smoothly to their new grid positions
// - Removed cards softly fade and scale out in place
// - Newly matched cards fade and lift in with a subtle stagger
export default class extends Controller {
  connect() {
    this.reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)")
    this.handleBeforeFrameRender = (event) => this.onBeforeFrameRender(event)
    this.element.addEventListener("turbo:before-frame-render", this.handleBeforeFrameRender)
  }

  disconnect() {
    this.element.removeEventListener("turbo:before-frame-render", this.handleBeforeFrameRender)
    this.clearGhostLayer()
  }

  onBeforeFrameRender(event) {
    const frame = event.target
    if (!frame || frame.id !== "browse_results") return
    if (this.reducedMotion?.matches) return

    const oldGrid = frame.querySelector(".browse-grid")
    const newFrame = event.detail?.newFrame
    if (!newFrame) return

    const newCardIds = new Set(
      Array.from(newFrame.querySelectorAll(".browse-card[id]")).map((el) => el.id)
    )

    // Snapshot positions of all existing cards relative to the wrapper
    const wrapperRect = this.element.getBoundingClientRect()
    const oldRects = new Map()
    const exitingGhosts = []

    if (oldGrid) {
      oldGrid.querySelectorAll(".browse-card[id]").forEach((card) => {
        const rect = card.getBoundingClientRect()
        oldRects.set(card.id, rect)

        if (!newCardIds.has(card.id)) {
          const clone = card.cloneNode(true)
          clone.removeAttribute("id")
          clone.setAttribute("aria-hidden", "true")
          clone.classList.add("browse-card--ghost")
          clone.style.position = "absolute"
          clone.style.top = `${rect.top - wrapperRect.top}px`
          clone.style.left = `${rect.left - wrapperRect.left}px`
          clone.style.width = `${rect.width}px`
          clone.style.height = `${rect.height}px`
          clone.style.margin = "0"
          clone.style.pointerEvents = "none"
          exitingGhosts.push(clone)
        }
      })
    }

    const defaultRender = event.detail.render
    event.detail.render = (currentElement, newElement) => {
      defaultRender(currentElement, newElement)
      this.playTransitions(currentElement, oldRects, exitingGhosts)
    }
  }

  playTransitions(frame, oldRects, exitingGhosts) {
    this.clearGhostLayer()

    // 1. Mount and fade/scale out exiting cards
    if (exitingGhosts.length > 0) {
      const layer = document.createElement("div")
      layer.className = "browse-ghost-layer"
      layer.setAttribute("aria-hidden", "true")
      exitingGhosts.forEach((ghost) => layer.appendChild(ghost))
      this.element.appendChild(layer)
      this.ghostLayer = layer

      const animations = exitingGhosts.map((ghost) =>
        ghost.animate(
          [
            { opacity: 1, transform: "scale(1)" },
            { opacity: 0, transform: "scale(0.93)" }
          ],
          {
            duration: 210,
            easing: "cubic-bezier(0.25, 1, 0.5, 1)",
            fill: "forwards"
          }
        ).finished.catch(() => {})
      )

      Promise.all(animations).then(() => {
        if (this.ghostLayer === layer) this.clearGhostLayer()
      })
    }

    // 2. FLIP persisting cards & fade-lift newly entering cards
    const newCards = Array.from(frame.querySelectorAll(".browse-card[id]"))
    let enterIndex = 0

    newCards.forEach((card) => {
      const prevRect = oldRects.get(card.id)
      if (prevRect) {
        const nextRect = card.getBoundingClientRect()
        const dx = prevRect.left - nextRect.left
        const dy = prevRect.top - nextRect.top
        if (Math.abs(dx) > 1 || Math.abs(dy) > 1) {
          card.animate(
            [
              { transform: `translate3d(${dx}px, ${dy}px, 0)` },
              { transform: "translate3d(0, 0, 0)" }
            ],
            {
              duration: 320,
              easing: "cubic-bezier(0.22, 1, 0.36, 1)"
            }
          )
        }
      } else {
        const delay = Math.min(enterIndex * 24, 144)
        enterIndex += 1
        card.animate(
          [
            { opacity: 0, transform: "translateY(10px) scale(0.97)" },
            { opacity: 1, transform: "translateY(0) scale(1)" }
          ],
          {
            duration: 280,
            delay,
            easing: "cubic-bezier(0.22, 1, 0.36, 1)",
            fill: "backwards"
          }
        )
      }
    })

    // 3. Soft fade-in when switching to empty state
    const emptyState = frame.querySelector(".browse-empty")
    if (emptyState) {
      emptyState.animate(
        [
          { opacity: 0, transform: "translateY(8px)" },
          { opacity: 1, transform: "translateY(0)" }
        ],
        {
          duration: 240,
          easing: "cubic-bezier(0.22, 1, 0.36, 1)"
        }
      )
    }
  }

  clearGhostLayer() {
    if (this.ghostLayer) {
      this.ghostLayer.remove()
      this.ghostLayer = null
    }
  }
}
