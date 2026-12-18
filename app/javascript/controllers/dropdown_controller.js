import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="dropdown"
// Provides hover grace period, mutual exclusion (closes other dropdowns on hover), and click-to-lock toggle.
export default class extends Controller {
  static targets = ["menu", "toggle"]

  connect() {
    this.closeTimer = null
    this.isLockedOpen = false
    this.boundHandleClickOutside = this.handleClickOutside.bind(this)
    this.boundHandleKeyDown = this.handleKeyDown.bind(this)
    this.boundHandleOtherOpened = this.handleOtherOpened.bind(this)

    document.addEventListener("click", this.boundHandleClickOutside)
    document.addEventListener("keydown", this.boundHandleKeyDown)
    window.addEventListener("dropdown:opened", this.boundHandleOtherOpened)
  }

  disconnect() {
    this.clearCloseTimer()
    document.removeEventListener("click", this.boundHandleClickOutside)
    document.removeEventListener("keydown", this.boundHandleKeyDown)
    window.removeEventListener("dropdown:opened", this.boundHandleOtherOpened)
  }

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()
    if (this.isLockedOpen) {
      this.isLockedOpen = false
      this.close()
    } else {
      this.isLockedOpen = true
      this.open()
    }
  }

  onMouseEnter() {
    this.clearCloseTimer()
    this.open()
  }

  onMouseLeave() {
    // If locked open by click, do not close on mouse leave
    if (this.isLockedOpen) return

    this.clearCloseTimer()
    // Grace period so moving cursor diagonally or down into menu doesn't drop hover
    this.closeTimer = setTimeout(() => {
      this.close()
    }, 280)
  }

  open() {
    this.clearCloseTimer()
    // Immediately close any other open dropdown across the nav bar
    window.dispatchEvent(new CustomEvent("dropdown:opened", { detail: { source: this } }))

    this.element.classList.add("is-open")
    if (this.hasToggleTarget) {
      this.toggleTarget.setAttribute("aria-expanded", "true")
    }
  }

  close() {
    this.clearCloseTimer()
    this.isLockedOpen = false
    this.element.classList.remove("is-open")
    if (this.hasToggleTarget) {
      this.toggleTarget.setAttribute("aria-expanded", "false")
    }
  }

  handleOtherOpened(event) {
    if (event.detail && event.detail.source !== this) {
      this.close()
    }
  }

  get isOpen() {
    return this.element.classList.contains("is-open")
  }

  clearCloseTimer() {
    if (this.closeTimer) {
      clearTimeout(this.closeTimer)
      this.closeTimer = null
    }
  }

  handleClickOutside(event) {
    if (!this.element.contains(event.target)) {
      this.close()
    }
  }

  handleKeyDown(event) {
    if (event.key === "Escape" && this.isOpen) {
      this.close()
      if (this.hasToggleTarget) {
        this.toggleTarget.focus()
      }
    }
  }
}
