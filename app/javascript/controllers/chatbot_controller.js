import { Controller } from "@hotwired/stimulus"

const PENDING_STEPS = [
  "Understanding your pet care question…",
  "Checking veterinary safety guidelines…",
  "Reviewing trusted care references…",
  "Drafting a clear tip…"
]
const MAX_THREADS = 25
const DEFAULT_CHAT_TITLE = "New Chat"
// Chips for daily_plan entries (PetTipsClient::PLAN_ENTRY_KINDS); "other" gets none.
const PLAN_KIND_LABELS = {
  meal: "Meal", exercise: "Exercise", play: "Play", treat: "Treat", water: "Water", rest: "Rest",
  weigh_in: "Weigh-in", meds: "Meds", training: "Training", grooming: "Grooming"
}
// How many of the first turns a title is generated from (ChatTitleGenerator::MAX_CONTEXT_TURNS).
const TITLE_CONTEXT_TURNS = 3
const TITLE_POLL_MS = 1200
const TITLE_POLL_ATTEMPTS = 15
// Older chats titled after their first question get proper titles a few at a time on page load.
const TITLE_BACKFILL_LIMIT = 5
const MAX_TITLE_LENGTH = 80
const MAX_HISTORY_TURNS = 12
const MAX_ATTACHMENTS = 4
const MAX_ATTACHMENT_BYTES = 5 * 1024 * 1024
const ALLOWED_MIME_TYPES = new Set([
  "image/jpeg",
  "image/jpg",
  "image/png",
  "image/webp",
  "image/gif",
  "application/pdf",
  "text/plain",
  "text/csv",
  "text/markdown",
  "text/rtf",
  "application/rtf"
])
const ALLOWED_EXTENSIONS = /\.(jpe?g|png|webp|gif|pdf|txt|csv|md|rtf)$/i

// Continuous multi-turn ChatGPT / Gemini-style Pet Tips controller:
// - Seamless JSON fetch multi-turn chat without page reloads
// - Instant input clear + smooth send-into-bubble glide
// - Send arrow morphs into Stop button mid-response (aborts fetch or cancels mid-stream)
// - Renders rich breed photos and custom SVG scientific/health charts inline
// - Persists multi-turn threads (including visuals) per account in the full-height floating rail
export default class extends Controller {
  static values = {
    accountId: String,
    endpoint: String,
    newTipUrl: String,
    tipDraftUrl: String,
    chatThreadsUrl: String,
    chatThreads: Array,
    pets: Array,
    currentChat: String
  }

  static targets = [
    "rail",
    "scrim",
    "openRailBtn",
    "historyList",
    "historyEmpty",
    "messages",
    "thread",
    "modeTab",
    "modeIndicator",
    "chatPanel",
    "feedPanel",
    "form",
    "composerShell",
    "fileInput",
    "attachButton",
    "attachMenu",
    "attachMenuMain",
    "attachMenuPets",
    "petPickerList",
    "mentionMenu",
    "attachmentPreview",
    "input",
    "prompts",
    "errorBanner",
    "toast",
    "toastTitle",
    "toastMessage",
    "submitButton",
    "submitLabel",
    "thinkingBox",
    "thinkingSummary",
    "thinkingStep",
    "sourceText",
    "streamOutput",
    "postStream",
    "renameIcon",
    "trashIcon",
    "deleteDialog",
    "deleteDialogName",
    "inputField",
    "inputMirror"
  ]

  connect() {
    this.timers = []
    this.rafIds = []
    this.isSending = false
    this.abortController = null
    this.pendingInterval = null
    this.activeGeneration = null
    this.activeThreadId = null
    this.activeTurns = []
    this.pendingFiles = []
    this.selectedPetIds = []
    this.mentionState = null
    this.mentionActiveIndex = 0
    this.objectUrls = []
    this.toastTimer = null

    this.boundKeyDown = this.handleGlobalKeyDown.bind(this)
    this.boundDocumentClick = this.handleDocumentClick.bind(this)
    document.addEventListener("keydown", this.boundKeyDown)
    document.addEventListener("click", this.boundDocumentClick)

    this.titlePolls = new Map()
    this.pendingDeleteId = null

    if (this.hasInputFieldTarget && this.hasInputMirrorTarget) this.inputFieldTarget.classList.add("is-highlighting")

    this.saveInitialServerTurnIfPresent()
    this.mergeServerTitles()
    this.renderHistory()
    this.boundModeResize = () => this.moveModeIndicator(false)
    window.addEventListener("resize", this.boundModeResize)
    window.requestAnimationFrame(() => this.moveModeIndicator(false))
    if (document.fonts?.ready) document.fonts.ready.then(() => this.moveModeIndicator(false))
    this.backfillTitles()
    this.autoResize()
    this.syncPromptsVisibility()

    if (this.hasSourceTextTarget && this.hasStreamOutputTarget) {
      this.startServerResponseSequence()
    }
  }

  disconnect() {
    if (this.boundModeResize) window.removeEventListener("resize", this.boundModeResize)
    if (this.panelSwipe) this.panelSwipe.cancel()
    this.titlePolls.forEach((timer) => window.clearTimeout(timer))
    this.titlePolls.clear()
    document.removeEventListener("keydown", this.boundKeyDown)
    document.removeEventListener("click", this.boundDocumentClick)
    this.abortActiveRequest()
    this.clearAnimations()
    this.objectUrls.forEach((url) => window.URL.revokeObjectURL(url))
    this.objectUrls = []
    if (this.toastTimer) {
      window.clearTimeout(this.toastTimer)
      this.toastTimer = null
    }
  }

  clearAnimations() {
    this.timers.forEach((id) => window.clearTimeout(id))
    this.timers = []
    this.rafIds.forEach((id) => window.cancelAnimationFrame(id))
    this.rafIds = []
    if (this.pendingInterval) {
      window.clearInterval(this.pendingInterval)
      this.pendingInterval = null
    }
  }

  abortActiveRequest() {
    if (this.abortController) {
      this.abortController.abort()
      this.abortController = null
    }
  }

  schedule(fn, delay) {
    const id = window.setTimeout(fn, delay)
    this.timers.push(id)
    return id
  }

  setGenerating(active) {
    this.isSending = active
    if (!this.hasSubmitButtonTarget) return

    this.submitButtonTarget.classList.toggle("is-generating", active)
    this.submitButtonTarget.setAttribute("aria-label", active ? "Stop generating" : "Ask")
    this.submitButtonTarget.setAttribute("title", active ? "Stop response" : "Send")
    if (this.hasSubmitLabelTarget) {
      this.submitLabelTarget.textContent = active ? "Stop" : "Ask"
    }
  }

  /* --- Per-Account Multi-Turn Thread Storage --- */

  storageKey() {
    return `petsward-chat-threads-${this.accountIdValue || "guest"}`
  }

  loadThreads() {
    try {
      const raw = window.localStorage.getItem(this.storageKey())
      const parsed = raw ? JSON.parse(raw) : []
      return Array.isArray(parsed) ? parsed : []
    } catch (_error) {
      return []
    }
  }

  persistThreads(threads) {
    try {
      window.localStorage.setItem(this.storageKey(), JSON.stringify(threads.slice(0, MAX_THREADS)))
    } catch (_error) {
      // Ignore storage quota or private mode failures
    }
  }

  saveInitialServerTurnIfPresent() {
    if (!this.currentChatValue) return
    try {
      const payload = JSON.parse(this.currentChatValue)
      if (!payload || !payload.question || !payload.answer) return

      this.recordTurnInThread(payload)
    } catch (_error) {
      // Ignore malformed payload
    }
  }

  recordTurnInThread(turn) {
    const threads = this.loadThreads()
    let thread = this.activeThreadId ? threads.find((t) => t.id === this.activeThreadId) : null

    if (!thread) {
      thread = {
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        // "New Chat" until the server titles it (requestTitle).
        title: null,
        titleSource: "pending",
        turns: [],
        updatedAt: Date.now()
      }
      threads.unshift(thread)
      this.activeThreadId = thread.id
    } else {
      const idx = threads.indexOf(thread)
      if (idx > 0) {
        threads.splice(idx, 1)
        threads.unshift(thread)
      }
    }

    const attachments = Array.isArray(turn.attachments)
      ? turn.attachments.map((att) => ({
          filename: att.filename,
          content_type: att.content_type,
          byte_size: att.byte_size,
          image: Boolean(att.image)
        }))
      : []

    const attachedPets = Array.isArray(turn.attached_pets)
      ? turn.attached_pets.map((pet) => ({
          id: pet.id,
          name: pet.name,
          species: pet.species,
          breed: pet.breed,
          photo_url: pet.photo_url,
          initials: pet.initials
        }))
      : []

    const storedTurn = {
      question: turn.question,
      answer: turn.answer,
      live: Boolean(turn.live),
      steps: Array.isArray(turn.steps) ? turn.steps : [],
      sources: Array.isArray(turn.sources) ? turn.sources : [],
      visuals: turn.visuals || {},
      attachments,
      attached_pets: attachedPets
    }

    thread.turns.push(storedTurn)
    thread.updatedAt = Date.now()
    this.activeTurns.push({
      question: this.historyQuestionFor(storedTurn),
      answer: storedTurn.answer
    })

    this.persistThreads(threads)
    this.renderHistory()
    if (!this.isTitled(thread) && thread.turns.length <= TITLE_CONTEXT_TURNS) this.requestTitle(thread.id)
  }

  historyQuestionFor(turn) {
    const extras = []
    const petNames = Array.isArray(turn.attached_pets)
      ? turn.attached_pets.map((pet) => pet.name).filter(Boolean)
      : []
    if (petNames.length > 0) extras.push(`Pets: ${petNames.join(", ")}`)

    const fileNames = Array.isArray(turn.attachments)
      ? turn.attachments.map((att) => att.filename).filter(Boolean)
      : []
    if (fileNames.length > 0) extras.push(`Attached: ${fileNames.join(", ")}`)

    if (extras.length === 0) return turn.question

    // Files are sent only with the turn they were attached to. Later turns carry just the
    // filenames (and tagged pet names), so Gemini answers follow-ups from its earlier reply.
    return `${turn.question} [${extras.join(" | ")}]`
  }

  conversationHistory() {
    return this.activeTurns
      .filter((turn) => turn && turn.question && turn.answer)
      .slice(-MAX_HISTORY_TURNS)
      .map(({ question, answer }) => ({ question, answer }))
  }

  displayTitle(thread) {
    return (thread && thread.title) || DEFAULT_CHAT_TITLE
  }

  // Finished titles (generated, fallback or a rename) are never asked for again.
  isTitled(thread) {
    return ["generated", "fallback", "manual"].includes(thread && thread.titleSource)
  }

  renderHistory(highlightId = null) {
    if (!this.hasHistoryListTarget) return
    const threads = this.loadThreads()
    this.historyListTarget.innerHTML = ""

    if (this.hasHistoryEmptyTarget) {
      this.historyEmptyTarget.hidden = threads.length > 0
    }

    threads.forEach((thread) => {
      const title = this.displayTitle(thread)
      const li = document.createElement("li")
      li.className = "chat-rail__item"

      const row = document.createElement("div")
      row.className = `chat-rail__history-row${thread.id === this.activeThreadId ? " is-active" : ""}`
      row.dataset.threadId = thread.id

      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = `chat-rail__history-btn${thread.title ? "" : " is-untitled"}${thread.id === highlightId ? " is-new-title" : ""}`
      btn.textContent = title
      btn.title = title
      btn.dataset.threadId = thread.id
      btn.dataset.action = "click->chatbot#selectThread"

      const actions = document.createElement("div")
      actions.className = "chat-rail__row-actions"
      actions.appendChild(this.buildRowIconButton("rename", `Rename chat: ${title}`, thread.id, "click->chatbot#startRenameThread"))
      actions.appendChild(this.buildRowIconButton("delete", `Delete chat: ${title}`, thread.id, "click->chatbot#deleteThread"))

      row.appendChild(btn)
      row.appendChild(actions)
      li.appendChild(row)
      this.historyListTarget.appendChild(li)
    })
  }

  buildRowIconButton(kind, label, threadId, action) {
    const button = document.createElement("button")
    button.type = "button"
    button.className = `chat-rail__row-btn chat-rail__row-btn--${kind}`
    button.setAttribute("aria-label", label)
    button.title = kind === "delete" ? "Delete" : "Rename"
    button.dataset.threadId = threadId
    button.dataset.action = action
    const template = kind === "delete" ? this.trashIconTarget : this.renameIconTarget
    if ((kind === "delete" && this.hasTrashIconTarget) || (kind === "rename" && this.hasRenameIconTarget)) {
      button.appendChild(template.content.cloneNode(true))
    } else {
      button.textContent = kind === "delete" ? "×" : "✎"
    }
    return button
  }

  selectThread(event) {
    event.preventDefault()
    const id = event.currentTarget.dataset.threadId
    const thread = this.loadThreads().find((t) => t.id === id)
    if (!thread) return

    this.abortActiveRequest()
    this.clearAnimations()
    this.setGenerating(false)
    this.activeGeneration = null
    this.activeThreadId = thread.id
    this.activeTurns = Array.isArray(thread.turns)
      ? thread.turns.map((turn) => ({ question: this.historyQuestionFor(turn), answer: turn.answer }))
      : []
    this.clearPendingFiles()
    this.clearSelectedPets()
    this.closeAttachMenu()
    this.closeMentionMenu()
    this.clearError()
    this.closeRail()
    this.setMode("chat")

    this.element.classList.add("chat-page--active")
    this.hidePrompts()
    this.threadTarget.innerHTML = ""

    thread.turns.forEach((turn) => {
      this.threadTarget.appendChild(this.buildStaticTurnElement(turn))
    })

    this.renderHistory()
    this.scrollMessagesToBottom(false)
  }

  /* --- Delete (ChatGPT-style confirmation dialog) --- */

  deleteThread(event) {
    event.preventDefault()
    event.stopPropagation()
    const id = event.currentTarget.dataset.threadId
    const thread = this.loadThreads().find((t) => t.id === id)
    if (!thread) return

    // Without the dialog (it can't fail to render, but just in case), delete straight away.
    if (!this.hasDeleteDialogTarget) {
      this.removeThread(id)
      return
    }
    this.pendingDeleteId = id
    if (this.hasDeleteDialogNameTarget) this.deleteDialogNameTarget.textContent = this.displayTitle(thread)
    if (!this.deleteDialogTarget.open) this.deleteDialogTarget.showModal()
  }

  confirmDeleteThread(event) {
    if (event) event.preventDefault()
    const id = this.pendingDeleteId
    this.closeDeleteDialog()
    if (id) this.removeThread(id)
  }

  cancelDeleteThread(event) {
    if (event) event.preventDefault()
    this.closeDeleteDialog()
  }

  deleteDialogBackdrop(event) {
    if (event.target === this.deleteDialogTarget) this.cancelDeleteThread()
  }

  closeDeleteDialog() {
    this.pendingDeleteId = null
    if (this.hasDeleteDialogTarget && this.deleteDialogTarget.open) this.deleteDialogTarget.close()
  }

  removeThread(id) {
    const next = this.loadThreads().filter((t) => t.id !== id)
    this.persistThreads(next)
    this.stopTitlePoll(id)
    this.sendThreadRequest("DELETE", id)

    if (this.activeThreadId === id) {
      this.resetToWelcome()
    } else {
      this.renderHistory()
    }
  }

  /* --- Rename (inline, like ChatGPT); a rename is final and never overwritten --- */

  startRenameThread(event) {
    event.preventDefault()
    event.stopPropagation()
    const id = event.currentTarget.dataset.threadId
    const thread = this.loadThreads().find((t) => t.id === id)
    const row = this.historyListTarget.querySelector(`.chat-rail__history-row[data-thread-id="${CSS.escape(id)}"]`)
    if (!thread || !row || row.classList.contains("is-renaming")) return

    row.classList.add("is-renaming")
    const input = document.createElement("input")
    input.type = "text"
    input.className = "chat-rail__rename-input"
    input.value = thread.title || ""
    input.placeholder = DEFAULT_CHAT_TITLE
    input.maxLength = MAX_TITLE_LENGTH
    input.setAttribute("aria-label", "Chat name")

    let done = false
    const finish = (save) => {
      if (done) return
      done = true
      const title = input.value.replace(/\s+/g, " ").trim()
      if (save && title && title !== thread.title) {
        this.renameThread(id, title)
      } else {
        this.renderHistory()
      }
    }
    input.addEventListener("keydown", (keyEvent) => {
      if (keyEvent.key === "Enter") { keyEvent.preventDefault(); finish(true) }
      if (keyEvent.key === "Escape") { keyEvent.preventDefault(); keyEvent.stopPropagation(); finish(false) }
    })
    input.addEventListener("blur", () => finish(true))

    const btn = row.querySelector(".chat-rail__history-btn")
    if (btn) btn.replaceWith(input)
    input.focus()
    input.select()
  }

