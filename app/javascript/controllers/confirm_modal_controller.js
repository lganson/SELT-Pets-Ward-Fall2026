import { Controller } from "@hotwired/stimulus"

// Styled <dialog> confirmation modal that intercepts form submission in browsers
// while leaving standard HTML form submission intact for non-JS tests.
export default class extends Controller {
  static targets = ["dialog", "title", "message", "confirmBtn"]

  connect() {
    this.pendingForm = null
  }

  intercept(event) {
    const form = event.target
    if (form.dataset.confirmBypassed === "true") {
      delete form.dataset.confirmBypassed
      return
    }

    event.preventDefault()
    this.pendingForm = form

    if (this.hasTitleTarget) {
      this.titleTarget.textContent = form.dataset.confirmTitle || "Confirm action"
    }
    if (this.hasMessageTarget) {
      this.messageTarget.textContent = form.dataset.confirmMessage || "Are you sure you want to continue?"
    }
    if (this.hasConfirmBtnTarget) {
      this.confirmBtnTarget.textContent = form.dataset.confirmCta || "Confirm"
    }

    if (this.hasDialogTarget && !this.dialogTarget.open) {
      this.dialogTarget.showModal()
    }
  }

  confirm(event) {
    event.preventDefault()
    const form = this.pendingForm
    this.pendingForm = null
    this.close()

    if (form) {
      form.dataset.confirmBypassed = "true"
      form.requestSubmit()
    }
  }

  cancel(event) {
    if (event) event.preventDefault()
    this.pendingForm = null
    this.close()
  }

  backdropClick(event) {
    if (event.target === this.dialogTarget) {
      this.cancel()
    }
  }

  close() {
    if (this.hasDialogTarget && this.dialogTarget.open) {
      this.dialogTarget.close()
    }
  }
}
