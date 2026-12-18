import { Controller } from "@hotwired/stimulus"

// Welcoming photo upload dropzone with drag-and-drop and instant preview.
export default class extends Controller {
  static targets = ["input", "zone", "empty", "previewWrap", "previewImg", "filename"]

  connect() {
    this.objectUrl = null
  }

  disconnect() {
    this.revokeObjectUrl()
  }

  browse(event) {
    if (event.target === this.inputTarget) return
    event.preventDefault()
    this.inputTarget.click()
  }

  onSelect() {
    const file = this.inputTarget.files?.[0]
    if (!file) {
      this.resetPreview()
      return
    }
    this.showPreview(file)
  }

  dragOver(event) {
    event.preventDefault()
    if (this.hasZoneTarget) this.zoneTarget.classList.add("is-dragging")
  }

  dragLeave() {
    if (this.hasZoneTarget) this.zoneTarget.classList.remove("is-dragging")
  }

  drop(event) {
    event.preventDefault()
    if (this.hasZoneTarget) this.zoneTarget.classList.remove("is-dragging")
    const files = event.dataTransfer?.files
    if (!files || files.length === 0) return

    const dt = new DataTransfer()
    dt.items.add(files[0])
    this.inputTarget.files = dt.files
    this.showPreview(files[0])
  }

  clear(event) {
    event.preventDefault()
    event.stopPropagation()
    this.inputTarget.value = ""
    this.resetPreview()
  }

  showPreview(file) {
    this.revokeObjectUrl()
    if (this.hasFilenameTarget) {
      this.filenameTarget.textContent = file.name
    }
    if (this.hasPreviewImgTarget && file.type.startsWith("image/")) {
      this.objectUrl = URL.createObjectURL(file)
      this.previewImgTarget.src = this.objectUrl
      this.previewImgTarget.hidden = false
    }
    if (this.hasEmptyTarget) this.emptyTarget.hidden = true
    if (this.hasPreviewWrapTarget) this.previewWrapTarget.hidden = false
  }

  resetPreview() {
    this.revokeObjectUrl()
    if (this.hasPreviewImgTarget) {
      this.previewImgTarget.removeAttribute("src")
      this.previewImgTarget.hidden = true
    }
    if (this.hasFilenameTarget) this.filenameTarget.textContent = ""
    if (this.hasEmptyTarget) this.emptyTarget.hidden = false
    if (this.hasPreviewWrapTarget) this.previewWrapTarget.hidden = true
  }

  revokeObjectUrl() {
    if (this.objectUrl) {
      URL.revokeObjectURL(this.objectUrl)
      this.objectUrl = null
    }
  }
}
