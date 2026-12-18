import { Controller } from "@hotwired/stimulus"

// Checkbox-based service selector with an "Other" custom input.
// Syncs selected values into the underlying caretaker_profile[services_offered] input.
export default class extends Controller {
  static targets = ["field", "option", "otherToggle", "otherWrap", "otherInput"]

  connect() {
    this.hydrateFromField()
    this.sync()
  }

  hydrateFromField() {
    if (!this.hasFieldTarget) return

    const existing = this.fieldTarget.value
      .split(/[,;]/)
      .map((item) => item.trim())
      .filter(Boolean)

    if (existing.length === 0) return

    const optionMap = new Map()
    this.optionTargets.forEach((cb) => {
      optionMap.set(cb.value.toLowerCase(), cb)
    })

    const customItems = []
    existing.forEach((item) => {
      const lower = item.toLowerCase()
      const exact = optionMap.get(lower)
      if (exact) {
        exact.checked = true
      } else {
        // Soft match standard prefixes like "House sitting" -> "Sitting", "Dog walking" -> "Walking"
        let matched = false
        for (const [key, cb] of optionMap.entries()) {
          if (lower.includes(key)) {
            cb.checked = true
            matched = true
            break
          }
        }
        if (!matched) customItems.push(item)
      }
    })

    if (customItems.length > 0 && this.hasOtherToggleTarget && this.hasOtherInputTarget) {
      this.otherToggleTarget.checked = true
      this.otherInputTarget.value = customItems.join(", ")
    }
  }

  toggleOther() {
    const show = this.hasOtherToggleTarget && this.otherToggleTarget.checked
    if (this.hasOtherWrapTarget) {
      this.otherWrapTarget.hidden = !show
    }
    if (show && this.hasOtherInputTarget) {
      this.otherInputTarget.focus()
    }
    this.sync()
  }

  sync() {
    const chosen = this.optionTargets
      .filter((cb) => cb.checked)
      .map((cb) => cb.value)

    const otherActive = this.hasOtherToggleTarget && this.otherToggleTarget.checked
    if (this.hasOtherWrapTarget) {
      this.otherWrapTarget.hidden = !otherActive
    }

    if (otherActive && this.hasOtherInputTarget) {
      const custom = this.otherInputTarget.value.trim()
      if (custom.length > 0) chosen.push(custom)
    }

    if (this.hasFieldTarget) {
      this.fieldTarget.value = chosen.join(", ")
    }
  }
}