  renameThread(id, title) {
    this.updateLocalThread(id, { title, titleSource: "manual" })
    this.stopTitlePoll(id)
    this.renderHistory()
    this.sendThreadRequest("PATCH", id, { title })
  }

  /* --- Titles: generated on the server (ChatTitleGenerator) in the background --- */

  // Saved titles win over the browser's copy (they may come from another device or a rename).
  mergeServerTitles() {
    const server = Array.isArray(this.chatThreadsValue) ? this.chatThreadsValue : []
    if (server.length === 0) return
    const byId = new Map(server.map((record) => [record.id, record]))
    const threads = this.loadThreads()
    let changed = false
    threads.forEach((thread) => {
      const record = byId.get(thread.id)
      if (record && this.applyRecordToThread(thread, record)) changed = true
    })
    if (changed) this.persistThreads(threads)
  }

  // Older chats (named after their first question) and any that never got a title.
  backfillTitles() {
    if (!this.chatThreadsUrlValue) return
    const pending = this.loadThreads()
      .filter((thread) => !this.isTitled(thread) && Array.isArray(thread.turns) && thread.turns.length > 0)
      .slice(0, TITLE_BACKFILL_LIMIT)
    pending.reduce((chain, thread) => chain.then(() => this.requestTitle(thread.id)), Promise.resolve())
  }

  async requestTitle(id) {
    const thread = this.loadThreads().find((t) => t.id === id)
    if (!thread || this.isTitled(thread) || !this.chatThreadsUrlValue) return

    const turns = (thread.turns || []).slice(0, TITLE_CONTEXT_TURNS).map((turn) => ({
      question: turn.question,
      answer: turn.answer
    }))
    const record = await this.sendThreadRequest("POST", null, { client_id: id, turns })
    if (!record) return
    this.applyServerRecord(record)
    if (record.title_source === "generating") this.pollTitle(id)
  }

  pollTitle(id, attempt = 0) {
    this.stopTitlePoll(id)
    if (attempt >= TITLE_POLL_ATTEMPTS) return

    const timer = window.setTimeout(async () => {
      this.titlePolls.delete(id)
      const record = await this.sendThreadRequest("GET", id)
      if (!record) return
      this.applyServerRecord(record)
      if (record.title_source === "generating") this.pollTitle(id, attempt + 1)
    }, TITLE_POLL_MS)
    this.titlePolls.set(id, timer)
  }

  stopTitlePoll(id) {
    const timer = this.titlePolls.get(id)
    if (timer) window.clearTimeout(timer)
    this.titlePolls.delete(id)
  }

  applyServerRecord(record) {
    const threads = this.loadThreads()
    const thread = threads.find((t) => t.id === record.id)
    if (!thread) return
    const before = thread.title
    if (!this.applyRecordToThread(thread, record)) return
    this.persistThreads(threads)
    this.renderHistory(thread.title !== before ? thread.id : null)
  }

  // Copies a server record's title onto the browser's thread; true if anything changed.
  applyRecordToThread(thread, record) {
    if (thread.titleSource === "manual" && record.title_source !== "manual") return false
    const title = record.titled ? record.title : thread.title && thread.titleSource === "pending" ? null : thread.title
    const changed = thread.title !== title || thread.titleSource !== record.title_source
    thread.title = title
    thread.titleSource = record.title_source
    return changed
  }

  updateLocalThread(id, attrs) {
    const threads = this.loadThreads()
    const thread = threads.find((t) => t.id === id)
    if (!thread) return
    Object.assign(thread, attrs)
    this.persistThreads(threads)
  }

  // JSON request to /chat_threads; resolves to the parsed record, or null on any failure
  // (titles are a nicety: the chat itself never depends on them).
  async sendThreadRequest(method, id, body = null) {
    if (!this.chatThreadsUrlValue) return null
    const url = id ? `${this.chatThreadsUrlValue}/${encodeURIComponent(id)}` : this.chatThreadsUrlValue
    const headers = { Accept: "application/json" }
    if (method !== "GET") {
      headers["Content-Type"] = "application/json"
      headers["X-CSRF-Token"] = document.querySelector('meta[name="csrf-token"]')?.content || ""
    }
    try {
      const response = await fetch(url, {
        method,
        headers,
        credentials: "same-origin",
        body: body ? JSON.stringify(body) : null
      })
      if (!response.ok || response.status === 204) return null
      return await response.json()
    } catch (_error) {
      return null
    }
  }

  newChat(event) {
    event.preventDefault()
    this.closeRail()
    this.setMode("chat")
    this.resetToWelcome()
    if (this.hasInputTarget) this.inputTarget.focus()
  }

  /* --- Top Chat / Feed Mode Switcher --- */

  switchMode(event) {
    event.preventDefault()
    const mode = event.currentTarget.dataset.mode === "feed" ? "feed" : "chat"
    this.setMode(mode)
  }

  setMode(mode) {
    const isFeed = mode === "feed"
    const wasFeed = this.element.classList.contains("chat-page--feed")
    this.closeAttachMenu()
    this.closeMentionMenu()

    if (this.hasModeTabTarget) {
      this.modeTabTargets.forEach((tab) => {
        const selected = tab.dataset.mode === mode
        tab.setAttribute("aria-selected", selected ? "true" : "false")
      })
    }
    this.moveModeIndicator(true)

    if (isFeed === wasFeed) {
      // Also stops a half-finished swipe toward the other tab (a quick click back).
      if (this.panelSwipe) {
        const swipe = this.panelSwipe
        this.panelSwipe = null
        swipe.cancel()
      }
      this.element.classList.toggle("chat-page--feed", isFeed)
    } else {
      this.swipePanels(isFeed)
    }

    try {
      const url = new window.URL(window.location.href)
      if (isFeed) {
        url.searchParams.set("tab", "feed")
      } else {
        url.searchParams.delete("tab")
      }
      window.history.replaceState({}, "", `${url.pathname}${url.search}`)
    } catch (_error) {
      // Ignore history errors in restricted frames
    }
  }

  /* --- Chat / Feed switcher: sliding bubble + swipe between panels --- */

  // Sizes and places the bubble under the selected tab. Without animate it jumps (first paint,
  // resizes); with it, it glides there (CSS transition on transform and width).
  moveModeIndicator(animate = false) {
    if (!this.hasModeIndicatorTarget || !this.hasModeTabTarget) return
    const selected = this.modeTabTargets.find((tab) => tab.getAttribute("aria-selected") === "true")
    if (!selected || selected.offsetWidth === 0) return

    const indicator = this.modeIndicatorTarget
    indicator.classList.toggle("is-animating", animate)
    indicator.style.width = `${selected.offsetWidth}px`
    indicator.style.transform = `translateX(${selected.offsetLeft}px)`
    indicator.parentElement.classList.add("has-indicator")
  }

  // Slides the current panel out and the other in, toward the tab picked: Feed sits to the
  // right of Chat, so going to Feed swipes content left, going back swipes it right.
  swipePanels(toFeed) {
    const outgoing = toFeed ? (this.hasChatPanelTarget ? this.chatPanelTarget : null) : (this.hasFeedPanelTarget ? this.feedPanelTarget : null)
    const incomingFor = () => (toFeed ? (this.hasFeedPanelTarget ? this.feedPanelTarget : null) : (this.hasChatPanelTarget ? this.chatPanelTarget : null))
    const reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches

    if (this.panelSwipe) this.panelSwipe.cancel()
    if (reducedMotion || !outgoing || typeof outgoing.animate !== "function") {
      this.element.classList.toggle("chat-page--feed", toFeed)
      return
    }

    const shift = toFeed ? -1 : 1
    const out = outgoing.animate(
      [{ transform: "translateX(0)", opacity: 1 }, { transform: `translateX(${shift * 48}px)`, opacity: 0 }],
      { duration: 150, easing: "cubic-bezier(0.4, 0, 1, 1)", fill: "forwards" }
    )
    this.panelSwipe = out
    out.onfinish = () => {
      this.element.classList.toggle("chat-page--feed", toFeed)
      out.cancel()
      const incoming = incomingFor()
      if (!incoming) return
      this.panelSwipe = incoming.animate(
        [{ transform: `translateX(${-shift * 64}px)`, opacity: 0 }, { transform: "translateX(0)", opacity: 1 }],
        { duration: 340, easing: "cubic-bezier(0.16, 1, 0.3, 1)" }
      )
      if (!toFeed) this.scrollMessagesToBottom(false)
    }
    // A quick second click cancels the outgoing slide; finish the switch it was making.
    out.oncancel = () => {
      if (this.panelSwipe === out) this.element.classList.toggle("chat-page--feed", toFeed)
    }
  }

  resetToWelcome() {
    this.abortActiveRequest()
    this.clearAnimations()
    this.setGenerating(false)
    this.activeGeneration = null
    this.activeThreadId = null
    this.activeTurns = []
    this.clearPendingFiles()
    this.clearSelectedPets()
    this.closeAttachMenu()
    this.closeMentionMenu()
    this.clearError()
    this.element.classList.remove("chat-page--active")
    if (this.hasThreadTarget) this.threadTarget.innerHTML = ""
    if (this.hasInputTarget) {
      this.inputTarget.value = ""
      this.autoResize()
    }
    if (this.hasPromptsTarget) {
      this.promptsTarget.classList.remove("is-hidden")
      this.promptsTarget.setAttribute("aria-hidden", "false")
    }
    this.renderHistory()
  }

  /* --- ChatGPT-Style Plus Menu & Photo/Document Attachments --- */

  toggleAttachMenu(event) {
    event.preventDefault()
    event.stopPropagation()
    if (!this.hasAttachMenuTarget) return

    const willOpen = this.attachMenuTarget.hidden
    this.closeMentionMenu()
    this.attachMenuTarget.hidden = !willOpen
    if (willOpen) {
      this.showAttachMenuMain()
    }
    if (this.hasAttachButtonTarget) {
      this.attachButtonTarget.setAttribute("aria-expanded", willOpen ? "true" : "false")
      this.attachButtonTarget.classList.toggle("is-open", willOpen)
    }
  }

  closeAttachMenu() {
    if (!this.hasAttachMenuTarget || this.attachMenuTarget.hidden) return
    this.attachMenuTarget.hidden = true
    this.showAttachMenuMain()
    if (this.hasAttachButtonTarget) {
      this.attachButtonTarget.setAttribute("aria-expanded", "false")
      this.attachButtonTarget.classList.remove("is-open")
    }
  }

  showAttachMenuMain(event) {
    if (event) event.preventDefault()
    if (this.hasAttachMenuMainTarget) this.attachMenuMainTarget.hidden = false
    if (this.hasAttachMenuPetsTarget) this.attachMenuPetsTarget.hidden = true
  }

  openPetPicker(event) {
    if (event) {
      event.preventDefault()
      event.stopPropagation()
    }
    if (this.hasAttachMenuMainTarget) this.attachMenuMainTarget.hidden = true
    if (this.hasAttachMenuPetsTarget) this.attachMenuPetsTarget.hidden = false
    this.renderPetPicker()
  }

  availablePets() {
    return Array.isArray(this.petsValue) ? this.petsValue : []
  }

  selectedPets() {
    const idSet = new Set(this.selectedPetIds)
    return this.availablePets().filter((pet) => idSet.has(Number(pet.id)))
  }

  renderPetPicker() {
    if (!this.hasPetPickerListTarget) return
    const list = this.petPickerListTarget
    list.innerHTML = ""

    const selectedSet = new Set(this.selectedPetIds)
    this.availablePets().forEach((pet) => {
      const petId = Number(pet.id)
      const isSelected = selectedSet.has(petId)

      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = `chat-pet-picker__row${isSelected ? " is-selected" : ""}`
      btn.setAttribute("aria-pressed", isSelected ? "true" : "false")
      btn.dataset.petId = String(petId)
      btn.dataset.action = "click->chatbot#togglePetSelection"

      const avatar = this.buildSmallAvatar(pet.photo_url, pet.initials, pet.name, "chat-pet-picker__avatar")
      btn.appendChild(avatar)

      const info = document.createElement("span")
      info.className = "chat-pet-picker__info"
      const name = document.createElement("span")
      name.className = "chat-pet-picker__name"
      name.textContent = pet.name
      const meta = document.createElement("span")
      meta.className = "chat-pet-picker__meta"
      const parts = [pet.species, pet.breed, pet.age != null ? `${pet.age} yr` : null].filter(Boolean)
      meta.textContent = parts.join(" · ")
      info.appendChild(name)
      info.appendChild(meta)
      btn.appendChild(info)

      const check = document.createElement("span")
      check.className = "chat-pet-picker__check"
      check.setAttribute("aria-hidden", "true")
      check.innerHTML = isSelected
        ? '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>'
        : ""
      btn.appendChild(check)

      list.appendChild(btn)
    })
  }

  togglePetSelection(event) {
    event.preventDefault()
    event.stopPropagation()
    const petId = Number(event.currentTarget.dataset.petId)
    if (!petId) return

    if (this.selectedPetIds.includes(petId)) {
      this.selectedPetIds = this.selectedPetIds.filter((id) => id !== petId)
    } else {
      this.selectedPetIds = [...this.selectedPetIds, petId]
    }
    this.renderPetPicker()
    this.renderPendingAttachments()
    this.syncPromptsVisibility()
  }

  removeSelectedPet(event) {
    event.preventDefault()
    const petId = Number(event.currentTarget.dataset.petId)
    this.selectedPetIds = this.selectedPetIds.filter((id) => id !== petId)
    this.renderPetPicker()
    this.renderPendingAttachments()
    this.syncPromptsVisibility()
  }

  clearSelectedPets() {
    this.selectedPetIds = []
    this.renderPetPicker()
    this.renderPendingAttachments()
  }

  /* --- @petname Autocomplete Popover --- */

  updateMentionAutocomplete() {
    if (!this.hasInputTarget || !this.hasMentionMenuTarget) return
    const pets = this.availablePets()
    if (pets.length === 0) {
      this.closeMentionMenu()
      return
    }

    const input = this.inputTarget
    const cursor = input.selectionStart ?? input.value.length
    const beforeCursor = input.value.slice(0, cursor)
    const match = beforeCursor.match(/(?:^|\s)@([^\s@]*)$/)

    if (!match) {
      this.closeMentionMenu()
      return
    }

    const query = match[1].toLowerCase()
    const filtered = pets.filter((pet) => {
      const haystack = `${pet.name} ${pet.species || ""} ${pet.breed || ""}`.toLowerCase()
      return query.length === 0 || haystack.includes(query)
    })

    if (filtered.length === 0) {
      this.closeMentionMenu()
      return
    }

    const atStart = cursor - match[1].length - 1
    this.mentionState = { start: atStart, end: cursor, items: filtered }
    this.mentionActiveIndex = Math.min(this.mentionActiveIndex, filtered.length - 1)
    this.closeAttachMenu()
    this.renderMentionMenu()
  }

  renderMentionMenu() {
    if (!this.hasMentionMenuTarget || !this.mentionState) return
    const menu = this.mentionMenuTarget
    menu.innerHTML = ""

    const header = document.createElement("div")
    header.className = "chat-mention-menu__head"
    header.textContent = "Mention a pet"
    menu.appendChild(header)

    this.mentionState.items.forEach((pet, idx) => {
      const btn = document.createElement("button")
      btn.type = "button"
      btn.role = "option"
      btn.className = `chat-mention-menu__item${idx === this.mentionActiveIndex ? " is-active" : ""}`
      btn.setAttribute("aria-selected", idx === this.mentionActiveIndex ? "true" : "false")
      btn.dataset.petId = String(pet.id)
      btn.dataset.action = "mousedown->chatbot#selectMentionFromClick click->chatbot#selectMentionFromClick"

      btn.appendChild(this.buildSmallAvatar(pet.photo_url, pet.initials, pet.name, "chat-mention-menu__avatar"))

      const info = document.createElement("span")
      info.className = "chat-mention-menu__info"
      const name = document.createElement("span")
      name.className = "chat-mention-menu__name"
      name.textContent = `@${pet.name}`
      const meta = document.createElement("span")
      meta.className = "chat-mention-menu__meta"
      meta.textContent = [pet.species, pet.breed].filter(Boolean).join(" · ")
      info.appendChild(name)
      info.appendChild(meta)
      btn.appendChild(info)

      menu.appendChild(btn)
    })

    menu.hidden = false
  }

  selectMentionFromClick(event) {
    event.preventDefault()
    event.stopPropagation()
    const petId = Number(event.currentTarget.dataset.petId)
    const pet = this.availablePets().find((p) => Number(p.id) === petId)
    if (pet) this.applyMention(pet)
  }

