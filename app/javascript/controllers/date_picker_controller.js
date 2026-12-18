import { Controller } from "@hotwired/stimulus"

const MONTH_NAMES = [
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"
]
const WEEKDAYS = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

// Custom Apple-styled calendar popover attached to a native <input type="date">.
// Preserves the native input's value, label, and YYYY-MM-DD format for forms & tests.
//
// Optional limits (days before the limit are greyed out and can't be picked, and you can't page
// back past the limit's month):
//   data-date-picker-min-today-value="true"     no dates before today (the visitor's own today)
//   data-date-picker-after-value="<selector>"   no dates before the date in that other input,
//                                               e.g. an end date that can't precede its start.
//                                               If that date moves past this one, this one clears.
export default class extends Controller {
  static targets = ["input", "display", "popover", "monthLabel", "grid"]
  static values = { minToday: Boolean, after: String }

  connect() {
    this.isOpen = false
    const initial = this.parseDate(this.inputTarget.value) || this.minDate() || this.today()
    this.viewYear = initial.getFullYear()
    this.viewMonth = initial.getMonth()

    this.boundEnforceMin = this.enforceMin.bind(this)
    this.afterInput = this.afterValue ? document.querySelector(this.afterValue) : null
    if (this.afterInput) this.afterInput.addEventListener("change", this.boundEnforceMin)

    this.boundOutsideClick = this.handleOutsideClick.bind(this)
    this.boundKeyDown = this.handleKeyDown.bind(this)
    this.boundOtherOpened = this.handleOtherOpened.bind(this)

    document.addEventListener("click", this.boundOutsideClick)
    document.addEventListener("keydown", this.boundKeyDown)
    window.addEventListener("date-picker:opened", this.boundOtherOpened)

    this.ensurePopover()
    this.syncDisplay()
  }

  disconnect() {
    document.removeEventListener("click", this.boundOutsideClick)
    document.removeEventListener("keydown", this.boundKeyDown)
    window.removeEventListener("date-picker:opened", this.boundOtherOpened)
    if (this.afterInput) this.afterInput.removeEventListener("change", this.boundEnforceMin)
  }

  // The earliest pickable day, or null when there's no limit.
  minDate() {
    let min = this.minTodayValue ? this.today() : null
    const after = this.parseDate(this.afterInput?.value)
    if (after && (!min || after > min)) min = after
    return min
  }

  minIso() {
    const min = this.minDate()
    return min ? this.formatIso(min.getFullYear(), min.getMonth(), min.getDate()) : null
  }

  // The other date moved past this one (e.g. start now after end): clear this one.
  enforceMin() {
    const min = this.minIso()
    if (min && this.inputTarget.value && this.inputTarget.value < min) {
      this.setValue("")
    } else if (this.isOpen) {
      this.renderCalendar()
    }
  }

