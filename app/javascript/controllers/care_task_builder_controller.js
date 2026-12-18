import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "emptyNotice",
    "taskList",
    "savedTasksSection",
    "savedTaskSelect",
    "newPetSelect",
    "petChips",
    "petChip",
    "newNameInput",
    "newTimesInput",
    "newDurationInput",
    "newNotesInput",
    "daysContainer"
  ]

  static values = {
    scope: { type: String, default: "post" },
    availableTasksUrl: String,
    addUrl: String
  }

  connect() {
    this.editFetchSeq = 0

    if (this.hasAvailableTasksUrlValue) {
      const selectedPetIds = this.getSelectedPetIds()
      this.syncEditTaskListVisibility(selectedPetIds)
      this.fetchAndUpdateEditModeOptions(selectedPetIds)
    } else {
      if (this.hasSavedTaskSelectTarget && !this.allSavedTaskOptions) {
        this.savedTaskPrompt = this.savedTaskSelectTarget.options[0] ? this.savedTaskSelectTarget.options[0].cloneNode(true) : null
        this.allSavedTaskOptions = Array.from(this.savedTaskSelectTarget.options).slice(1).map(opt => opt.cloneNode(true))
      }
      if (this.hasNewPetSelectTarget && !this.allNewPetOptions) {
        this.allNewPetOptions = Array.from(this.newPetSelectTarget.options).map(opt => opt.cloneNode(true))
      }
      this.handleBeforeCache = () => this.restoreAllNewModeOptions()
      document.addEventListener("turbo:before-cache", this.handleBeforeCache)
      this.updatePetSelection()
    }
    this.updateVisibility()
  }

  disconnect() {
    if (this.editFetchAbortController) {
      this.editFetchAbortController.abort()
      this.editFetchAbortController = null
    }
    if (this.handleBeforeCache) {
      document.removeEventListener("turbo:before-cache", this.handleBeforeCache)
      this.handleBeforeCache = null
    }
  }

  restoreAllNewModeOptions() {
    if (this.hasSavedTaskSelectTarget && this.allSavedTaskOptions) {
      const select = this.savedTaskSelectTarget
      const currentVal = select.value
      select.innerHTML = ""
      if (this.savedTaskPrompt) {
        select.appendChild(this.savedTaskPrompt.cloneNode(true))
      }
      this.allSavedTaskOptions.forEach(opt => select.appendChild(opt.cloneNode(true)))
      if (currentVal && Array.from(select.options).some(o => o.value === currentVal)) {
        select.value = currentVal
      }
    }

    if (this.hasNewPetSelectTarget && this.allNewPetOptions) {
      const petSelect = this.newPetSelectTarget
      const currentPetVal = petSelect.value
      petSelect.innerHTML = ""
      this.allNewPetOptions.forEach(opt => petSelect.appendChild(opt.cloneNode(true)))
      if (currentPetVal && Array.from(petSelect.options).some(o => o.value === currentPetVal)) {
        petSelect.value = currentPetVal
      }
    }
  }

  getSelectedPetIds() {
    const checkboxes = this.element.querySelectorAll('input[name="post[pet_ids][]"]:checked')
    return Array.from(checkboxes).map(cb => cb.value)
  }

  async updatePetSelection() {
    const scope = this.hasScopeValue ? this.scopeValue : "post"
    if (scope !== "post") return

    const selectedPetIds = this.getSelectedPetIds()

    if (this.hasAvailableTasksUrlValue) {
      this.syncEditTaskListVisibility(selectedPetIds)
      this.updateVisibility()
      await this.fetchAndUpdateEditModeOptions(selectedPetIds)
      return
    }

    if (this.hasTaskListTarget) {
      const items = this.taskListTarget.querySelectorAll("li")
      items.forEach(li => {
        const petId = li.dataset.petId
        if (petId && !selectedPetIds.includes(petId)) {
          li.remove()
        }
      })
    }

    this.updateVisibility()
    this.updateNewModeOptions(selectedPetIds)
  }

  syncEditTaskListVisibility(selectedPetIds) {
    if (!this.hasTaskListTarget) return

    this.taskListTarget.querySelectorAll("li").forEach(li => {
      const petId = li.dataset.petId
      const shouldHide = Boolean(petId && !selectedPetIds.includes(petId))
      li.hidden = shouldHide
      li.style.display = shouldHide ? "none" : ""
    })
  }

  updateNewModeOptions(selectedPetIds) {
    if (this.hasSavedTaskSelectTarget && this.allSavedTaskOptions) {
      const select = this.savedTaskSelectTarget
      const currentVal = select.value
      select.innerHTML = ""
      if (this.savedTaskPrompt) {
        select.appendChild(this.savedTaskPrompt.cloneNode(true))
      }

      let matchingCount = 0
      this.allSavedTaskOptions.forEach(opt => {
        if (selectedPetIds.includes(opt.dataset.petId)) {
          select.appendChild(opt.cloneNode(true))
          matchingCount++
        }
      })

      if (currentVal && Array.from(select.options).some(o => o.value === currentVal)) {
        select.value = currentVal
      } else {
        select.selectedIndex = 0
      }

      const savedSection = this.hasSavedTasksSectionTarget ? this.savedTasksSectionTarget : select.closest(".form-group")
      if (savedSection) {
        savedSection.style.display = matchingCount === 0 ? "none" : ""
      }
    }

    if (this.hasNewPetSelectTarget && this.allNewPetOptions) {
      const petSelect = this.newPetSelectTarget
      const currentPetVal = petSelect.value
      petSelect.innerHTML = ""

      this.allNewPetOptions.forEach(opt => {
        const petId = opt.dataset.petId || opt.value
        if (selectedPetIds.includes(petId)) {
          petSelect.appendChild(opt.cloneNode(true))
        }
      })

      if (petSelect.options.length === 0) {
        const placeholder = document.createElement("option")
        placeholder.value = ""
        placeholder.textContent = "-- Select a pet above first --"
        petSelect.appendChild(placeholder)
      } else if (currentPetVal && Array.from(petSelect.options).some(o => o.value === currentPetVal)) {
        petSelect.value = currentPetVal
      }
      this.syncPetChips()
    }
  }

  async fetchAndUpdateEditModeOptions(selectedPetIds) {
    if (this.editFetchAbortController) {
      this.editFetchAbortController.abort()
    }
    const controller = new AbortController()
    this.editFetchAbortController = controller
    const requestSeq = ++this.editFetchSeq

    const visibleTaskIds = []
    if (this.hasTaskListTarget) {
      this.taskListTarget.querySelectorAll("li[data-task-id]").forEach(li => {
        visibleTaskIds.push(li.dataset.taskId)
      })
    }

    const params = new URLSearchParams()
    selectedPetIds.forEach(id => params.append("pet_ids[]", id))
    if (visibleTaskIds.length === 0) {
      params.append("exclude_task_ids[]", "")
    } else {
      visibleTaskIds.forEach(id => params.append("exclude_task_ids[]", id))
    }

    const separator = this.availableTasksUrlValue.includes("?") ? "&" : "?"
    let response
    try {
      response = await fetch(`${this.availableTasksUrlValue}${separator}${params.toString()}`, {
        headers: { "Accept": "application/json" },
        signal: controller.signal
      })
    } catch (error) {
      if (error.name === "AbortError") return
      return
    }

    if (!response.ok || requestSeq !== this.editFetchSeq) return

    const data = await response.json()
    if (requestSeq !== this.editFetchSeq) return

    this.renderEditSavedTasksSection(data.tasks)
    this.renderEditNewPetSelect(data.pets)
  }

  renderEditSavedTasksSection(tasks) {
    if (!this.hasSavedTasksSectionTarget) return

    const section = this.savedTasksSectionTarget
    const existingSelect = section.querySelector("select#care_task_id")

    if (tasks.length > 0) {
      if (existingSelect && this.optionsMatchTasks(existingSelect, tasks)) {
        return
      }

      const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content || ""
      const addUrl = this.hasAddUrlValue ? this.addUrlValue : ""

      section.innerHTML = ""
      const heading = document.createElement("h3")
      heading.className = "subcard-title"
      heading.textContent = "Add Previously Saved Care Task"
      section.appendChild(heading)

      const form = document.createElement("form")
      form.action = addUrl
      form.acceptCharset = "UTF-8"
      form.method = "post"
      form.dataset.action = "submit->care-task-builder#syncSelectedPetsToForm"

      const tokenInput = document.createElement("input")
      tokenInput.type = "hidden"
      tokenInput.name = "authenticity_token"
      tokenInput.value = csrfToken
      form.appendChild(tokenInput)

      const row = document.createElement("div")
      row.className = "inline-picker-row"

      const select = document.createElement("select")
      select.name = "care_task_id"
      select.id = "care_task_id"
      select.className = "form-control"
      select.dataset.careTaskBuilderTarget = "savedTaskSelect"

      const promptOpt = document.createElement("option")
      promptOpt.value = ""
      promptOpt.textContent = "-- Select a saved care task --"
      select.appendChild(promptOpt)

      tasks.forEach(task => {
        const opt = document.createElement("option")
        opt.value = String(task.id)
        opt.dataset.petId = String(task.pet_id)
        opt.textContent = task.label
        select.appendChild(opt)
      })
      row.appendChild(select)

      const submit = document.createElement("input")
      submit.type = "submit"
      submit.name = "commit"
      submit.value = "Add to Post"
      submit.className = "btn btn-secondary btn-sm"
      submit.dataset.disableWith = "Add to Post"
      row.appendChild(submit)

      form.appendChild(row)
      section.appendChild(form)
    } else if (existingSelect || !section.querySelector("p.text-muted")) {
      section.innerHTML = ""
      const heading = document.createElement("h3")
      heading.className = "subcard-title"
      heading.textContent = "Add Previously Saved Care Task"
      section.appendChild(heading)

      const emptyMsg = document.createElement("p")
      emptyMsg.className = "text-muted small"
      emptyMsg.textContent = "No other saved care tasks available to add. Create one below."
      section.appendChild(emptyMsg)
    }
  }

  optionsMatchTasks(select, tasks) {
    const existingOpts = Array.from(select.options).slice(1)
    if (existingOpts.length !== tasks.length) return false

    return existingOpts.every((opt, index) => {
      const task = tasks[index]
      return opt.value === String(task.id) && opt.textContent === task.label
    })
  }

  renderEditNewPetSelect(pets) {
    if (!this.hasNewPetSelectTarget) return

    const petSelect = this.newPetSelectTarget
    const currentVal = petSelect.value
    const existingValues = Array.from(petSelect.options).map(opt => `${opt.value}:${opt.textContent}`)
    const nextValues = pets.length > 0 ? pets.map(p => `${p.id}:${p.name}`) : [ ":-- Select a pet above first --" ]
    if (existingValues.length === nextValues.length && existingValues.every((val, idx) => val === nextValues[idx])) {
      return
    }

    petSelect.innerHTML = ""
    if (pets.length > 0) {
      pets.forEach(pet => {
        const opt = document.createElement("option")
        opt.value = pet.id
        opt.textContent = pet.name
        petSelect.appendChild(opt)
      })
      if (currentVal && pets.some(p => String(p.id) === String(currentVal))) {
        petSelect.value = currentVal
      }
    } else {
      const placeholder = document.createElement("option")
      placeholder.value = ""
      placeholder.textContent = "-- Select a pet above first --"
      petSelect.appendChild(placeholder)
    }
    this.syncPetChips()
  }

  async pickTaskPet(event) {
    event.preventDefault()
    const petId = String(event.currentTarget.dataset.petId || "")
    if (!petId) return

    const checkbox = this.element.querySelector(`input[name="post[pet_ids][]"][value="${petId}"]`)
    if (checkbox && !checkbox.checked) {
      checkbox.checked = true
      await this.updatePetSelection()
    }

    if (this.hasNewPetSelectTarget) {
      const hasOpt = Array.from(this.newPetSelectTarget.options).some(o => String(o.value) === petId)
      if (!hasOpt && this.allNewPetOptions) {
        const match = this.allNewPetOptions.find(o => String(o.dataset.petId || o.value) === petId)
        if (match) {
          this.newPetSelectTarget.innerHTML = ""
          this.newPetSelectTarget.appendChild(match.cloneNode(true))
        }
      }
      this.newPetSelectTarget.value = petId
    }

    this.syncPetChips()
  }

  syncPetChips() {
    if (!this.hasPetChipTarget) return

    const activePetId = this.hasNewPetSelectTarget ? String(this.newPetSelectTarget.value || "") : ""
    const selectedPetIds = this.getSelectedPetIds()

    this.petChipTargets.forEach((chip) => {
      const petId = String(chip.dataset.petId || "")
      const isSelectedForTask = activePetId !== "" && petId === activePetId
      const isIncludedOnPost = selectedPetIds.includes(petId)
      chip.classList.toggle("is-active", isSelectedForTask)
      chip.classList.toggle("is-on-post", isIncludedOnPost)
      chip.setAttribute("aria-pressed", isSelectedForTask ? "true" : "false")
    })
  }

  syncSelectedPetsToForm(event) {
    const form = event.target
    form.querySelectorAll('input[name="selected_pet_ids[]"]').forEach(el => el.remove())
    const sentinel = document.createElement("input")
    sentinel.type = "hidden"
    sentinel.name = "selected_pet_ids[]"
    sentinel.value = ""
    form.appendChild(sentinel)

    const selectedPetIds = this.getSelectedPetIds()
    selectedPetIds.forEach(id => {
      const input = document.createElement("input")
      input.type = "hidden"
      input.name = "selected_pet_ids[]"
      input.value = id
      form.appendChild(input)
    })
  }

  addSavedTask(event) {
    event.preventDefault()
    if (!this.hasSavedTaskSelectTarget) return

    const select = this.savedTaskSelectTarget
    const selectedOption = select.options[select.selectedIndex]
    if (!selectedOption || !selectedOption.value) {
      alert("Please select a care task to add.")
      return
    }

    const taskId = selectedOption.value
    // Prevent duplicate addition in client list
    const existing = Array.from(this.taskListTarget.querySelectorAll('input[name="post[care_task_ids][]"]'))
      .some(input => input.value === taskId)
    if (existing) {
      alert("This care task is already added to the post.")
      return
    }

    const summary = selectedOption.dataset.summary || selectedOption.text
    const petId = selectedOption.dataset.petId || ""
    const petName = selectedOption.dataset.petName || ""
    const notes = selectedOption.dataset.notes || ""

    this.appendTaskCard({
      petId,
      summary,
      petName,
      notes,
      hiddenInputs: [ { name: "post[care_task_ids][]", value: taskId } ]
    })
    select.value = ""
    this.updateVisibility()
  }

  addNewTask(event) {
    event.preventDefault()
    if (!this.hasNewNameInputTarget) return

    const name = this.newNameInputTarget.value.trim()
    if (!name) {
      alert("Please enter a task name.")
      return
    }

    const scope = this.hasScopeValue ? this.scopeValue : "post"
    const petSelect = this.hasNewPetSelectTarget ? this.newPetSelectTarget : null
    const petId = petSelect ? petSelect.value : ""
    if (scope === "post" && !petId) {
      alert("Please select at least one pet for the post first.")
      return
    }

    let times = 1
    if (this.hasNewTimesInputTarget) {
      const timesRaw = this.newTimesInputTarget.value.trim()
      if (!/^\d+$/.test(timesRaw) || parseInt(timesRaw, 10) < 1) {
        alert("Times per day must be at least 1.")
        return
      }
      times = parseInt(timesRaw, 10)
    }

    let duration = ""
    if (this.hasNewDurationInputTarget) {
      const durationRaw = this.newDurationInputTarget.value.trim()
      if (durationRaw !== "") {
        if (!/^\d+$/.test(durationRaw) || parseInt(durationRaw, 10) <= 0) {
          alert("Duration must be greater than 0.")
          return
        }
        duration = String(parseInt(durationRaw, 10))
      }
    }

    const petNameFromSelect = petSelect && petSelect.selectedIndex >= 0 ? petSelect.options[petSelect.selectedIndex].text : ""
    const petNameInput = scope === "pet" ? document.querySelector('input[name="pet[name]"]') : null
    const petName = petNameFromSelect || (petNameInput ? petNameInput.value.trim() : "")
    const notes = this.hasNewNotesInputTarget ? this.newNotesInputTarget.value.trim() : ""

    const checkedDays = []
    if (this.hasDaysContainerTarget) {
      const checkboxes = this.daysContainerTarget.querySelectorAll('input[type="checkbox"]:checked')
      checkboxes.forEach(cb => checkedDays.push(cb.value))
    }

    let scheduleText = `x ${times}/day`
    if (checkedDays.length > 0 && checkedDays.length < 7) {
      scheduleText = `x ${checkedDays.length * times}/week on ${checkedDays.join(", ")}`
    }

    let summary = `${name} ${scheduleText}`
    if (duration) {
      summary += `, ${duration} min`
    }

    const hiddenInputs = []
    if (scope === "post" && petId) {
      hiddenInputs.push({ name: `${scope}[new_care_tasks][][pet_id]`, value: petId })
    }
    hiddenInputs.push(
      { name: `${scope}[new_care_tasks][][name]`, value: name },
      { name: `${scope}[new_care_tasks][][times_per_day]`, value: String(times) },
      { name: `${scope}[new_care_tasks][][duration]`, value: duration },
      { name: `${scope}[new_care_tasks][][notes]`, value: notes }
    )
    checkedDays.forEach(day => {
      hiddenInputs.push({ name: `${scope}[new_care_tasks][][days_of_week][]`, value: day })
    })

    this.appendTaskCard({ petId, summary, petName, notes, hiddenInputs })

    // Empty form inputs for the next task
    this.newNameInputTarget.value = ""
    if (this.hasNewTimesInputTarget) this.newTimesInputTarget.value = "1"
    if (this.hasNewDurationInputTarget) this.newDurationInputTarget.value = ""
    if (this.hasNewNotesInputTarget) this.newNotesInputTarget.value = ""
    if (this.hasDaysContainerTarget) {
      const checkboxes = this.daysContainerTarget.querySelectorAll('input[type="checkbox"]:checked')
      checkboxes.forEach(cb => { cb.checked = false })
    }

    this.updateVisibility()
  }

  appendTaskCard({ petId, summary, petName, notes, hiddenInputs }) {
    const li = document.createElement("li")
    li.className = "care-task-card"
    if (petId) li.dataset.petId = petId

    const header = document.createElement("div")
    header.className = "care-task-card__header"
    const title = document.createElement("strong")
    title.className = "care-task-card__title"
    title.textContent = summary
    header.appendChild(title)
    li.appendChild(header)

    if (notes) {
      const notesDiv = document.createElement("div")
      notesDiv.className = "care-task-card__notes"
      const p = document.createElement("p")
      const lines = notes.split("\n")
      lines.forEach((line, index) => {
        if (index > 0) p.appendChild(document.createElement("br"))
        p.appendChild(document.createTextNode(line))
      })
      notesDiv.appendChild(p)
      li.appendChild(notesDiv)
    }

    (hiddenInputs || []).forEach(field => {
      const input = document.createElement("input")
      input.type = "hidden"
      input.name = field.name
      input.value = field.value
      li.appendChild(input)
    })

    const footer = document.createElement("div")
    footer.className = "care-task-card__footer"

    const actions = document.createElement("div")
    actions.className = "care-task-card__actions"
    const removeBtn = document.createElement("button")
    removeBtn.type = "button"
    removeBtn.className = "btn btn-sm btn-outline-danger"
    removeBtn.dataset.action = "click->care-task-builder#removeTask"
    removeBtn.textContent = "Remove"
    actions.appendChild(removeBtn)
    footer.appendChild(actions)

    if (petName) {
      const badge = document.createElement("span")
      badge.className = "care-task-card__pet-badge"
      badge.textContent = petName
      footer.appendChild(badge)
    }

    li.appendChild(footer)
    this.taskListTarget.appendChild(li)
  }

  removeTask(event) {
    event.preventDefault()
    const item = event.target.closest("li")
    if (item) {
      item.remove()
    }
    this.updateVisibility()
  }

  updateVisibility() {
    if (!this.hasTaskListTarget) return
    const hasTasks = Array.from(this.taskListTarget.children).some(li => !li.hidden)

    if (this.hasEmptyNoticeTarget) {
      this.emptyNoticeTarget.style.display = hasTasks ? "none" : "block"
    } else if (!hasTasks) {
      const p = document.createElement("p")
      p.className = "text-muted"
      p.id = "no-care-tasks-msg"
      p.dataset.careTaskBuilderTarget = "emptyNotice"
      p.textContent = "No care tasks added yet."
      this.taskListTarget.parentNode.insertBefore(p, this.taskListTarget)
    }
  }
}
