import { Controller } from "@hotwired/stimulus"

// Reusable accessible tabs / segmented control controller.
// Server HTML keeps panels rendered so non-JS tests see all content;
// in browsers, connect() activates the default tab cleanly.
export default class extends Controller {
  static targets = ["tab", "panel"]
  static values = { default: String }

  connect() {
    const initial = this.defaultValue || this.tabTargets[0]?.dataset.tabName
    if (initial) this.activate(initial)
  }

  select(event) {
    event.preventDefault()
    const name = event.currentTarget.dataset.tabName
    if (name) this.activate(name)
  }

  activate(name) {
    this.tabTargets.forEach((tab) => {
      const active = tab.dataset.tabName === name
      tab.classList.toggle("is-active", active)
      tab.setAttribute("aria-selected", active ? "true" : "false")
    })

    this.panelTargets.forEach((panel) => {
      const match = name === "all" || panel.dataset.tabPanel === name
      panel.hidden = !match
    })
  }
}
