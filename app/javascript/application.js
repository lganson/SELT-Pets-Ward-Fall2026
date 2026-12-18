// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

// Ensure forward page navigations (e.g. clicking a card from mid-way down /browse)
// always land at the top of the destination page, while preserving scroll on
// same-path filter updates, #hash anchors, and browser Back ("restore") visits.
let previousPathname = window.location.pathname
let lastVisitAction = null

document.addEventListener("turbo:visit", (event) => {
  lastVisitAction = event.detail?.action || null
})

function resetScrollIfPageChanged() {
  const currentPathname = window.location.pathname
  const pathnameChanged = currentPathname !== previousPathname
  previousPathname = currentPathname

  if (pathnameChanged && lastVisitAction !== "restore" && !window.location.hash) {
    window.scrollTo({ top: 0, left: 0, behavior: "instant" })
    requestAnimationFrame(() => window.scrollTo({ top: 0, left: 0, behavior: "instant" }))
  }
}

document.addEventListener("turbo:load", resetScrollIfPageChanged)