  applyMention(pet) {
    if (!this.hasInputTarget || !this.mentionState) return
    const input = this.inputTarget
    const before = input.value.slice(0, this.mentionState.start)
    const after = input.value.slice(this.mentionState.end)
    const insertion = `@${pet.name} `
    input.value = `${before}${insertion}${after}`

    const nextCaret = before.length + insertion.length
    input.setSelectionRange(nextCaret, nextCaret)
    input.focus()

    const petId = Number(pet.id)
    if (petId && !this.selectedPetIds.includes(petId)) {
      this.selectedPetIds = [...this.selectedPetIds, petId]
      this.renderPendingAttachments()
    }

    this.closeMentionMenu()
    this.autoResize()
    this.syncPromptsVisibility()
  }

  closeMentionMenu() {
    this.mentionState = null
    this.mentionActiveIndex = 0
    if (this.hasMentionMenuTarget) {
      this.mentionMenuTarget.hidden = true
      this.mentionMenuTarget.innerHTML = ""
    }
  }

  buildSmallAvatar(photoUrl, initials, altText, className) {
    if (photoUrl) {
      const img = document.createElement("img")
      img.src = photoUrl
      img.alt = altText || ""
      img.className = className
      return img
    }
    const span = document.createElement("span")
    span.className = `${className} ${className}--fallback`
    span.textContent = initials || "P"
    return span
  }

  handleDocumentClick(event) {
    if (this.hasAttachMenuTarget && !this.attachMenuTarget.hidden) {
      const clickedInsideMenu = this.attachMenuTarget.contains(event.target)
      const clickedButton = this.hasAttachButtonTarget && this.attachButtonTarget.contains(event.target)
      if (!clickedInsideMenu && !clickedButton) {
        this.closeAttachMenu()
      }
    }

    if (this.hasMentionMenuTarget && !this.mentionMenuTarget.hidden) {
      const clickedMention = this.mentionMenuTarget.contains(event.target)
      const clickedInput = this.hasInputTarget && this.inputTarget.contains(event.target)
      if (!clickedMention && !clickedInput) {
        this.closeMentionMenu()
      }
    }
  }

  pickFiles(event) {
    event.preventDefault()
    if (!this.hasFileInputTarget) return

    const accept = event.currentTarget.dataset.accept
    if (accept) this.fileInputTarget.accept = accept
    this.fileInputTarget.value = ""
    this.closeAttachMenu()
    this.fileInputTarget.click()
  }

  onFilesSelected(event) {
    this.addFiles(event.target.files)
    event.target.value = ""
  }

  onDragOver(event) {
    event.preventDefault()
    if (this.hasComposerShellTarget) {
      this.composerShellTarget.classList.add("is-drag-over")
    }
  }

  onDragLeave(event) {
    if (this.hasComposerShellTarget && !this.composerShellTarget.contains(event.relatedTarget)) {
      this.composerShellTarget.classList.remove("is-drag-over")
    }
  }

  onDrop(event) {
    event.preventDefault()
    if (this.hasComposerShellTarget) {
      this.composerShellTarget.classList.remove("is-drag-over")
    }
    if (event.dataTransfer && event.dataTransfer.files && event.dataTransfer.files.length > 0) {
      this.addFiles(event.dataTransfer.files)
    }
  }

  onPaste(event) {
    const items = event.clipboardData && event.clipboardData.files
    if (items && items.length > 0) {
      event.preventDefault()
      this.addFiles(items)
    }
  }

  addFiles(fileList) {
    if (!fileList || fileList.length === 0) return
    this.clearError()

    const incoming = Array.from(fileList)
    for (const file of incoming) {
      if (this.pendingFiles.length >= MAX_ATTACHMENTS) {
        this.showToast("Too many files", `You can attach up to ${MAX_ATTACHMENTS} files per message.`)
        break
      }

      const mime = (file.type || "").toLowerCase()
      const validType = ALLOWED_MIME_TYPES.has(mime) || ALLOWED_EXTENSIONS.test(file.name || "")
      if (!validType) {
        this.showToast(
          "Unsupported file type",
          `${file.name || "This file"} isn't supported. Use JPG, PNG, WebP, GIF, PDF, TXT, CSV, MD, or RTF.`
        )
        continue
      }

      if (file.size > MAX_ATTACHMENT_BYTES) {
        this.showToast(
          "File too large",
          `${file.name || "This file"} (${this.formatBytes(file.size)}) exceeds the 5 MB limit.`
        )
        continue
      }

      const isImage = mime.startsWith("image/") || /\.(jpe?g|png|webp|gif)$/i.test(file.name || "")
      const previewUrl = isImage ? window.URL.createObjectURL(file) : null
      if (previewUrl) this.objectUrls.push(previewUrl)

      this.pendingFiles.push({
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        file,
        filename: file.name || "attachment",
        content_type: mime || (isImage ? "image/png" : "application/pdf"),
        byte_size: file.size,
        image: isImage,
        previewUrl
      })
    }

    this.renderPendingAttachments()
    this.syncPromptsVisibility()
    if (this.hasInputTarget) this.inputTarget.focus()
  }

  removePendingFile(event) {
    event.preventDefault()
    const id = event.currentTarget.dataset.fileId
    this.pendingFiles = this.pendingFiles.filter((item) => item.id !== id)
    this.renderPendingAttachments()
    this.syncPromptsVisibility()
  }

  clearPendingFiles() {
    this.pendingFiles = []
    this.renderPendingAttachments()
  }

  renderPendingAttachments() {
    if (!this.hasAttachmentPreviewTarget) return
    const container = this.attachmentPreviewTarget
    container.innerHTML = ""

    const pets = this.selectedPets()
    if (this.pendingFiles.length === 0 && pets.length === 0) {
      container.hidden = true
      return
    }

    container.hidden = false

    pets.forEach((pet) => {
      const chip = document.createElement("div")
      chip.className = "chat-attach-chip chat-attach-chip--pet"

      chip.appendChild(this.buildSmallAvatar(pet.photo_url, pet.initials, pet.name, "chat-attach-chip__pet-avatar"))

      const info = document.createElement("div")
      info.className = "chat-attach-chip__info"
      const name = document.createElement("span")
      name.className = "chat-attach-chip__name"
      name.textContent = pet.name
      const sub = document.createElement("span")
      sub.className = "chat-attach-chip__size"
      sub.textContent = pet.breed || pet.species || "Pet"
      info.appendChild(name)
      info.appendChild(sub)
      chip.appendChild(info)

      const removeBtn = document.createElement("button")
      removeBtn.type = "button"
      removeBtn.className = "chat-attach-chip__remove"
      removeBtn.setAttribute("aria-label", `Remove ${pet.name}`)
      removeBtn.innerHTML = "&times;"
      removeBtn.dataset.petId = String(pet.id)
      removeBtn.dataset.action = "click->chatbot#removeSelectedPet"
      chip.appendChild(removeBtn)

      container.appendChild(chip)
    })

    this.pendingFiles.forEach((item) => {
      const chip = document.createElement("div")
      chip.className = item.image ? "chat-attach-chip chat-attach-chip--image" : "chat-attach-chip chat-attach-chip--doc"

      if (item.image && item.previewUrl) {
        const img = document.createElement("img")
        img.src = item.previewUrl
        img.alt = item.filename
        img.className = "chat-attach-chip__thumb"
        chip.appendChild(img)

        const name = document.createElement("span")
        name.className = "chat-attach-chip__name"
        name.textContent = item.filename
        chip.appendChild(name)
      } else {
        const badge = document.createElement("span")
        badge.className = item.content_type === "application/pdf"
          ? "chat-attach-chip__badge chat-attach-chip__badge--pdf"
          : "chat-attach-chip__badge"
        badge.textContent = this.fileExtensionBadge(item.filename, item.content_type)
        chip.appendChild(badge)

        const info = document.createElement("div")
        info.className = "chat-attach-chip__info"
        const name = document.createElement("span")
        name.className = "chat-attach-chip__name"
        name.textContent = item.filename
        const size = document.createElement("span")
        size.className = "chat-attach-chip__size"
        size.textContent = this.formatBytes(item.byte_size)
        info.appendChild(name)
        info.appendChild(size)
        chip.appendChild(info)
      }

      const removeBtn = document.createElement("button")
      removeBtn.type = "button"
      removeBtn.className = "chat-attach-chip__remove"
      removeBtn.setAttribute("aria-label", `Remove ${item.filename}`)
      removeBtn.innerHTML = "&times;"
      removeBtn.dataset.fileId = item.id
      removeBtn.dataset.action = "click->chatbot#removePendingFile"
      chip.appendChild(removeBtn)

      container.appendChild(chip)
    })
  }

  fileExtensionBadge(filename, contentType) {
    if (contentType === "application/pdf" || /\.pdf$/i.test(filename || "")) return "PDF"
    if (/\.csv$/i.test(filename || "")) return "CSV"
    if (/\.md$/i.test(filename || "")) return "MD"
    if (/\.rtf$/i.test(filename || "")) return "RTF"
    return "DOC"
  }

  formatBytes(bytes) {
    if (!bytes || bytes < 1024) return `${bytes || 0} B`
    if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`
    return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
  }

  /* --- Send / Stop Mid-Response Controls --- */

  handleActionButton(event) {
    if (this.isSending) {
      event.preventDefault()
      this.stopGenerating()
    }
  }

  stopGenerating() {
    this.abortActiveRequest()
    this.clearAnimations()

    const ctx = this.activeGeneration
    this.activeGeneration = null

    if (ctx) {
      ctx.thinkBox.classList.remove("is-thinking")
      if (ctx.prose) {
        ctx.prose.classList.remove("is-streaming")
      }

      const partialText = ctx.prose ? ctx.prose.textContent.trim() : ""
      if (partialText.length > 0) {
        ctx.thinkLine.textContent = "Stopped"
        const stoppedNote = document.createElement("p")
        stoppedNote.className = "chat-muted-line"
        stoppedNote.textContent = "Response stopped."
        ctx.replyEl.appendChild(stoppedNote)
        if (ctx.meta) this.revealBlock(ctx.meta)
      } else {
        ctx.thinkLine.textContent = "Response cancelled"
      }
    }

    this.setGenerating(false)
    if (this.hasInputTarget) this.inputTarget.focus()
  }

  usePrompt(event) {
    event.preventDefault()
    const prompt = event.currentTarget.dataset.prompt
    if (!prompt) return
    this.sendQuestion(prompt)
  }

  onInput() {
    this.autoResize()
    this.updateMentionAutocomplete()
    this.syncPromptsVisibility()
  }

  onKeydown(event) {
    if (this.mentionState && this.mentionState.items.length > 0) {
      if (event.key === "ArrowDown") {
        event.preventDefault()
        this.mentionActiveIndex = (this.mentionActiveIndex + 1) % this.mentionState.items.length
        this.renderMentionMenu()
        return
      }
      if (event.key === "ArrowUp") {
        event.preventDefault()
        const len = this.mentionState.items.length
        this.mentionActiveIndex = (this.mentionActiveIndex - 1 + len) % len
        this.renderMentionMenu()
        return
      }
      if (event.key === "Enter" || event.key === "Tab") {
        event.preventDefault()
        const chosen = this.mentionState.items[this.mentionActiveIndex]
        if (chosen) this.applyMention(chosen)
        return
      }
      if (event.key === "Escape") {
        event.preventDefault()
        this.closeMentionMenu()
        return
      }
    }

    if (event.key === "Enter" && !event.shiftKey && !event.isComposing) {
      event.preventDefault()
      if (this.isSending) return
      this.sendQuestion(this.inputTarget.value)
    }
  }

  onSubmit(event) {
    event.preventDefault()
    if (this.isSending) {
      this.stopGenerating()
      return
    }
    this.sendQuestion(this.inputTarget.value)
  }

  async sendQuestion(rawQuestion) {
    if (this.isSending) return
    const question = rawQuestion.toString().trim()
    const filesToSend = [...this.pendingFiles]
    const petsToSend = this.selectedPets()
    const petIdsToSend = [...this.selectedPetIds]

    if (!question && filesToSend.length === 0) {
      this.showError("Ask a question to get a tip")
      return
    }

    this.closeAttachMenu()
    this.closeMentionMenu()
    this.clearError()
    this.setGenerating(true)

    if (this.hasInputTarget) {
      this.inputTarget.value = ""
      this.autoResize()
    }
    this.clearPendingFiles()
    this.clearSelectedPets()
    this.hidePrompts()
    this.element.classList.add("chat-page--active")

    const displayQuestion = question || (filesToSend.length === 1 ? filesToSend[0].filename : `Uploaded ${filesToSend.length} files`)
    const { group, replyEl, thinkBox, thinkLine, thinkList } = this.createPendingTurn(displayQuestion, filesToSend, petsToSend)
    this.threadTarget.appendChild(group)
    this.scrollMessagesToBottom(true)

    this.activeGeneration = { group, replyEl, thinkBox, thinkLine, prose: null, meta: null }

    const startTime = performance.now()
    const pendingSteps = filesToSend.length > 0
      ? [
          "Reading your uploaded files…",
          "Inspecting pet care details & findings…",
          "Checking veterinary guidelines…",
          "Drafting a clear summary…"
        ]
      : petsToSend.length > 0
        ? [
            `Reviewing ${petsToSend.map((p) => p.name).join(" & ")}'s profile…`,
            "Checking care notes & daily routines…",
            "Personalizing veterinary guidance…",
            "Drafting a tailored tip…"
          ]
        : PENDING_STEPS
    let pendingStepIdx = 0
    thinkLine.textContent = pendingSteps[0]
    this.pendingInterval = window.setInterval(() => {
      pendingStepIdx = Math.min(pendingStepIdx + 1, pendingSteps.length - 1)
      thinkLine.textContent = pendingSteps[pendingStepIdx]
    }, 520)

    this.abortController = new window.AbortController()