  setValue(iso) {
    this.inputTarget.value = iso
    this.syncDisplay()
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  toggle(event) {
    event.preventDefault()
    event.stopPropagation()
    if (this.isOpen) {
      this.close()
    } else {
      this.open()
    }
  }

  openFromInput(event) {
    event.preventDefault()
    event.stopPropagation()
    if (!this.isOpen) this.open()
  }

  open() {
    window.dispatchEvent(new CustomEvent("date-picker:opened", { detail: { source: this } }))
    // Open on the chosen date, else the first pickable month (e.g. the start date's month).
    const min = this.minDate()
    let current = this.parseDate(this.inputTarget.value)
    if (!current || (min && current < min)) current = min || this.today()
    this.viewYear = current.getFullYear()
    this.viewMonth = current.getMonth()
    this.renderCalendar()
    this.isOpen = true
    this.element.classList.add("is-open")
    if (this.hasDisplayTarget) this.displayTarget.setAttribute("aria-expanded", "true")
  }

  close() {
    this.isOpen = false
    this.element.classList.remove("is-open")
    if (this.hasDisplayTarget) this.displayTarget.setAttribute("aria-expanded", "false")
  }

  prevMonth(event) {
    event.preventDefault()
    event.stopPropagation()
    if (this.atMinMonth()) return
    this.viewMonth -= 1
    if (this.viewMonth < 0) {
      this.viewMonth = 11
      this.viewYear -= 1
    }
    this.renderCalendar()
  }

  nextMonth(event) {
    event.preventDefault()
    event.stopPropagation()
    this.viewMonth += 1
    if (this.viewMonth > 11) {
      this.viewMonth = 0
      this.viewYear += 1
    }
    this.renderCalendar()
  }

  selectDate(event) {
    event.preventDefault()
    event.stopPropagation()
    const iso = event.currentTarget.dataset.iso
    const min = this.minIso()
    if (!iso || (min && iso < min)) return

    this.setValue(iso)
    this.close()
  }

  selectToday(event) {
    event.preventDefault()
    event.stopPropagation()
    const t = this.today()
    const iso = this.formatIso(t.getFullYear(), t.getMonth(), t.getDate())
    const min = this.minIso()
    if (min && iso < min) return

    this.setValue(iso)
    this.close()
  }

  clearDate(event) {
    event.preventDefault()
    event.stopPropagation()
    this.setValue("")
    this.close()
  }

  syncDisplay() {
    if (!this.hasDisplayTarget) return

    const date = this.parseDate(this.inputTarget.value)
    if (date) {
      const m = String(date.getMonth() + 1).padStart(2, "0")
      const d = String(date.getDate()).padStart(2, "0")
      this.displayTarget.textContent = `${m}/${d}/${date.getFullYear()}`
      this.displayTarget.classList.add("is-filled")
    } else {
      this.displayTarget.textContent = this.displayTarget.dataset.placeholder || "mm/dd/yyyy"
      this.displayTarget.classList.remove("is-filled")
    }
  }

  ensurePopover() {
    if (this.hasPopoverTarget) return

    const popover = document.createElement("div")
    popover.className = "hig-calendar"
    popover.setAttribute("role", "dialog")
    popover.setAttribute("aria-label", "Choose date")
    popover.dataset.datePickerTarget = "popover"
    popover.innerHTML = `
      <div class="hig-calendar__head">
        <button type="button" class="hig-calendar__nav" aria-label="Previous month" data-date-picker-prev data-action="click->date-picker#prevMonth">
          <svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 3.5 5.5 8 10 12.5"/></svg>
        </button>
        <span class="hig-calendar__month" data-date-picker-target="monthLabel"></span>
        <button type="button" class="hig-calendar__nav" aria-label="Next month" data-action="click->date-picker#nextMonth">
          <svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 3.5 10.5 8 6 12.5"/></svg>
        </button>
      </div>
      <div class="hig-calendar__weekdays">${WEEKDAYS.map((d) => `<span>${d}</span>`).join("")}</div>
      <div class="hig-calendar__grid" data-date-picker-target="grid"></div>
      <div class="hig-calendar__foot">
        <button type="button" class="hig-calendar__action" data-action="click->date-picker#clearDate">Clear</button>
        <button type="button" class="hig-calendar__action hig-calendar__action--primary" data-date-picker-today data-action="click->date-picker#selectToday">Today</button>
      </div>
    `
    this.element.appendChild(popover)
  }

  renderCalendar() {
    this.ensurePopover()
    this.monthLabelTarget.textContent = `${MONTH_NAMES[this.viewMonth]} ${this.viewYear}`

    const selectedIso = this.inputTarget.value
    const t = this.today()
    const todayIso = this.formatIso(t.getFullYear(), t.getMonth(), t.getDate())
    this.renderMinIso = this.minIso()
    const prev = this.popoverTarget.querySelector("[data-date-picker-prev]")
    if (prev) prev.disabled = this.atMinMonth()
    const todayBtn = this.popoverTarget.querySelector("[data-date-picker-today]")
    if (todayBtn) todayBtn.disabled = Boolean(this.renderMinIso && todayIso < this.renderMinIso)

    const firstDay = new Date(this.viewYear, this.viewMonth, 1).getDay()
    const daysInMonth = new Date(this.viewYear, this.viewMonth + 1, 0).getDate()
    const daysInPrev = new Date(this.viewYear, this.viewMonth, 0).getDate()

    const cells = []

    for (let i = firstDay - 1; i >= 0; i -= 1) {
      const day = daysInPrev - i
      const prevDate = new Date(this.viewYear, this.viewMonth - 1, day)
      const iso = this.formatIso(prevDate.getFullYear(), prevDate.getMonth(), prevDate.getDate())
      cells.push(this.dayButton(day, iso, { outside: true, selected: iso === selectedIso, today: iso === todayIso }))
    }

    for (let day = 1; day <= daysInMonth; day += 1) {
      const iso = this.formatIso(this.viewYear, this.viewMonth, day)
      cells.push(this.dayButton(day, iso, { outside: false, selected: iso === selectedIso, today: iso === todayIso }))
    }

    const remaining = (7 - (cells.length % 7)) % 7
    for (let day = 1; day <= remaining; day += 1) {
      const nextDate = new Date(this.viewYear, this.viewMonth + 1, day)
      const iso = this.formatIso(nextDate.getFullYear(), nextDate.getMonth(), nextDate.getDate())
      cells.push(this.dayButton(day, iso, { outside: true, selected: iso === selectedIso, today: iso === todayIso }))
    }

    this.gridTarget.innerHTML = cells.join("")
  }

  dayButton(day, iso, { outside, selected, today }) {
    const classes = ["hig-calendar__day"]
    if (outside) classes.push("is-outside")
    if (today) classes.push("is-today")
    if (selected) classes.push("is-selected")
    const disabled = Boolean(this.renderMinIso && iso < this.renderMinIso)
    return `<button type="button" class="${classes.join(" ")}" data-iso="${iso}" data-action="click->date-picker#selectDate" aria-pressed="${selected}"${disabled ? " disabled" : ""}>${day}</button>`
  }

  // True when the month on screen holds the earliest pickable day, so there's nothing to go back to.
  atMinMonth() {
    const min = this.minDate()
    if (!min) return false
    return this.viewYear < min.getFullYear() ||
      (this.viewYear === min.getFullYear() && this.viewMonth <= min.getMonth())
  }

  handleOutsideClick(event) {
    if (this.isOpen && !this.element.contains(event.target)) {
      this.close()
    }
  }

  handleKeyDown(event) {
    if (event.key === "Escape" && this.isOpen) {
      this.close()
      ;(this.hasDisplayTarget ? this.displayTarget : this.inputTarget).focus()
    }
  }

  handleOtherOpened(event) {
    if (event.detail && event.detail.source !== this && this.isOpen) {
      this.close()
    }
  }

  parseDate(value) {
    if (!value || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return null
    const [y, m, d] = value.split("-").map(Number)
    const date = new Date(y, m - 1, d)
    return Number.isNaN(date.getTime()) ? null : date
  }

  today() {
    const now = new Date()
    return new Date(now.getFullYear(), now.getMonth(), now.getDate())
  }

  formatIso(year, monthIndex, day) {
    const m = String(monthIndex + 1).padStart(2, "0")
    const d = String(day).padStart(2, "0")
    return `${year}-${m}-${d}`
  }
}
