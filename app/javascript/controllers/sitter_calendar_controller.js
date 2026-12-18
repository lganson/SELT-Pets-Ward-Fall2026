import { Controller } from "@hotwired/stimulus"

// Interactive day selector for the Sitter Schedule month/2-week grid calendar.
export default class extends Controller {
  static targets = ["dayCell", "dayPanel"]
  static values = { initialDate: String }

  connect() {
    const initial = this.initialDateValue || this.dayPanelTargets[0]?.dataset.date
    if (initial) this.showDate(initial)
  }

  selectDay(event) {
    const date = event.currentTarget.dataset.date
    if (date) this.showDate(date)
  }

  showDate(date) {
    this.dayCellTargets.forEach((cell) => {
      const selected = cell.dataset.date === date
      cell.classList.toggle("is-selected", selected)
      cell.setAttribute("aria-pressed", selected ? "true" : "false")
    })

    this.dayPanelTargets.forEach((panel) => {
      panel.hidden = panel.dataset.date !== date
    })
  }
}