    try {
      const csrfToken = document.querySelector('meta[name="csrf-token"]')?.content || ""
      const historyPayload = this.conversationHistory()
      let requestOptions

      if (filesToSend.length > 0) {
        const formData = new window.FormData()
        formData.append("question", question)
        formData.append("history", JSON.stringify(historyPayload))
        if (petIdsToSend.length > 0) {
          formData.append("pet_ids", JSON.stringify(petIdsToSend))
        }
        filesToSend.forEach((item) => {
          formData.append("attachments[]", item.file, item.filename)
        })
        requestOptions = {
          method: "POST",
          signal: this.abortController.signal,
          headers: {
            Accept: "application/json",
            "X-CSRF-Token": csrfToken
          },
          body: formData
        }
      } else {
        const payload = {
          question,
          history: historyPayload
        }
        if (petIdsToSend.length > 0) payload.pet_ids = petIdsToSend
        requestOptions = {
          method: "POST",
          signal: this.abortController.signal,
          headers: {
            "Content-Type": "application/json",
            Accept: "application/json",
            "X-CSRF-Token": csrfToken
          },
          body: JSON.stringify(payload)
        }
      }

      const response = await window.fetch(this.endpointValue || "/chatbot", requestOptions)

      const data = await response.json()
      window.clearInterval(this.pendingInterval)
      this.pendingInterval = null
      this.abortController = null

      if (!this.isSending) return

      if (!response.ok) {
        group.remove()
        if (filesToSend.length > 0) {
          this.pendingFiles = filesToSend
        }
        if (petIdsToSend.length > 0) {
          this.selectedPetIds = petIdsToSend
        }
        this.renderPendingAttachments()
        if (this.threadTarget.children.length === 0) {
          this.element.classList.remove("chat-page--active")
          this.syncPromptsVisibility()
        }
        this.showError(data.error || "Something went wrong. Please try again.")
        this.activeGeneration = null
        this.setGenerating(false)
        return
      }

      const elapsedSeconds = Math.max(1, Math.round((performance.now() - startTime) / 1000))
      const steps = Array.isArray(data.steps) ? data.steps : []
      steps.forEach((stepText) => {
        const li = document.createElement("li")
        li.className = "chat-think__step"
        li.textContent = stepText
        thinkList.appendChild(li)
      })

      this.recordTurnInThread(data)
      this.animateTurnAnswer({ replyEl, thinkBox, thinkLine, data, elapsedSeconds })
    } catch (error) {
      window.clearInterval(this.pendingInterval)
      this.pendingInterval = null
      this.abortController = null

      if (error && error.name === "AbortError") return

      group.remove()
      if (filesToSend.length > 0) {
        this.pendingFiles = filesToSend
      }
      if (petIdsToSend.length > 0) {
        this.selectedPetIds = petIdsToSend
      }
      this.renderPendingAttachments()
      if (this.threadTarget.children.length === 0) {
        this.element.classList.remove("chat-page--active")
        this.syncPromptsVisibility()
      }
      this.showError("Unable to reach Pet Tips right now. Please try again.")
      this.activeGeneration = null
      this.setGenerating(false)
    }
  }

  createPendingTurn(question, attachments = [], pets = []) {
    const group = document.createElement("div")
    group.className = "chat-turn-group"

    const userRow = document.createElement("div")
    userRow.className = "chat-user-row"
    const userCol = document.createElement("div")
    userCol.className = "chat-user-col"

    const attachEl = this.buildUserAttachmentsElement(attachments, pets)
    if (attachEl) userCol.appendChild(attachEl)

    const userPill = document.createElement("div")
    userPill.className = "chat-user-pill chat-user-pill--entering"
    this.fillWithMentions(userPill, question)
    userCol.appendChild(userPill)
    userRow.appendChild(userCol)
    group.appendChild(userRow)

    const replyEl = document.createElement("div")
    replyEl.className = "chat-reply"
    replyEl.id = "chatbot-answer"

    const thinkBox = document.createElement("div")
    thinkBox.className = "chat-think is-thinking"

    const thinkLine = document.createElement("button")
    thinkLine.type = "button"
    thinkLine.className = "chat-think__line"
    thinkLine.setAttribute("aria-expanded", "false")
    thinkLine.textContent = PENDING_STEPS[0]
    thinkLine.addEventListener("click", () => {
      const expanded = thinkBox.classList.toggle("is-expanded")
      thinkLine.setAttribute("aria-expanded", expanded ? "true" : "false")
    })

    const thinkList = document.createElement("ol")
    thinkList.className = "chat-think__list"

    thinkBox.appendChild(thinkLine)
    thinkBox.appendChild(thinkList)
    replyEl.appendChild(thinkBox)
    group.appendChild(replyEl)

    return { group, replyEl, thinkBox, thinkLine, thinkList }
  }

  animateTurnAnswer({ replyEl, thinkBox, thinkLine, data, elapsedSeconds }) {
    const reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const steps = Array.isArray(data.steps) ? data.steps : []

    if (!data.live) {
      const saved = document.createElement("p")
      saved.className = "chat-muted-line"
      saved.id = "chatbot-saved-note"
      saved.textContent = "Live tips are unavailable right now, so here's a saved tip."
      replyEl.appendChild(saved)
    }

    const prose = document.createElement("div")
    prose.className = "chat-prose chat-prose--stream"
    replyEl.appendChild(prose)

    // Cards and the footer stay out of the layout (hidden) until the text has streamed in.
    // Invisible-but-present, a tall card made "scroll to bottom" jump into blank space mid-answer.
    const visualsWrap = this.buildVisualsBlock(data.visuals)
    if (visualsWrap) {
      visualsWrap.classList.add(reducedMotion ? "is-revealed" : "is-pending")
      visualsWrap.hidden = !reducedMotion
      replyEl.appendChild(visualsWrap)
    }

    const meta = this.buildTurnMeta(data)
    meta.classList.add(reducedMotion ? "is-revealed" : "is-pending")
    meta.hidden = !reducedMotion
    replyEl.appendChild(meta)

    if (this.activeGeneration) {
      this.activeGeneration.prose = prose
      this.activeGeneration.meta = meta
    }

    if (reducedMotion) {
      thinkBox.classList.remove("is-thinking")
      thinkLine.textContent = `Thought for ${elapsedSeconds}s`
      this.fillStaticProse(prose, data.answer)
      this.activeGeneration = null
      this.setGenerating(false)
      this.scrollMessagesToBottom(true)
      return
    }

    let delay = 0
    steps.slice(0, 3).forEach((stepLabel) => {
      this.schedule(() => {
        thinkLine.textContent = `${stepLabel}…`
      }, delay)
      delay += 140
    })

    this.schedule(() => {
      thinkBox.classList.remove("is-thinking")
      thinkLine.textContent = `Thought for ${elapsedSeconds}s`
      prose.classList.add("is-streaming")
      this.streamInto(prose, data.answer, () => {
        prose.classList.remove("is-streaming")
        if (visualsWrap) this.revealBlock(visualsWrap)
        this.revealBlock(meta)
        this.activeGeneration = null
        this.setGenerating(false)
        if (visualsWrap) {
          this.scrollToShow(visualsWrap)
        } else {
          this.scrollMessagesToBottom(true)
        }
      })
    }, delay)
  }

  /* --- SSR Initial Response Fallback Animation --- */

  startServerResponseSequence() {
    const reducedMotion = window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches
    const rawText = (this.sourceTextTarget.textContent || "").trim()
    if (reducedMotion || !rawText) {
      if (this.hasThinkingSummaryTarget) this.thinkingSummaryTarget.textContent = "Thought for 1s"
      if (this.hasPostStreamTarget) this.postStreamTarget.classList.add("is-revealed")
      return
    }

    this.sourceTextTarget.hidden = true
    this.streamOutputTarget.hidden = false
    this.streamOutputTarget.innerHTML = ""
    this.streamOutputTarget.classList.add("is-streaming")
    if (this.hasPostStreamTarget) this.postStreamTarget.classList.add("is-pending")
    if (this.hasThinkingBoxTarget) this.thinkingBoxTarget.classList.add("is-thinking")

    let elapsed = 0
    this.thinkingStepTargets.forEach((step) => {
      this.schedule(() => {
        if (this.hasThinkingSummaryTarget) {
          this.thinkingSummaryTarget.textContent = `${step.dataset.stepLabel}…`
        }
      }, elapsed)
      elapsed += 140
    })

    this.schedule(() => {
      if (this.hasThinkingBoxTarget) this.thinkingBoxTarget.classList.remove("is-thinking")
      if (this.hasThinkingSummaryTarget) this.thinkingSummaryTarget.textContent = "Thought for 1s"
      this.streamInto(this.streamOutputTarget, rawText, () => {
        this.streamOutputTarget.classList.remove("is-streaming")
        if (this.hasPostStreamTarget) {
          this.postStreamTarget.classList.remove("is-pending")
          this.postStreamTarget.classList.add("is-revealed")
        }
      })
    }, elapsed)
  }

  /* --- Smooth requestAnimationFrame Word-by-Word Blur-to-Sharp Streamer --- */

  streamInto(container, rawText, onDone) {
    const paragraphs = rawText.split(/\n{2,}/).map((p) => p.trim()).filter(Boolean)
    const tokens = []
    paragraphs.forEach((para, pIdx) => {
      if (pIdx > 0) tokens.push({ type: "para", pause: 90 })
      const lines = para.split(/\n/)
      lines.forEach((line, lIdx) => {
        if (lIdx > 0) tokens.push({ type: "br", pause: 55 })
        line.trim().split(/\s+/).filter(Boolean).forEach((word, wIdx) => {
          let pause = 0
          if (/[.!?]["”']?$/.test(word)) pause = 80
          else if (/[,;:]["”']?$/.test(word)) pause = 36
          tokens.push({ type: "word", value: wIdx === 0 ? word : ` ${word}`, pause })
        })
      })
    })

    let currentP = document.createElement("p")
    container.appendChild(currentP)

    const baseInterval = tokens.length > 55 ? 24 : 32
    let index = 0
    let nextEmitAt = performance.now()

    const step = (now) => {
      if (index >= tokens.length) {
        this.schedule(onDone, 200)
        return
      }

      if (now >= nextEmitAt) {
        const token = tokens[index]
        index += 1

        if (token.type === "para") {
          currentP = document.createElement("p")
          container.appendChild(currentP)
        } else if (token.type === "br") {
          currentP.appendChild(document.createElement("br"))
        } else {
          const span = document.createElement("span")
          span.className = "chat-word"
          span.textContent = token.value
          currentP.appendChild(span)
        }

        if (index % 4 === 0) this.scrollMessagesToBottom(false)
        nextEmitAt = now + baseInterval + token.pause
      }

      const id = window.requestAnimationFrame(step)
      this.rafIds.push(id)
    }

    const id = window.requestAnimationFrame(step)
    this.rafIds.push(id)
  }

  /* --- Rich Inline Visuals: Breed Photos & Custom SVG Scientific Charts --- */

  buildVisualsBlock(visuals) {
    const hasAccountCards = visuals && Array.isArray(visuals.account_cards) && visuals.account_cards.length > 0
    const hasUiBlocks = visuals && Array.isArray(visuals.ui_blocks) && visuals.ui_blocks.length > 0
    if (!visuals || (!visuals.media && !visuals.chart && !hasAccountCards && !hasUiBlocks)) return null

    const wrap = document.createElement("div")
    wrap.className = "chat-visuals"

    if (hasAccountCards) {
      visuals.account_cards.forEach((card) => {
        const el = this.buildAccountCard(card)
        if (el) wrap.appendChild(el)
      })
    }
    if (hasUiBlocks) {
      visuals.ui_blocks.forEach((block) => {
        const el = this.buildGenerativeUiBlock(block)
        if (el) wrap.appendChild(el)
      })
    }
    if (visuals.media) {
      wrap.appendChild(this.buildMediaVisual(visuals.media))
    }
    if (visuals.chart) {
      wrap.appendChild(this.buildChartVisual(visuals.chart))
    }
    return wrap
  }

  /* --- Generative AI Visual UI Blocks (Meal Plans, Checklists, Comparisons, Steps, Metrics) --- */

  buildGenerativeUiBlock(block) {
    if (!block || !block.type) return null
    switch (block.type) {
      case "meal_plan":
        return this.buildMealPlanBlock(block)
      case "checklist":
        return this.buildChecklistBlock(block)
      case "comparison":
        return this.buildComparisonBlock(block)
      case "steps":
        return this.buildStepsBlock(block)
      case "metrics":
        return this.buildMetricsBlock(block)
      case "daily_plan":
        return this.buildDailyPlanBlock(block)
      case "feeding_calculator":
        return this.buildFeedingCalculatorBlock(block)
      case "body_condition":
        return this.buildBodyConditionBlock(block)
      case "data_chart":
        return this.buildDataChartBlock(block)
      case "timeline":
        return this.buildTimelineBlock(block)
      case "diagram":
        return this.buildDiagramBlock(block)
      default:
        return null
    }
  }

  appendGenCardFooter(card, block) {
    if (block.source) {
      const src = document.createElement("p")
      src.className = "chat-gen-card__source"
      src.textContent = `Source: ${block.source}`
      card.appendChild(src)
    }
    if (block.caveat) {
      const cav = document.createElement("p")
      cav.className = "chat-gen-card__caveat"
      cav.textContent = block.caveat
      card.appendChild(cav)
    }
  }

  /* 6. Interactive Daily Feeding & Calorie Estimator (Validated Veterinary RER/MER Formulas) */
  buildFeedingCalculatorBlock(block) {
    const isCat = block.species === "cat"
    const card = this.buildGenCardShell(
      "calc",
      block.title || "Interactive daily feeding estimator",
      block.subtitle || (block.pet_name ? `Adjust ${block.pet_name}'s weight, activity, and food density` : null)
    )

    const factors = isCat
      ? [
          { key: "weight_loss", label: "Weight loss / lower energy", mult: 0.9 },
          { key: "neutered_adult", label: "Typical neutered indoor adult", mult: 1.2 },
          { key: "intact_adult", label: "Typical intact adult", mult: 1.4 },
          { key: "active", label: "Active outdoor / playful adult", mult: 1.5 },
          { key: "puppy_kitten", label: "Growing kitten", mult: 2.5 },
          { key: "senior", label: "Senior cat (7+ years)", mult: 1.1 }
        ]
      : [
          { key: "weight_loss", label: "Lower energy / weight loss", mult: 1.0 },
          { key: "neutered_adult", label: "Typical neutered adult", mult: 1.6 },
          { key: "intact_adult", label: "Typical intact adult", mult: 1.8 },
          { key: "active", label: "Active / working adult", mult: 2.0 },
          { key: "puppy_kitten", label: "Growing puppy", mult: 2.5 },
          { key: "senior", label: "Senior dog", mult: 1.3 }
        ]

    let weightLb = Number(block.default_weight_lb) || (isCat ? 10 : 45)
    let lifestyle = block.default_lifestyle || "neutered_adult"
    if (!factors.some((f) => f.key === lifestyle)) lifestyle = "neutered_adult"
    let kcalPerCup = Number(block.default_kcal_per_cup) || (isCat ? 360 : 380)

    const minLb = Number(block.min_weight_lb) || 4
    const maxLb = Number(block.max_weight_lb) || (isCat ? 28 : 160)

    // Big Apple Health tabular readouts
    const readout = document.createElement("div")
    readout.className = "chat-calc-readout"

    const kcalBox = document.createElement("div")
    kcalBox.className = "chat-calc-stat"
    const kcalLabel = document.createElement("span")
    kcalLabel.className = "chat-calc-stat__label"
    kcalLabel.textContent = "Estimated daily energy"
    const kcalVal = document.createElement("strong")
    kcalVal.className = "chat-calc-stat__val"
    const kcalUnit = document.createElement("span")
    kcalUnit.className = "chat-calc-stat__unit"
    kcalUnit.textContent = "kcal / day"
    kcalBox.append(kcalLabel, kcalVal, kcalUnit)

    const cupBox = document.createElement("div")
    cupBox.className = "chat-calc-stat"
    const cupLabel = document.createElement("span")
    cupLabel.className = "chat-calc-stat__label"
    cupLabel.textContent = "Estimated food portion"
    const cupVal = document.createElement("strong")
    cupVal.className = "chat-calc-stat__val"
    const cupUnit = document.createElement("span")
    cupUnit.className = "chat-calc-stat__unit"
    cupUnit.textContent = "cups / day"
    cupBox.append(cupLabel, cupVal, cupUnit)

    readout.append(kcalBox, cupBox)
    card.appendChild(readout)

    // Weight slider control
    const weightGroup = document.createElement("div")
    weightGroup.className = "chat-calc-field"
    const weightHead = document.createElement("div")
    weightHead.className = "chat-calc-field__head"
    const weightLbl = document.createElement("label")
    weightLbl.className = "chat-calc-field__label"
    weightLbl.textContent = block.pet_name ? `${block.pet_name}'s weight` : `${isCat ? "Cat" : "Dog"}'s weight`
    const weightNum = document.createElement("span")
    weightNum.className = "chat-calc-field__val"
    weightHead.append(weightLbl, weightNum)

    const slider = document.createElement("input")
    slider.type = "range"
    slider.className = "chat-calc-slider"
    slider.min = String(minLb)
    slider.max = String(maxLb)
    slider.step = isCat ? "0.5" : "1"
    slider.value = String(weightLb)
    slider.setAttribute("aria-label", weightLbl.textContent)
    weightGroup.append(weightHead, slider)
    card.appendChild(weightGroup)

    // Lifestyle radio list
    const radioName = `chat-calc-life-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`
    const lifeGroup = document.createElement("fieldset")
    lifeGroup.className = "chat-calc-radios"
    const legend = document.createElement("legend")
    legend.className = "chat-calc-field__label"
    legend.textContent = `${isCat ? "Cat" : "Dog"}'s lifestyle`
    lifeGroup.appendChild(legend)

    factors.forEach((opt) => {
      const lbl = document.createElement("label")
      lbl.className = "chat-calc-radio"
      const input = document.createElement("input")
      input.type = "radio"
      input.name = radioName
      input.value = opt.key
      input.checked = opt.key === lifestyle
      input.addEventListener("change", () => {
        if (input.checked) {
          lifestyle = opt.key
          recompute()
        }
      })
      const text = document.createElement("span")
      text.textContent = opt.label
      lbl.append(input, text)
      lifeGroup.appendChild(lbl)
    })
    card.appendChild(lifeGroup)

    // Energy density input
    const densityGroup = document.createElement("div")
    densityGroup.className = "chat-calc-field"
    const densityLbl = document.createElement("label")
    densityLbl.className = "chat-calc-field__label"
    densityLbl.textContent = "Food energy density (kcal per cup)"
    const densityInput = document.createElement("input")
    densityInput.type = "number"
    densityInput.className = "chat-calc-number"
    densityInput.min = "150"
    densityInput.max = "700"
    densityInput.step = "10"
    densityInput.value = String(kcalPerCup)
    densityInput.setAttribute("aria-label", "Food energy density (kcal per cup)")
    densityGroup.append(densityLbl, densityInput)
    card.appendChild(densityGroup)

    const recompute = () => {
      const weightKg = weightLb * 0.45359237
      const rer = 70 * Math.pow(weightKg, 0.75)
      const factor = (factors.find((f) => f.key === lifestyle) || factors[1]).mult
      const dailyKcal = Math.round(rer * factor)
      const safeDensity = Math.max(150, Math.min(700, Number(kcalPerCup) || 380))
      const cups = (dailyKcal / safeDensity).toFixed(1)

      kcalVal.textContent = dailyKcal.toLocaleString()
      cupVal.textContent = cups
      weightNum.textContent = `${isCat ? Number(weightLb).toFixed(1).replace(/\.0$/, "") : Math.round(weightLb)} lb`
    }

    slider.addEventListener("input", () => {
      weightLb = parseFloat(slider.value)
      recompute()
    })
    densityInput.addEventListener("input", () => {
      kcalPerCup = parseFloat(densityInput.value) || 380
      recompute()
    })
    recompute()

    this.appendGenCardFooter(card, block)
    return card
  }

  /* 7. Interactive Body Condition Score (BCS 1-9) Visual Reference */
  buildBodyConditionBlock(block) {
    const isCat = block.species === "cat"
    const card = this.buildGenCardShell(
      "bcs",
      block.title || `Understanding your ${isCat ? "cat" : "dog"}'s body condition`,
      block.assessment || block.subtitle
    )

    const categories = [
      {
        key: "under",
        label: "Underweight",
        range: "BCS 1 to 3",
        desc: "Prominent ribs, spine, and hip bones with minimal body fat.",
        scores: [1, 2, 3],
        tone: "warn"
      },
      {
        key: "ideal",
        label: "Ideal",
        range: "BCS 4 to 5",
        desc: "Ribs easily felt without excess fat; visible waist and tummy tuck.",
        scores: [4, 5],
        tone: "good"
      },
      {
        key: "over",
        label: "Overweight",
        range: "BCS 6 to 9",
        desc: "Ribs hard to feel under fat layer; waist absent or rounded belly.",
        scores: [6, 7, 8, 9],
        tone: "danger"
      }
    ]

    const scoreDetails = {
      1: "Emaciated: ribs, vertebrae, and pelvic bones visible from a distance; no discernible fat.",
      2: "Very thin: ribs and spine easily visible; severe abdominal tuck; minimal muscle loss.",
      3: "Thin: ribs easily felt and faintly visible; obvious waist behind ribs and tucked belly.",
      4: "Lean ideal: ribs easily felt with very thin fat cover; clear waist and neat tuck.",
      5: "Ideal: ribs palpable under a light fat layer; smooth waist from above and gentle abdominal tuck.",
      6: "Slightly above ideal: ribs felt with slight fat covering; waist visible but less pronounced.",
      7: "Heavy: ribs difficult to feel under thick fat layer; noticeable fat over lower back and tail base.",
      8: "Obese: ribs not palpable under heavy fat cover; no waist and clear abdominal rounding.",
      9: "Severely obese: massive fat deposits over chest, spine, and tail base; distended abdomen."
    }

    let activeScore = Number(block.highlight_score) || 5

    const grid = document.createElement("div")
    grid.className = "chat-bcs-grid"
    const catEls = {}

    categories.forEach((cat) => {
      const tile = document.createElement("button")
      tile.type = "button"
      tile.className = `chat-bcs-tile chat-bcs-tile--${cat.tone}`
      tile.addEventListener("click", () => {
        activeScore = cat.scores[Math.floor(cat.scores.length / 2)]
        syncBcs()
      })

      const art = document.createElement("div")
      art.className = "chat-bcs-tile__art"
      art.innerHTML = this.bcsSilhouetteSvg(isCat ? "cat" : "dog", cat.key)
      tile.appendChild(art)

      const titleRow = document.createElement("div")
      titleRow.className = "chat-bcs-tile__head"
      const title = document.createElement("strong")
      title.className = "chat-bcs-tile__title"
      title.textContent = cat.label
      const range = document.createElement("span")
      range.className = "chat-bcs-tile__range"
      range.textContent = cat.range
      titleRow.append(title, range)
      tile.appendChild(titleRow)

      const desc = document.createElement("p")
      desc.className = "chat-bcs-tile__desc"
      desc.textContent = cat.desc
      tile.appendChild(desc)

      catEls[cat.key] = tile
      grid.appendChild(tile)
    })
    card.appendChild(grid)

    // Interactive 1-9 scale selector
    const scaleRow = document.createElement("div")
    scaleRow.className = "chat-bcs-scale"
    scaleRow.setAttribute("role", "group")
    scaleRow.setAttribute("aria-label", "Body condition score scale 1 to 9")
    const scaleBtns = []
    for (let s = 1; s <= 9; s += 1) {
      const btn = document.createElement("button")
      btn.type = "button"
      btn.className = "chat-bcs-score-btn"
      btn.textContent = String(s)
      btn.dataset.score = String(s)
      btn.addEventListener("click", () => {
        activeScore = s
        syncBcs()
      })
      scaleBtns.push(btn)
      scaleRow.appendChild(btn)
    }
    card.appendChild(scaleRow)

    const detailBox = document.createElement("p")
    detailBox.className = "chat-bcs-detail"
    card.appendChild(detailBox)

    const syncBcs = () => {
      const catKey = activeScore <= 3 ? "under" : activeScore <= 5 ? "ideal" : "over"
      Object.entries(catEls).forEach(([k, el]) => {
        el.classList.toggle("is-active", k === catKey)
      })
      scaleBtns.forEach((btn) => {
        const isSel = Number(btn.dataset.score) === activeScore
        btn.classList.toggle("is-active", isSel)
        btn.setAttribute("aria-pressed", isSel ? "true" : "false")
      })
      detailBox.textContent = `Score ${activeScore}/9: ${scoreDetails[activeScore]}`
    }
    syncBcs()

    this.appendGenCardFooter(card, block)
    return card
  }

  bcsSilhouetteSvg(species, variant) {
    // Anatomically proportioned side-profile silhouettes (clockwise closed paths, no overlap)
    if (species === "cat") {
      const backY = variant === "over" ? 45 : 49
      const bellyPath = variant === "under"
        ? "C 132 61, 108 60, 86 73"
        : variant === "ideal"
          ? "C 132 71, 108 73, 86 76"
          : "C 132 88, 108 92, 84 82"
      const ribMarks = variant === "under"
        ? '<path d="M98 55v10M106 54v11M114 54v10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" opacity="0.45"/>'
        : ""
      const waistGuide = variant === "ideal"
        ? '<path d="M126 73 Q134 71 142 74" stroke="var(--accent-primary)" stroke-width="2" stroke-linecap="round" opacity="0.7"/>'
        : ""
      return `
        <svg viewBox="0 0 220 120" fill="none" class="chat-bcs-svg" aria-hidden="true">
          <path d="M 38 35 C 34 32, 36 25, 44 23 L 49 11 L 56 20 C 59 19, 62 19, 64 20 L 69 11 L 71 25 C 75 30, 77 38, 82 44 C 102 ${backY}, 136 ${backY}, 158 51 C 168 53, 172 64, 166 78 L 160 105 L 151 105 L 154 83 L 146 75 ${bellyPath} L 79 81 L 76 105 L 67 105 L 68 76 C 62 71, 59 60, 58 48 C 52 46, 46 43, 41 41 C 37 40, 36 37, 38 35 Z"
                fill="currentColor" fill-opacity="0.16" stroke="currentColor" stroke-width="2.1" stroke-linejoin="round"/>
          <path d="M 162 54 C 180 48, 192 26, 180 18 C 174 14, 170 20, 174 24"
                stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/>
          <circle cx="46" cy="29" r="1.6" fill="currentColor"/>
          ${ribMarks}${waistGuide}
        </svg>
      `
    }

    const backY = variant === "over" ? 43 : variant === "under" ? 49 : 47
    const chestY = variant === "over" ? 80 : 75
    const bellyPath = variant === "under"
      ? "C 138 61, 114 58, 92 75"
      : variant === "ideal"
        ? "C 138 71, 116 74, 92 77"
        : "C 138 89, 112 93, 90 83"
    const ribMarks = variant === "under"
      ? '<path d="M98 54v14M106 53v14M114 53v13" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" opacity="0.45"/>'
      : ""
    const contourHint = variant === "over"
      ? '<path d="M104 86 Q124 91 142 84" stroke="var(--status-danger)" stroke-width="2" stroke-linecap="round" stroke-dasharray="3 3" opacity="0.7"/>'
      : variant === "ideal"
        ? '<path d="M116 74 Q132 71 146 74" stroke="var(--accent-primary)" stroke-width="2" stroke-linecap="round" opacity="0.75"/>'
        : ""
    return `
      <svg viewBox="0 0 220 120" fill="none" class="chat-bcs-svg" aria-hidden="true">
        <path d="M 28 36 C 24 34, 25 28, 32 27 L 44 25 C 48 18, 56 16, 63 20 C 70 24, 75 34, 84 43 C 108 ${backY}, 142 ${backY}, 166 50 C 175 53, 178 65, 172 79 L 175 92 L 166 108 L 157 108 L 162 91 L 154 78 L 148 75 ${bellyPath} C 86 ${chestY}, 82 78, 80 82 L 77 108 L 68 108 L 70 76 C 63 70, 60 58, 56 47 C 48 45, 42 43, 35 42 C 29 41, 27 38, 28 36 Z"
              fill="currentColor" fill-opacity="0.16" stroke="currentColor" stroke-width="2.1" stroke-linejoin="round"/>
        <path d="M 55 24 C 48 30, 48 41, 53 45 C 58 46, 62 39, 61 29"
              fill="currentColor" fill-opacity="0.22" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round"/>
        <path d="M 169 52 C 183 56, 193 68, 196 80"
              stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/>
        <circle cx="46" cy="28" r="1.7" fill="currentColor"/>
        ${ribMarks}${contourHint}
      </svg>
    `
  }

  /* 8. Apple Health-Style Interactive Data Chart (Line, Bar, Range + Optional Reference Band) */
  buildDataChartBlock(block) {
    const card = this.buildGenCardShell("chart", block.title, block.subtitle)
    const points = Array.isArray(block.points) ? block.points : []
    if (points.length < 2) return null

    const unit = block.unit ? ` ${block.unit}` : ""
    const readout = document.createElement("div")
    readout.className = "chat-dchart-readout"
    const readoutLabel = document.createElement("span")
    readoutLabel.className = "chat-dchart-readout__label"
    const readoutVal = document.createElement("strong")
    readoutVal.className = "chat-dchart-readout__val"
    const readoutDetail = document.createElement("span")
    readoutDetail.className = "chat-dchart-readout__detail"
    readout.append(readoutLabel, readoutVal, readoutDetail)

    const selectPoint = (pt) => {
      readoutLabel.textContent = pt.label
      readoutVal.textContent = pt.display || (pt.min != null && pt.max != null ? `${pt.min} to ${pt.max}${unit}` : `${pt.value}${unit}`)
      readoutDetail.textContent = pt.detail || ""
    }
    selectPoint(points[points.length - 1])
    card.appendChild(readout)

    if (block.chart_kind === "line") {
      const width = 560
      const height = 190
      const padL = 38
      const padR = 16
      const padT = 16
      const padB = 28
      const plotW = width - padL - padR
      const plotH = height - padT - padB
      const vals = points.map((p) => Number(p.value) || 0)
      if (block.reference_band) {
        vals.push(Number(block.reference_band.min), Number(block.reference_band.max))
      }
      const minV = Math.min(0, ...vals)
      const maxV = Math.max(...vals, 1) * 1.1
      const yFor = (v) => padT + plotH - ((v - minV) / (maxV - minV)) * plotH
      const xFor = (i) => padL + (plotW * i) / (points.length - 1)

      const svgNs = "http://www.w3.org/2000/svg"
      const svg = document.createElementNS(svgNs, "svg")
      svg.setAttribute("viewBox", `0 0 ${width} ${height}`)
      svg.setAttribute("class", "chat-dchart-svg")

      // Optional shaded reference range band
      if (block.reference_band) {
        const yTop = yFor(block.reference_band.max)
        const yBot = yFor(block.reference_band.min)
        const band = document.createElementNS(svgNs, "rect")
        band.setAttribute("x", padL)
        band.setAttribute("y", yTop)
        band.setAttribute("width", plotW)
        band.setAttribute("height", Math.max(2, yBot - yTop))
        band.setAttribute("class", "chat-dchart-ref-band")
        svg.appendChild(band)
      }

      // Subtle horizontal gridlines
      for (let g = 0; g <= 3; g += 1) {
        const val = minV + ((maxV - minV) * g) / 3
        const y = yFor(val)
        const line = document.createElementNS(svgNs, "line")
        line.setAttribute("x1", padL)
        line.setAttribute("x2", width - padR)
        line.setAttribute("y1", y)
        line.setAttribute("y2", y)
        line.setAttribute("class", "chat-svg-grid")
        svg.appendChild(line)

        const lbl = document.createElementNS(svgNs, "text")
        lbl.setAttribute("x", padL - 6)
        lbl.setAttribute("y", y + 3)
        lbl.setAttribute("text-anchor", "end")
        lbl.setAttribute("class", "chat-svg-axis")
        lbl.textContent = String(Math.round(val))
        svg.appendChild(lbl)
      }

      // Line path
      const d = points.map((p, i) => `${i === 0 ? "M" : "L"}${xFor(i).toFixed(1)},${yFor(Number(p.value) || 0).toFixed(1)}`).join(" ")
      const path = document.createElementNS(svgNs, "path")
      path.setAttribute("d", d)
      path.setAttribute("class", "chat-svg-line chat-svg-line--accent")
      svg.appendChild(path)

      // Interactive points + x labels
      points.forEach((p, i) => {
        const cx = xFor(i)
        const cy = yFor(Number(p.value) || 0)

        const xLbl = document.createElementNS(svgNs, "text")
        xLbl.setAttribute("x", cx)
        xLbl.setAttribute("y", height - 6)
        xLbl.setAttribute("text-anchor", "middle")
        xLbl.setAttribute("class", "chat-svg-axis")
        xLbl.textContent = p.label
        svg.appendChild(xLbl)

        const dot = document.createElementNS(svgNs, "circle")
        dot.setAttribute("cx", cx)
        dot.setAttribute("cy", cy)
        dot.setAttribute("r", "5")
        dot.setAttribute("class", "chat-dchart-dot")
        dot.setAttribute("tabindex", "0")
        dot.setAttribute("role", "button")
        dot.setAttribute("aria-label", `${p.label}: ${p.display || `${p.value}${unit}`}`)
        dot.addEventListener("mouseenter", () => selectPoint(p))
        dot.addEventListener("click", () => selectPoint(p))
        dot.addEventListener("focus", () => selectPoint(p))
        svg.appendChild(dot)
      })

      card.appendChild(svg)
      if (block.reference_band && block.reference_band.label) {
        const refNote = document.createElement("p")
        refNote.className = "chat-dchart-ref-note"
        refNote.textContent = `Shaded band: ${block.reference_band.label} (${block.reference_band.min} to ${block.reference_band.max}${unit})`
        card.appendChild(refNote)
      }
    } else {
      // Bar or range chart
      const maxVal = Math.max(...points.map((p) => Number(p.max ?? p.value) || 0), 1)
      const list = document.createElement("div")
      list.className = "chat-bars"
      points.forEach((pt) => {
        const row = document.createElement("button")
        row.type = "button"
        row.className = "chat-bar-row chat-bar-row--interactive"
        row.addEventListener("click", () => selectPoint(pt))
        row.addEventListener("mouseenter", () => selectPoint(pt))

        const meta = document.createElement("div")
        meta.className = "chat-bar-row__meta"
        const lbl = document.createElement("span")
        lbl.className = "chat-bar-row__label"
        lbl.textContent = pt.label
        const val = document.createElement("span")
        val.className = "chat-bar-row__val"
        val.textContent = pt.display || (pt.min != null && pt.max != null ? `${pt.min} to ${pt.max}${unit}` : `${pt.value}${unit}`)
        meta.append(lbl, val)

        const track = document.createElement("div")
        track.className = "chat-bar-row__track"
        const fill = document.createElement("div")
        fill.className = `chat-bar-row__fill chat-bar-row__fill--${pt.tone || "accent"}`
        if (block.chart_kind === "range" && pt.min != null && pt.max != null) {
          const leftPct = Math.max(0, Math.min(92, (Number(pt.min) / maxVal) * 100))
          const widthPct = Math.max(6, ((Number(pt.max) - Number(pt.min)) / maxVal) * 100)
          fill.style.marginLeft = `${leftPct.toFixed(1)}%`
          fill.style.width = `${Math.min(widthPct, 100 - leftPct).toFixed(1)}%`
        } else {
          const pct = Math.max(6, Math.min(100, ((Number(pt.value) || 0) / maxVal) * 100))
          fill.style.width = `${pct.toFixed(1)}%`
        }
        track.appendChild(fill)
        row.append(meta, track)
        list.appendChild(row)
      })
      card.appendChild(list)
    }

    this.appendGenCardFooter(card, block)
    return card
  }

  /* 9. Developmental, Vaccination, Recovery, or Food-Transition Timeline */
  buildTimelineBlock(block) {
    const card = this.buildGenCardShell("timeline", block.title, block.subtitle)
    const milestones = Array.isArray(block.milestones) ? block.milestones : []
    if (milestones.length === 0) return null

    const ol = document.createElement("ol")
    ol.className = "chat-gen-timeline"
    milestones.forEach((m) => {
      const li = document.createElement("li")
      li.className = `chat-gen-timeline__item chat-gen-timeline__item--${m.tone || "info"}`

      const marker = document.createElement("span")
      marker.className = "chat-gen-timeline__marker"
      marker.textContent = m.marker || ""

      const dot = document.createElement("span")
      dot.className = "chat-gen-timeline__dot"
      dot.setAttribute("aria-hidden", "true")

      const body = document.createElement("div")
      body.className = "chat-gen-timeline__body"
      const title = document.createElement("strong")
      title.className = "chat-gen-timeline__title"
      title.textContent = m.title || ""
      body.appendChild(title)
      if (m.detail) {
        const det = document.createElement("p")
        det.className = "chat-gen-timeline__detail"
        det.textContent = m.detail
        body.appendChild(det)
      }

      li.append(marker, dot, body)
      ol.appendChild(li)
    })
    card.appendChild(ol)
    this.appendGenCardFooter(card, block)
    return card
  }

  /* 10. Constrained Declarative Educational Diagram Engine with Interactive Hotspots */
  buildDiagramBlock(block) {
    const card = this.buildGenCardShell("diagram", block.title, block.subtitle)
    const elements = Array.isArray(block.elements) ? block.elements : []
    const hotspots = Array.isArray(block.hotspots) ? block.hotspots : []
    if (elements.length === 0 && hotspots.length === 0) return null

    const w = Number(block.width) || 600
    const h = Number(block.height) || 320
    const stage = document.createElement("div")
    stage.className = "chat-diagram-stage"

    const svgNs = "http://www.w3.org/2000/svg"
    const svg = document.createElementNS(svgNs, "svg")
    svg.setAttribute("viewBox", `0 0 ${w} ${h}`)
    svg.setAttribute("class", "chat-diagram-svg")

    elements.forEach((el) => {
      const toneClass = `chat-diag-tone--${el.tone || "info"}${el.fill ? " is-filled" : ""}`
      let node = null
      if (el.kind === "rect") {
        node = document.createElementNS(svgNs, "rect")
        node.setAttribute("x", el.x)
        node.setAttribute("y", el.y)
        node.setAttribute("width", el.w)
        node.setAttribute("height", el.h)
        node.setAttribute("rx", el.rx || 8)
      } else if (el.kind === "circle") {
        node = document.createElementNS(svgNs, "circle")
        node.setAttribute("cx", el.x)
        node.setAttribute("cy", el.y)
        node.setAttribute("r", el.r)
      } else if (el.kind === "ellipse") {
        node = document.createElementNS(svgNs, "ellipse")
        node.setAttribute("cx", el.x)
        node.setAttribute("cy", el.y)
        node.setAttribute("rx", el.rx)
        node.setAttribute("ry", el.ry)
      } else if (el.kind === "line" || el.kind === "arrow") {
        node = document.createElementNS(svgNs, "line")
        node.setAttribute("x1", el.x)
        node.setAttribute("y1", el.y)
        node.setAttribute("x2", el.x2)
        node.setAttribute("y2", el.y2)
      } else if (el.kind === "path") {
        node = document.createElementNS(svgNs, "path")
        node.setAttribute("d", el.d)
      } else if (el.kind === "text") {
        node = document.createElementNS(svgNs, "text")
        node.setAttribute("x", el.x)
        node.setAttribute("y", el.y)
        node.setAttribute("class", `chat-diag-label ${toneClass}`)
        node.textContent = el.text || ""
        svg.appendChild(node)
        return
      }
      if (node) {
        node.setAttribute("class", `chat-diag-shape ${toneClass}`)
        svg.appendChild(node)
      }
    })
    stage.appendChild(svg)

    // Interactive hotspot pins positioned cleanly by percentage of viewBox
    const callout = document.createElement("div")
    callout.className = "chat-diagram-callout"
    const calloutTitle = document.createElement("strong")
    calloutTitle.className = "chat-diagram-callout__title"
    const calloutDetail = document.createElement("p")
    calloutDetail.className = "chat-diagram-callout__detail"
    callout.append(calloutTitle, calloutDetail)

    if (hotspots.length > 0) {
      const pins = []
      const activatePin = (idx) => {
        const hs = hotspots[idx]
        if (!hs) return
        pins.forEach((p, i) => {
          p.classList.toggle("is-active", i === idx)
          p.setAttribute("aria-pressed", i === idx ? "true" : "false")
        })
        calloutTitle.textContent = hs.title || hs.label
        calloutDetail.textContent = hs.detail || ""
      }

      hotspots.forEach((hs, idx) => {
        const pin = document.createElement("button")
        pin.type = "button"
        pin.className = `chat-diagram-pin chat-diagram-pin--${hs.tone || "accent"}`
        pin.style.left = `${((Number(hs.x) / w) * 100).toFixed(2)}%`
        pin.style.top = `${((Number(hs.y) / h) * 100).toFixed(2)}%`
        pin.setAttribute("aria-label", hs.label)
        pin.textContent = String(idx + 1)
        pin.addEventListener("click", () => activatePin(idx))
        pins.push(pin)
        stage.appendChild(pin)
      })
      activatePin(0)
    }

    card.appendChild(stage)
    if (hotspots.length > 0) card.appendChild(callout)
    this.appendGenCardFooter(card, block)
    return card
  }

  buildGenCardShell(modifier, titleText, subtitleText) {
    const card = document.createElement("section")
    card.className = `chat-gen-card chat-gen-card--${modifier}`

    if (titleText || subtitleText) {
      const head = document.createElement("div")
      head.className = "chat-gen-card__head"
      if (titleText) {
        const h3 = document.createElement("h3")
        h3.className = "chat-gen-card__title"
        h3.textContent = titleText
        head.appendChild(h3)
      }
      if (subtitleText) {
        const p = document.createElement("p")
        p.className = "chat-gen-card__sub"
        p.textContent = subtitleText
        head.appendChild(p)
      }
      card.appendChild(head)
    }

    return card
  }

  buildMealPlanBlock(block) {
    const card = this.buildGenCardShell("meal", block.title, block.subtitle)
    const meals = Array.isArray(block.meals) ? block.meals : []
    if (meals.length === 0) return null

    const list = document.createElement("div")
    list.className = "chat-meal-list"

    meals.forEach((meal) => {
      const sec = document.createElement("div")
      sec.className = "chat-meal-section"

      const top = document.createElement("div")
      top.className = "chat-meal-section__top"

      const left = document.createElement("div")
      left.className = "chat-meal-section__who"
      if (meal.pet_name) {
        const initials = meal.pet_initials || meal.pet_name.slice(0, 1).toUpperCase()
        left.appendChild(
          this.buildSmallAvatar(meal.pet_photo_url, initials, meal.pet_name, "chat-meal-section__avatar")
        )
      }

      const titles = document.createElement("div")
      titles.className = "chat-meal-section__titles"
      if (meal.pet_name) {
        const petLabel = document.createElement("span")
        petLabel.className = "chat-meal-section__pet"
        petLabel.textContent = `For ${meal.pet_name}`
        titles.appendChild(petLabel)
      }
      const dish = document.createElement("strong")
      dish.className = "chat-meal-section__dish"
      dish.textContent = meal.dish || ""
      titles.appendChild(dish)
      left.appendChild(titles)
      top.appendChild(left)

      if (meal.tag) {
        const tag = document.createElement("span")
        tag.className = `chat-gen-badge chat-gen-badge--${meal.tone || "good"}`
        tag.textContent = meal.tag
        top.appendChild(tag)
      }

      sec.appendChild(top)

      const ingredients = Array.isArray(meal.ingredients) ? meal.ingredients : []
      if (ingredients.length > 0) {
        const ingGrid = document.createElement("div")
        ingGrid.className = "chat-meal-ingredients"
        ingredients.forEach((ing) => {
          const item = document.createElement("div")
          item.className = "chat-meal-ing"

          if (ing.amount) {
            const amt = document.createElement("span")
            amt.className = "chat-meal-ing__amt"
            amt.textContent = ing.amount
            item.appendChild(amt)
          }

          const body = document.createElement("div")
          body.className = "chat-meal-ing__body"
          const name = document.createElement("span")
          name.className = "chat-meal-ing__name"
          name.textContent = ing.name || ""
          body.appendChild(name)
          if (ing.note) {
            const note = document.createElement("span")
            note.className = "chat-meal-ing__note"
            note.textContent = ing.note
            body.appendChild(note)
          }
          item.appendChild(body)

          ingGrid.appendChild(item)
        })
        sec.appendChild(ingGrid)
      }

      if (meal.prep) {
        const prep = document.createElement("p")
        prep.className = "chat-meal-prep"
        const lbl = document.createElement("span")
        lbl.className = "chat-meal-prep__label"
        lbl.textContent = "Prep: "
        prep.appendChild(lbl)
        prep.appendChild(document.createTextNode(meal.prep))
        sec.appendChild(prep)
      }

      list.appendChild(sec)
    })

    card.appendChild(list)
    return card
  }

  buildChecklistBlock(block) {
    const card = this.buildGenCardShell("checklist", block.title, block.subtitle)
    const items = Array.isArray(block.items) ? block.items : []
    if (items.length === 0) return null

    const isInteractive = Boolean(block.interactive)
    const list = document.createElement("div")
    list.className = "chat-gen-checklist"

    items.forEach((item) => {
      const row = document.createElement(isInteractive ? "label" : "div")
      row.className = isInteractive ? "chat-gen-check-row chat-gen-check-row--interactive" : "chat-gen-check-row"

      if (isInteractive) {
        const cb = document.createElement("input")
        cb.type = "checkbox"
        cb.className = "chat-gen-checkbox"
        cb.addEventListener("change", () => row.classList.toggle("is-checked", cb.checked))
        row.appendChild(cb)
      } else {
        const dot = document.createElement("span")
        dot.className = `chat-gen-dot chat-gen-dot--${item.tone || "info"}`
        dot.setAttribute("aria-hidden", "true")
        row.appendChild(dot)
      }

      const body = document.createElement("div")
      body.className = "chat-gen-check-row__body"
      const lbl = document.createElement("span")
      lbl.className = "chat-gen-check-row__label"
      lbl.textContent = item.label || ""
      body.appendChild(lbl)
      if (item.detail) {
        const det = document.createElement("span")
        det.className = "chat-gen-check-row__detail"
        det.textContent = item.detail
        body.appendChild(det)
      }
      row.appendChild(body)

      if (item.value) {
        const val = document.createElement("span")
        val.className = `chat-gen-badge chat-gen-badge--${item.tone || "info"}`
        val.textContent = item.value
        row.appendChild(val)
      }

      list.appendChild(row)
    })

    card.appendChild(list)
    this.appendGenCardFooter(card, block)
    return card
  }

  buildComparisonBlock(block) {
    const card = this.buildGenCardShell("comparison", block.title, block.subtitle)
    const cols = Array.isArray(block.columns) ? block.columns : []
    if (cols.length === 0) return null

    const grid = document.createElement("div")
    grid.className = `chat-gen-compare chat-gen-compare--${Math.min(cols.length, 3)}`

    cols.forEach((col) => {
      const colEl = document.createElement("div")
      colEl.className = `chat-gen-compare__col chat-gen-compare__col--${col.tone || "info"}`

      const heading = document.createElement("h4")
      heading.className = "chat-gen-compare__heading"
      heading.textContent = col.heading || ""
      colEl.appendChild(heading)

      const ul = document.createElement("ul")
      ul.className = "chat-gen-compare__list"
      ;(col.items || []).forEach((item) => {
        const li = document.createElement("li")
        li.className = "chat-gen-compare__item"
        const lbl = document.createElement("strong")
        lbl.className = "chat-gen-compare__label"
        lbl.textContent = item.label || ""
        li.appendChild(lbl)
        if (item.detail) {
          const det = document.createElement("span")
          det.className = "chat-gen-compare__detail"
          det.textContent = item.detail
          li.appendChild(det)
        }
        ul.appendChild(li)
      })
      colEl.appendChild(ul)
      grid.appendChild(colEl)
    })

    card.appendChild(grid)
    return card
  }

  buildStepsBlock(block) {
    const card = this.buildGenCardShell("steps", block.title, block.subtitle)
    const steps = Array.isArray(block.steps) ? block.steps : []
    if (steps.length === 0) return null

    const ol = document.createElement("ol")
    ol.className = "chat-gen-steps"

    steps.forEach((step, idx) => {
      const li = document.createElement("li")
      li.className = "chat-gen-step"

      const badge = document.createElement("span")
      badge.className = "chat-gen-step__badge"
      badge.textContent = step.badge || `Step ${idx + 1}`
      li.appendChild(badge)

      const body = document.createElement("div")
      body.className = "chat-gen-step__body"
      const title = document.createElement("strong")
      title.className = "chat-gen-step__title"
      title.textContent = step.title || ""
      body.appendChild(title)
      if (step.detail) {
        const det = document.createElement("p")
        det.className = "chat-gen-step__detail"
        det.textContent = step.detail
        body.appendChild(det)
      }
      li.appendChild(body)

      ol.appendChild(li)
    })

    card.appendChild(ol)
    return card
  }

  // A pet's day as a timeline: targets up top, then time / kind / what / how much, then tips.
  // Mirrored server-side in app/views/pet_tips/_visual.html.erb for shared tips.
  buildDailyPlanBlock(block) {
    const schedule = Array.isArray(block.schedule) ? block.schedule : []
    if (schedule.length === 0) return null
    const card = this.buildGenCardShell("plan", block.title, block.subtitle)

    const targets = Array.isArray(block.targets) ? block.targets : []
    if (targets.length > 0) {
      const row = document.createElement("div")
      row.className = "chat-plan-targets"
      targets.forEach((target) => {
        const cell = document.createElement("div")
        cell.className = "chat-plan-target"
        const value = document.createElement("span")
        value.className = "chat-plan-target__val"
        value.textContent = target.value || ""
        const label = document.createElement("span")
        label.className = "chat-plan-target__label"
        label.textContent = target.label || ""
        cell.appendChild(value)
        cell.appendChild(label)
        row.appendChild(cell)
      })
      card.appendChild(row)
    }

    const list = document.createElement("ol")
    list.className = "chat-plan-timeline"
    schedule.forEach((entry) => {
      const kind = entry.kind || "other"
      const li = document.createElement("li")
      li.className = `chat-plan-entry chat-plan-entry--${kind}`

      const time = document.createElement("span")
      time.className = "chat-plan-entry__time"
      time.textContent = entry.time || ""
      li.appendChild(time)

      const dot = document.createElement("span")
      dot.className = "chat-plan-entry__dot"
      dot.setAttribute("aria-hidden", "true")
      li.appendChild(dot)

      const body = document.createElement("div")
      body.className = "chat-plan-entry__body"
      const top = document.createElement("div")
      top.className = "chat-plan-entry__top"
      const kindLabel = PLAN_KIND_LABELS[kind]
      if (kindLabel) {
        const chip = document.createElement("span")
        chip.className = "chat-plan-entry__kind"
        chip.textContent = kindLabel
        top.appendChild(chip)
      }
      const title = document.createElement("strong")
      title.className = "chat-plan-entry__title"
      title.textContent = entry.title || ""
      top.appendChild(title)
      body.appendChild(top)
      if (entry.amount) {
        const amount = document.createElement("span")
        amount.className = "chat-plan-entry__amount"
        amount.textContent = entry.amount
        body.appendChild(amount)
      }
      if (entry.detail) {
        const detail = document.createElement("p")
        detail.className = "chat-plan-entry__detail"
        detail.textContent = entry.detail
        body.appendChild(detail)
      }
      li.appendChild(body)
      list.appendChild(li)
    })
    card.appendChild(list)

    const tips = Array.isArray(block.tips) ? block.tips : []
    if (tips.length > 0) {
      const ul = document.createElement("ul")
      ul.className = "chat-plan-tips"
      tips.forEach((tip) => {
        const li = document.createElement("li")
        li.textContent = tip
        ul.appendChild(li)
      })
      card.appendChild(ul)
    }
    return card
  }

  buildMetricsBlock(block) {
    const card = this.buildGenCardShell("metrics", block.title, block.subtitle)
    const items = Array.isArray(block.items) ? block.items : []
    if (items.length === 0) return null

    const grid = document.createElement("div")
    grid.className = "chat-gen-metrics"

    items.forEach((item) => {
      const cell = document.createElement("div")
      cell.className = `chat-gen-metric chat-gen-metric--${item.tone || "accent"}`

      const val = document.createElement("span")
      val.className = "chat-gen-metric__val"
      val.textContent = item.value || ""
      cell.appendChild(val)

      const lbl = document.createElement("span")
      lbl.className = "chat-gen-metric__label"
      lbl.textContent = item.label || ""
      cell.appendChild(lbl)

      if (item.detail) {
        const det = document.createElement("span")
        det.className = "chat-gen-metric__detail"
        det.textContent = item.detail
        cell.appendChild(det)
      }

      grid.appendChild(cell)
    })

    card.appendChild(grid)
    return card
  }

  /* --- Rich Inline Petsward Account Cards (Offers, Posts, Bookings, Pets) --- */

  buildAccountCard(card) {
    if (!card || !card.type) return null
    if (card.type === "offers_panel") return this.buildOffersPanelCard(card)
    if (card.type === "posts_panel") return this.buildPostsPanelCard(card)
    if (card.type === "bookings_panel") return this.buildBookingsPanelCard(card)
    if (card.type === "pets_panel") return this.buildPetsPanelCard(card)
    return null
  }

  buildAccountCardHeader(titleText, subtitleText) {
    const head = document.createElement("div")
    head.className = "chat-account-card__head"
    const title = document.createElement("h3")
    title.className = "chat-account-card__title"
    title.textContent = titleText || ""
    head.appendChild(title)
    if (subtitleText) {
      const sub = document.createElement("p")
      sub.className = "chat-account-card__sub"
      sub.textContent = subtitleText
      head.appendChild(sub)
    }
    return head
  }

  buildOffersPanelCard(card) {
    const panel = document.createElement("section")
    panel.className = "chat-account-card chat-account-card--offers"
    panel.appendChild(this.buildAccountCardHeader(card.title, card.subtitle))

    const posts = Array.isArray(card.posts) ? card.posts : []
    if (posts.length === 0) {
      panel.appendChild(this.buildAccountEmptyRow("No incoming offers on your care requests right now.", card.empty_cta_label, card.empty_cta_url))
      return panel
    }

    posts.forEach((postGroup, idx) => {
      if (idx > 0) {
        const sep = document.createElement("div")
        sep.className = "chat-account-card__divider"
        panel.appendChild(sep)
      }

      const postHead = document.createElement("div")
      postHead.className = "chat-offer-post"

      if (postGroup.post_photo_url) {
        const photoLink = document.createElement("a")
        photoLink.href = postGroup.post_url
        photoLink.className = "chat-offer-post__photo-link"
        const img = document.createElement("img")
        img.src = postGroup.post_photo_url
        img.alt = postGroup.post_title || "Care request photo"
        img.className = "chat-offer-post__photo"
        img.loading = "lazy"
        photoLink.appendChild(img)
        postHead.appendChild(photoLink)
      }

      const postInfo = document.createElement("div")
      postInfo.className = "chat-offer-post__info"
      const postTitle = document.createElement("a")
      postTitle.href = postGroup.post_url
      postTitle.className = "chat-offer-post__title"
      postTitle.textContent = postGroup.post_title
      postInfo.appendChild(postTitle)

      const postMeta = document.createElement("p")
      postMeta.className = "chat-offer-post__meta"
      postMeta.textContent = [postGroup.post_dates, postGroup.post_service, postGroup.post_status].filter(Boolean).join(" · ")
      postInfo.appendChild(postMeta)
      postHead.appendChild(postInfo)

      const viewPost = document.createElement("a")
      viewPost.href = postGroup.post_url
      viewPost.className = "chat-account-link-btn"
      viewPost.textContent = "Open post"
      postHead.appendChild(viewPost)

      panel.appendChild(postHead)

      const offerList = document.createElement("div")
      offerList.className = "chat-offer-list"
      ;(postGroup.offers || []).forEach((offer) => {
        const row = document.createElement("div")
        row.className = "chat-offer-row"

        const avatarLink = document.createElement(offer.sitter_profile_url ? "a" : "span")
        if (offer.sitter_profile_url) avatarLink.href = offer.sitter_profile_url
        avatarLink.className = "chat-offer-row__avatar-link"
        avatarLink.appendChild(
          this.buildSmallAvatar(offer.sitter_avatar_url, offer.sitter_initials, offer.sitter_name, "chat-offer-row__avatar")
        )
        row.appendChild(avatarLink)

        const main = document.createElement("div")
        main.className = "chat-offer-row__main"

        const top = document.createElement("div")
        top.className = "chat-offer-row__top"

        const identity = document.createElement("div")
        identity.className = "chat-offer-row__identity"

        const sitterName = document.createElement(offer.sitter_profile_url ? "a" : "span")
        if (offer.sitter_profile_url) sitterName.href = offer.sitter_profile_url
        sitterName.className = "chat-offer-row__sitter"
        sitterName.textContent = offer.sitter_name
        identity.appendChild(sitterName)

        if (offer.sitter_rating) {
          const rating = document.createElement("span")
          rating.className = "chat-offer-row__rating"
          rating.textContent = `★ ${offer.sitter_rating}${offer.sitter_review_count ? ` (${offer.sitter_review_count})` : ""}`
          identity.appendChild(rating)
        }

        if (offer.sitter_area) {
          const area = document.createElement("span")
          area.className = "chat-offer-row__area"
          area.textContent = offer.sitter_area
          identity.appendChild(area)
        }

        top.appendChild(identity)

        const right = document.createElement("div")
        right.className = "chat-offer-row__end"
        if (offer.amount) {
          const price = document.createElement("span")
          price.className = "chat-offer-row__price"
          price.textContent = offer.amount
          right.appendChild(price)
        }
        const pill = document.createElement("span")
        pill.className = `status-pill status-pill--${this.statusPillTone(offer.status)}`
        pill.textContent = offer.status_label || offer.status
        right.appendChild(pill)
        top.appendChild(right)

        main.appendChild(top)

        if (offer.message) {
          const msg = document.createElement("p")
          msg.className = "chat-offer-row__msg"
          msg.textContent = `"${offer.message}"`
          main.appendChild(msg)
        }

        const foot = document.createElement("div")
        foot.className = "chat-offer-row__foot"
        if (offer.sitter_profile_url) {
          const profLink = document.createElement("a")
          profLink.href = offer.sitter_profile_url
          profLink.className = "chat-offer-row__action"
          profLink.textContent = "View sitter profile"
          foot.appendChild(profLink)
        }
        const reviewLink = document.createElement("a")
        reviewLink.href = postGroup.post_url
        reviewLink.className = "chat-offer-row__action"
        reviewLink.textContent = "Review offer"
        foot.appendChild(reviewLink)
        main.appendChild(foot)

        row.appendChild(main)
        offerList.appendChild(row)
      })
      panel.appendChild(offerList)
    })

    return panel
  }

  buildPostsPanelCard(card) {
    const panel = document.createElement("section")
    panel.className = "chat-account-card"
    panel.appendChild(this.buildAccountCardHeader(card.title, card.subtitle))

    const items = Array.isArray(card.items) ? card.items : []
    if (items.length === 0) {
      panel.appendChild(this.buildAccountEmptyRow("You haven't created any care requests yet.", card.empty_cta_label, card.empty_cta_url))
      return panel
    }

    const list = document.createElement("div")
    list.className = "chat-account-rows"
    items.forEach((item) => {
      const a = document.createElement("a")
      a.href = item.url
      a.className = "chat-account-row"

      if (item.photo_url) {
        const img = document.createElement("img")
        img.src = item.photo_url
        img.alt = item.title
        img.className = "chat-account-row__thumb"
        img.loading = "lazy"
        a.appendChild(img)
      }

      const main = document.createElement("div")
      main.className = "chat-account-row__main"
      const title = document.createElement("span")
      title.className = "chat-account-row__title"
      title.textContent = item.title
      const meta = document.createElement("span")
      meta.className = "chat-account-row__meta"
      const offersText = item.pending_offers > 0
        ? `${item.pending_offers} pending ${item.pending_offers === 1 ? "offer" : "offers"}`
        : `${item.total_offers} ${item.total_offers === 1 ? "offer" : "offers"}`
      meta.textContent = [item.dates, item.service, offersText].filter(Boolean).join(" · ")
      main.appendChild(title)
      main.appendChild(meta)
      a.appendChild(main)

      const end = document.createElement("div")
      end.className = "chat-account-row__end"
      if (item.price) {
        const price = document.createElement("span")
        price.className = "chat-offer-row__price"
        price.textContent = item.price
        end.appendChild(price)
      }
      const pill = document.createElement("span")
      pill.className = `status-pill status-pill--${this.statusPillTone(item.status_key)}`
      pill.textContent = item.status
      end.appendChild(pill)
      a.appendChild(end)

      list.appendChild(a)
    })
    panel.appendChild(list)
    return panel
  }

  buildBookingsPanelCard(card) {
    const panel = document.createElement("section")
    panel.className = "chat-account-card"
    panel.appendChild(this.buildAccountCardHeader(card.title, card.subtitle))

    const items = Array.isArray(card.items) ? card.items : []
    if (items.length === 0) {
      panel.appendChild(this.buildAccountEmptyRow("No confirmed bookings yet.", card.empty_cta_label, card.empty_cta_url))
      return panel
    }

    const list = document.createElement("div")
    list.className = "chat-account-rows"
    items.forEach((item) => {
      const row = document.createElement("div")
      row.className = "chat-account-row chat-account-row--static"

      if (item.photo_url) {
        const img = document.createElement("img")
        img.src = item.photo_url
        img.alt = item.title
        img.className = "chat-account-row__thumb"
        img.loading = "lazy"
        row.appendChild(img)
      }

      const main = document.createElement("div")
      main.className = "chat-account-row__main"
      const title = document.createElement("a")
      title.href = item.url
      title.className = "chat-account-row__title"
      title.textContent = item.title
      const meta = document.createElement("span")
      meta.className = "chat-account-row__meta"
      meta.textContent = [item.dates, item.price].filter(Boolean).join(" · ")
      main.appendChild(title)
      main.appendChild(meta)

      const person = document.createElement("div")
      person.className = "chat-account-row__person"
      person.appendChild(
        this.buildSmallAvatar(item.counterparty_avatar_url, item.counterparty_initials, item.counterparty_name, "chat-account-row__mini-avatar")
      )
      const pLink = document.createElement(item.counterparty_profile_url ? "a" : "span")
      if (item.counterparty_profile_url) pLink.href = item.counterparty_profile_url
      pLink.className = "chat-account-row__person-name"
      pLink.textContent = `${item.role_label}: ${item.counterparty_name}`
      person.appendChild(pLink)
      main.appendChild(person)
      row.appendChild(main)

      const pill = document.createElement("span")
      pill.className = `status-pill status-pill--${this.statusPillTone(item.status_key)}`
      pill.textContent = item.status
      row.appendChild(pill)

      list.appendChild(row)
    })
    panel.appendChild(list)
    return panel
  }

  buildPetsPanelCard(card) {
    const panel = document.createElement("section")
    panel.className = "chat-account-card"
    panel.appendChild(this.buildAccountCardHeader(card.title, card.subtitle))

    const items = Array.isArray(card.items) ? card.items : []
    if (items.length === 0) {
      panel.appendChild(this.buildAccountEmptyRow("No pets added yet.", card.empty_cta_label, card.empty_cta_url))
      return panel
    }

    const grid = document.createElement("div")
    grid.className = "chat-pets-inline-grid"
    items.forEach((pet) => {
      const a = document.createElement("a")
      a.href = pet.url || "/pets"
      a.className = "chat-pet-inline-tile"

      if (pet.photo_url) {
        const img = document.createElement("img")
        img.src = pet.photo_url
        img.alt = pet.name
        img.className = "chat-pet-inline-tile__img"
        img.loading = "lazy"
        a.appendChild(img)
      } else {
        const mono = document.createElement("div")
        mono.className = "chat-pet-inline-tile__mono"
        mono.textContent = pet.initials || "P"
        a.appendChild(mono)
      }

      const info = document.createElement("div")
      info.className = "chat-pet-inline-tile__body"
      const name = document.createElement("strong")
      name.className = "chat-pet-inline-tile__name"
      name.textContent = pet.name
      const sub = document.createElement("span")
      sub.className = "chat-pet-inline-tile__meta"
      sub.textContent = [pet.species, pet.breed, pet.age != null ? `${pet.age} yr` : null].filter(Boolean).join(" · ")
      info.appendChild(name)
      info.appendChild(sub)
      a.appendChild(info)

      grid.appendChild(a)
    })
    panel.appendChild(grid)
    return panel
  }

  buildAccountEmptyRow(message, ctaLabel, ctaUrl) {
    const row = document.createElement("div")
    row.className = "chat-account-empty"
    const p = document.createElement("p")
    p.textContent = message
    row.appendChild(p)
    if (ctaLabel && ctaUrl) {
      const link = document.createElement("a")
      link.href = ctaUrl
      link.className = "chat-account-link-btn"
      link.textContent = ctaLabel
      row.appendChild(link)
    }
    return row
  }

  statusPillTone(status) {
    switch ((status || "").toLowerCase()) {
      case "accepted":
      case "booked":
        return "booked"
      case "declined":
      case "withdrawn":
        return "declined"
      case "settled":
      case "past":
        return "settled"
      default:
        return "open"
    }
  }

  buildMediaVisual(media) {
    const figure = document.createElement("figure")
    figure.className = "chat-visual-photo"

    const imgWrap = document.createElement("div")
    imgWrap.className = "chat-visual-photo__frame"
    const img = document.createElement("img")
    img.src = media.image_url
    img.alt = media.title || "Pet breed photo"
    img.className = "chat-visual-photo__img"
    img.loading = "lazy"
    imgWrap.appendChild(img)
    figure.appendChild(imgWrap)

    const cap = document.createElement("figcaption")
    cap.className = "chat-visual-photo__cap"

    const textWrap = document.createElement("div")
    const title = document.createElement("strong")
    title.className = "chat-visual-photo__title"
    title.textContent = media.title || ""
    textWrap.appendChild(title)

    if (media.caption) {
      const sub = document.createElement("span")
      sub.className = "chat-visual-photo__sub"
      sub.textContent = media.caption
      textWrap.appendChild(sub)
    }
    cap.appendChild(textWrap)

    if (media.source_url) {
      const link = document.createElement("a")
      link.href = media.source_url
      link.target = "_blank"
      link.rel = "noopener noreferrer"
      link.className = "chat-visual-photo__src"
      link.textContent = `${media.source_name || "Source"} ›`
      cap.appendChild(link)
    }

    figure.appendChild(cap)
    return figure
  }

  buildChartVisual(chart) {
    const card = document.createElement("div")
    card.className = "chat-visual-chart"

    const head = document.createElement("div")
    head.className = "chat-chart__head"
    const title = document.createElement("h3")
    title.className = "chat-chart__title"
    title.textContent = chart.title || ""
    head.appendChild(title)

    if (chart.subtitle) {
      const sub = document.createElement("p")
      sub.className = "chat-chart__sub"
      sub.textContent = chart.subtitle
      head.appendChild(sub)
    }
    card.appendChild(head)

    if (chart.type === "line" && Array.isArray(chart.series)) {
      card.appendChild(this.buildLineSvg(chart))
    } else if (Array.isArray(chart.items)) {
      card.appendChild(this.buildBarList(chart.items))
    }

    if (chart.source) {
      const src = document.createElement("p")
      src.className = "chat-chart__source"
      src.textContent = `Data: ${chart.source}`
      card.appendChild(src)
    }

    return card
  }

  buildBarList(items) {
    const list = document.createElement("div")
    list.className = "chat-bars"

    items.forEach((item) => {
      const row = document.createElement("div")
      row.className = "chat-bar-row"

      const meta = document.createElement("div")
      meta.className = "chat-bar-row__meta"
      const lbl = document.createElement("span")
      lbl.className = "chat-bar-row__label"
      lbl.textContent = item.label
      const val = document.createElement("span")
      val.className = "chat-bar-row__val"
      val.textContent = item.display
      meta.appendChild(lbl)
      meta.appendChild(val)

      const track = document.createElement("div")
      track.className = "chat-bar-row__track"
      const fill = document.createElement("div")
      const pct = Math.max(4, Math.min(100, Math.round((Number(item.value) / Number(item.max || 100)) * 100)))
      fill.className = `chat-bar-row__fill chat-bar-row__fill--${item.tone || "accent"}`
      fill.style.width = `${pct}%`
      track.appendChild(fill)

      row.appendChild(meta)
      row.appendChild(track)
      list.appendChild(row)
    })

    return list
  }

  buildLineSvg(chart) {
    const wrap = document.createElement("div")
    wrap.className = "chat-line-wrap"

    const width = 560
    const height = 190
    const padL = 34
    const padR = 16
    const padT = 16
    const padB = 28
    const plotW = width - padL - padR
    const plotH = height - padT - padB
    const maxY = 100
    const labels = chart.x_labels || []
    const stepX = labels.length > 1 ? plotW / (labels.length - 1) : plotW

    const gridLines = [0, 25, 50, 75, 100].map((v) => {
      const y = (padT + plotH - (v / maxY) * plotH).toFixed(1)
      return `
        <line x1="${padL}" y1="${y}" x2="${width - padR}" y2="${y}" class="chat-svg-grid"/>
        <text x="${padL - 8}" y="${Number(y) + 4}" text-anchor="end" class="chat-svg-axis">${v}</text>
      `
    }).join("")

    const xTexts = labels.map((lbl, idx) => {
      const x = (padL + idx * stepX).toFixed(1)
      return `<text x="${x}" y="${height - 6}" text-anchor="middle" class="chat-svg-axis">${lbl}</text>`
    }).join("")

    const seriesSvg = chart.series.map((s) => {
      const coords = s.points.map((val, idx) => {
        const x = (padL + idx * stepX).toFixed(1)
        const y = (padT + plotH - (val / maxY) * plotH).toFixed(1)
        return [x, y, val]
      })
      const poly = coords.map(([x, y]) => `${x},${y}`).join(" ")
      const dots = coords.map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.5" class="chat-svg-dot chat-svg-dot--${s.color}"/>`).join("")
      return `<polyline points="${poly}" fill="none" class="chat-svg-line chat-svg-line--${s.color}"/>${dots}`
    }).join("")

    const legend = chart.series.map((s) => `
      <span class="chat-line-legend__item">
        <span class="chat-line-legend__dot chat-line-legend__dot--${s.color}"></span>
        ${s.name}
      </span>
    `).join("")

    wrap.innerHTML = `
      <svg viewBox="0 0 ${width} ${height}" class="chat-line-svg" role="img" aria-label="${chart.title}">
        ${gridLines}
        ${xTexts}
        ${seriesSvg}
      </svg>
      <div class="chat-line-legend">${legend}</div>
    `
    return wrap
  }

  /* --- DOM Builders for Restored History & Citations --- */

  buildUserAttachmentsElement(attachments, pets = []) {
    const hasFiles = Array.isArray(attachments) && attachments.length > 0
    const hasPets = Array.isArray(pets) && pets.length > 0
    if (!hasFiles && !hasPets) return null

    const wrap = document.createElement("div")
    wrap.className = "chat-user-attachments"

    if (hasPets) {
      pets.forEach((pet) => {
        const chip = document.createElement("span")
        chip.className = "chat-user-attachment__chip chat-user-attachment__chip--pet"
        chip.appendChild(this.buildSmallAvatar(pet.photo_url, pet.initials, pet.name, "chat-user-attachment__pet-avatar"))
        const name = document.createElement("span")
        name.className = "chat-user-attachment__name"
        name.textContent = pet.name
        chip.appendChild(name)
        wrap.appendChild(chip)
      })
    }

    if (hasFiles) {
      attachments.forEach((att) => {
        if (att.image && att.previewUrl) {
          const img = document.createElement("img")
          img.src = att.previewUrl
          img.alt = att.filename || "Uploaded pet photo"
          img.className = "chat-user-attachment__img"
          wrap.appendChild(img)
        } else {
          const chip = document.createElement("span")
          chip.className = "chat-user-attachment__chip"

          const badge = document.createElement("span")
          badge.className = att.content_type === "application/pdf"
            ? "chat-attach-chip__badge chat-attach-chip__badge--pdf"
            : "chat-attach-chip__badge"
          badge.textContent = att.image ? "IMG" : this.fileExtensionBadge(att.filename, att.content_type)
          chip.appendChild(badge)

          const name = document.createElement("span")
          name.className = "chat-user-attachment__name"
          name.textContent = att.filename || "Attachment"
          chip.appendChild(name)

          wrap.appendChild(chip)
        }
      })
    }

    return wrap
  }

  buildStaticTurnElement(turn) {
    const group = document.createElement("div")
    group.className = "chat-turn-group"

    const userRow = document.createElement("div")
    userRow.className = "chat-user-row"
    const userCol = document.createElement("div")
    userCol.className = "chat-user-col"

    const attachEl = this.buildUserAttachmentsElement(turn.attachments, turn.attached_pets)
    if (attachEl) userCol.appendChild(attachEl)

    const userPill = document.createElement("div")
    userPill.className = "chat-user-pill"
    this.fillWithMentions(userPill, turn.question)
    userCol.appendChild(userPill)
    userRow.appendChild(userCol)
    group.appendChild(userRow)

    const reply = document.createElement("div")
    reply.className = "chat-reply"

    const think = document.createElement("div")
    think.className = "chat-think"
    const thinkBtn = document.createElement("button")
    thinkBtn.type = "button"
    thinkBtn.className = "chat-think__line"
    thinkBtn.setAttribute("aria-expanded", "false")
    thinkBtn.textContent = "Thought for 1s"
    thinkBtn.addEventListener("click", () => {
      const expanded = think.classList.toggle("is-expanded")
      thinkBtn.setAttribute("aria-expanded", expanded ? "true" : "false")
    })
    think.appendChild(thinkBtn)

    if (turn.steps && turn.steps.length > 0) {
      const ol = document.createElement("ol")
      ol.className = "chat-think__list"
      turn.steps.forEach((stepText) => {
        const li = document.createElement("li")
        li.className = "chat-think__step"
        li.textContent = stepText
        ol.appendChild(li)
      })
      think.appendChild(ol)
    }
    reply.appendChild(think)

    if (!turn.live) {
      const saved = document.createElement("p")
      saved.className = "chat-muted-line"
      saved.textContent = "Live tips are unavailable right now, so here's a saved tip."
      reply.appendChild(saved)
    }

    const prose = document.createElement("div")
    prose.className = "chat-prose"
    this.fillStaticProse(prose, turn.answer)
    reply.appendChild(prose)

    const visualsWrap = this.buildVisualsBlock(turn.visuals)
    if (visualsWrap) {
      visualsWrap.classList.add("is-revealed")
      reply.appendChild(visualsWrap)
    }

    const meta = this.buildTurnMeta(turn)
    meta.classList.add("is-revealed")
    reply.appendChild(meta)

    group.appendChild(reply)
    return group
  }

  fillStaticProse(container, text) {
    text.split(/\n{2,}/).filter(Boolean).forEach((para) => {
      const p = document.createElement("p")
      para.split(/\n/).forEach((line, idx) => {
        if (idx > 0) p.appendChild(document.createElement("br"))
        p.appendChild(document.createTextNode(line))
      })
      container.appendChild(p)
    })
  }

  buildTurnMeta(turn) {
    const meta = document.createElement("div")
    meta.className = "chat-meta"

    if (turn.sources && turn.sources.length > 0) {
      const cites = document.createElement("div")
      cites.className = "chat-citations"
      cites.setAttribute("aria-label", "Sources")
      turn.sources.forEach((src, idx) => {
        const a = document.createElement("a")
        a.className = "chat-citation"
        a.href = src.url
        a.target = "_blank"
        a.rel = "noopener noreferrer"

        const num = document.createElement("span")
        num.className = "chat-citation__num"
        num.textContent = String(idx + 1)
        const title = document.createElement("span")
        title.textContent = src.title

        a.appendChild(num)
        a.appendChild(title)
        cites.appendChild(a)
      })
      meta.appendChild(cites)
    }

    const foot = document.createElement("div")
    foot.className = "chat-reply-foot"
    const disc = document.createElement("span")
    disc.className = "chat-disclaimer"
    disc.textContent = "Tips aren't a substitute for a vet."
    foot.appendChild(disc)

    if (this.newTipUrlValue || this.tipDraftUrlValue) {
      const shareForm = document.createElement("form")
      shareForm.className = "button_to"
      if (this.tipDraftUrlValue) {
        // Posts the chat it came from (turns, attached pets, visuals) so the tip form can title it
        // from the whole conversation and offer those photos and visuals. A full page load, since
        // the server answers with the form itself rather than a redirect.
        shareForm.method = "post"
        shareForm.action = this.tipDraftUrlValue
        shareForm.dataset.turbo = "false"
        this.appendHiddenField(shareForm, "authenticity_token",
          document.querySelector('meta[name="csrf-token"]')?.content || "")
        this.appendHiddenField(shareForm, "summarize", "1")
        const contextField = this.appendHiddenField(shareForm, "chat_context", "")
        shareForm.addEventListener("submit", () => {
          contextField.value = JSON.stringify(this.shareContextFor(turn))
        })
      } else {
        shareForm.method = "get"
        shareForm.action = this.newTipUrlValue
      }

      const titleField = document.createElement("input")
      titleField.type = "hidden"
      titleField.name = "pet_tip[title]"
      titleField.value = turn.question

      const bodyField = document.createElement("input")
      bodyField.type = "hidden"
      bodyField.name = "pet_tip[body]"
      bodyField.value = turn.answer

      const shareBtn = document.createElement("button")
      shareBtn.type = "submit"
      shareBtn.className = "chat-share-btn"
      shareBtn.textContent = "Make this a pet tip post"

      shareForm.appendChild(titleField)
      shareForm.appendChild(bodyField)
      shareForm.appendChild(shareBtn)
      foot.appendChild(shareForm)
    }

    meta.appendChild(foot)
    return meta
  }

  appendHiddenField(form, name, value) {
    const field = document.createElement("input")
    field.type = "hidden"
    field.name = name
    field.value = value
    form.appendChild(field)
    return field
  }

  // The chat a shared answer belongs to: every turn up to and including it, the pets attached
  // along the way, and the AI visuals shown (never the private account cards). The server
  // re-checks all of it (PetTipDraft, PetTipVisuals).
  shareContextFor(turn) {
    const thread = this.activeThreadId ? this.loadThreads().find((t) => t.id === this.activeThreadId) : null
    const stored = thread && Array.isArray(thread.turns) ? thread.turns : []
    let end = -1
    stored.forEach((t, idx) => {
      if (t.question === turn.question && t.answer === turn.answer) end = idx
    })
    const turns = end >= 0 ? stored.slice(0, end + 1) : [turn]

    const petIds = []
    const visuals = []
    turns.forEach((t) => {
      ;(Array.isArray(t.attached_pets) ? t.attached_pets : []).forEach((pet) => {
        if (pet && pet.id && !petIds.includes(pet.id)) petIds.push(pet.id)
      })
      const v = t.visuals || {}
      ;(Array.isArray(v.ui_blocks) ? v.ui_blocks : []).forEach((block) => visuals.push({ kind: "card", data: block }))
      if (v.chart) visuals.push({ kind: "chart", data: v.chart })
      if (v.media) visuals.push({ kind: "media", data: v.media })
    })

    return {
      turns: turns.map((t) => ({ question: t.question, answer: t.answer })),
      pet_ids: petIds,
      visuals
    }
  }

  /* --- UI Helpers --- */

  toggleThinking(event) {
    event.preventDefault()
    if (!this.hasThinkingBoxTarget) return
    const expanded = this.thinkingBoxTarget.classList.toggle("is-expanded")
    event.currentTarget.setAttribute("aria-expanded", expanded ? "true" : "false")
  }

  syncPromptsVisibility() {
    if (!this.hasPromptsTarget || !this.hasInputTarget) return
    if (this.element.classList.contains("chat-page--active")) {
      this.hidePrompts()
      return
    }
    const hasTextOrFiles = this.inputTarget.value.length > 0 || this.pendingFiles.length > 0 || this.selectedPetIds.length > 0
    this.promptsTarget.classList.toggle("is-hidden", hasTextOrFiles)
    this.promptsTarget.setAttribute("aria-hidden", hasTextOrFiles ? "true" : "false")
  }

  hidePrompts() {
    if (!this.hasPromptsTarget) return
    this.promptsTarget.classList.add("is-hidden")
    this.promptsTarget.setAttribute("aria-hidden", "true")
  }

  autoResize() {
    if (!this.hasInputTarget) return
    const el = this.inputTarget
    el.style.height = "auto"
    el.style.height = `${Math.min(el.scrollHeight, 140)}px`
    this.renderInputMirror()
  }

  /* --- Tagged pets (@Luna) in green, in the input and in sent messages --- */

  // Redraws the layer under the textarea with the same text, tagged pets in green.
  renderInputMirror() {
    if (!this.hasInputMirrorTarget || !this.hasInputTarget) return
    // A trailing zero-width space keeps a final empty line the same height as the textarea's.
    this.fillWithMentions(this.inputMirrorTarget, `${this.inputTarget.value}\u200b`)
    this.syncInputMirror()
  }

  syncInputMirror() {
    if (this.hasInputMirrorTarget && this.hasInputTarget) this.inputMirrorTarget.scrollTop = this.inputTarget.scrollTop
  }

  // Writes text into el, wrapping each @mention of one of the user's pets in .chat-mention.
  // Matches the server's rule (ChatbotAccountContext): @Name after a space or the start, ending
  // at a space, the end, or punctuation. Longer names first, so "@Milo Jr" beats "@Milo".
  fillWithMentions(el, text) {
    el.textContent = ""
    const value = String(text || "")
    const names = (Array.isArray(this.petsValue) ? this.petsValue : [])
      .map((pet) => String(pet.name || ""))
      .filter(Boolean)
      .sort((a, b) => b.length - a.length)
    if (names.length === 0 || !value.includes("@")) {
      el.textContent = value
      return
    }

    const escaped = names.map((name) => name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"))
    const pattern = new RegExp(`(^|\\s)(@(?:${escaped.join("|")}))(?=$|\\s|[.,!?;:'")\\]\u200b])`, "gi")
    let last = 0
    value.replace(pattern, (match, lead, mention, offset) => {
      const start = offset + lead.length
      el.appendChild(document.createTextNode(value.slice(last, start)))
      const span = document.createElement("span")
      span.className = "chat-mention"
      span.textContent = mention
      el.appendChild(span)
      last = start + mention.length
      return match
    })
    el.appendChild(document.createTextNode(value.slice(last)))
  }

  // Puts a hidden, "is-pending" block into the layout, then fades it in on the next frame.
  revealBlock(el) {
    el.hidden = false
    void el.offsetHeight
    window.requestAnimationFrame(() => {
      el.classList.remove("is-pending")
      el.classList.add("is-revealed")
    })
  }

  // Scrolls just far enough to bring the top of a newly revealed card into view, never past
  // the answer the user is reading (a tall plan card would otherwise scroll the text away).
  scrollToShow(el) {
    if (!this.hasMessagesTarget) return
    const container = this.messagesTarget
    const top = el.getBoundingClientRect().top - container.getBoundingClientRect().top + container.scrollTop
    const target = Math.min(top - container.clientHeight * 0.35, container.scrollHeight - container.clientHeight)
    if (target > container.scrollTop) container.scrollTo({ top: target, behavior: "smooth" })
  }

  scrollMessagesToBottom(smooth) {
    if (!this.hasMessagesTarget) return
    this.messagesTarget.scrollTo({
      top: this.messagesTarget.scrollHeight,
      behavior: smooth ? "smooth" : "auto"
    })
  }

  showToast(title, message) {
    if (!this.hasToastTarget) {
      this.showError(message || title)
      return
    }
    if (this.toastTimer) {
      window.clearTimeout(this.toastTimer)
      this.toastTimer = null
    }
    if (this.hasToastTitleTarget) this.toastTitleTarget.textContent = title
    if (this.hasToastMessageTarget) this.toastMessageTarget.textContent = message
    this.toastTarget.hidden = false
    this.toastTimer = window.setTimeout(() => this.dismissToast(), 6500)
  }

  dismissToast() {
    if (this.toastTimer) {
      window.clearTimeout(this.toastTimer)
      this.toastTimer = null
    }
    if (this.hasToastTarget) this.toastTarget.hidden = true
  }

  showError(message) {
    if (!this.hasErrorBannerTarget) return
    this.errorBannerTarget.textContent = message
    this.errorBannerTarget.hidden = false
  }

  clearError() {
    this.dismissToast()
    if (!this.hasErrorBannerTarget) return
    this.errorBannerTarget.textContent = ""
    this.errorBannerTarget.hidden = true
  }

  toggleRail(event) {
    if (event) event.preventDefault()
    if (window.matchMedia("(max-width: 920px)").matches) {
      this.element.classList.toggle("is-rail-drawer-open")
    } else {
      this.element.classList.toggle("is-rail-collapsed")
    }
  }

  closeRail() {
    this.element.classList.remove("is-rail-drawer-open")
  }

  handleGlobalKeyDown(event) {
    if (event.key === "Escape") {
      this.closeAttachMenu()
      this.closeMentionMenu()
      this.dismissToast()
      if (this.element.classList.contains("is-rail-drawer-open")) {
        this.closeRail()
      }
    }
  }
}
