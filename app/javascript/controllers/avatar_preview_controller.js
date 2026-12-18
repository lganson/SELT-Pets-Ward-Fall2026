import { Controller } from "@hotwired/stimulus"

// Live client-side preview when selecting a new profile photo on Edit Profile.
export default class extends Controller {
  static targets = ["input", "image", "initials", "filename", "removeCheckbox"]

  preview() {
    const file = this.inputTarget.files?.[0]
    if (!file) return

    if (this.hasFilenameTarget) {
      this.filenameTarget.textContent = file.name
    }

    if (this.hasRemoveCheckboxTarget) {
      this.removeCheckboxTarget.checked = false
    }

    if (!file.type.startsWith("image/")) return

    if (this.objectUrl) URL.revokeObjectURL(this.objectUrl)
    this.objectUrl = URL.createObjectURL(file)

    if (this.hasImageTarget) {
      this.imageTarget.src = this.objectUrl
      this.imageTarget.hidden = false
    }
    if (this.hasInitialsTarget) {
      this.initialsTarget.hidden = true
    }
  }

  disconnect() {
    if (this.objectUrl) {
      URL.revokeObjectURL(this.objectUrl)
      this.objectUrl = null
    }
  }
}
