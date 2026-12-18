import { Controller } from "@hotwired/stimulus"

const STORAGE_KEY = "petsward-theme"

// Simple Apple-styled Light / Dark appearance switch on /account Preferences.
export default class extends Controller {
  static targets = ["button", "status"]

  connect() {
    this.syncState(this.effectiveTheme())
  }

  disconnect() {}

  toggle() {
    const next = this.effectiveTheme() === "dark" ? "light" : "dark"

    document.documentElement.dataset.theme = next
    try {
      window.localStorage.setItem(STORAGE_KEY, next)
    } catch (_error) {
      // Ignore storage failures in restricted browsing modes
    }

    this.syncState(next)
  }

  savedTheme() {
    try {
      const saved = window.localStorage.getItem(STORAGE_KEY)
      if (saved === "light" || saved === "dark") return saved
    } catch (_error) {
      // Ignore storage errors
    }
    return null
  }

  effectiveTheme() {
    return this.savedTheme() || "light"
  }

  syncState(theme) {
    const isDark = theme === "dark"
    this.buttonTarget.setAttribute("aria-checked", isDark ? "true" : "false")
    this.buttonTarget.setAttribute("aria-label", isDark ? "Dark mode on, switch to light mode" : "Light mode on, switch to dark mode")

    if (this.hasStatusTarget) {
      this.statusTarget.textContent = isDark ? "Dark mode" : "Light mode"
    }

    const meta = document.querySelector('meta[name="theme-color"]')
    if (meta) {
      meta.setAttribute("content", isDark ? "#141311" : "#FBF8F3")
    }
  }
}
