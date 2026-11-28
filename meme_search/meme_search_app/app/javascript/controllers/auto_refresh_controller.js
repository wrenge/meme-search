import { Controller } from "@hotwired/stimulus";

// Reloads a <turbo-frame> from url on an interval while the page is visible.
// The frame markup has no src: a frame whose src points at its own page makes Turbo reject the response.
export default class extends Controller {
  static values = { url: String, interval: { type: Number, default: 3000 } };

  connect() {
    this.timer = setInterval(() => {
      if (document.visibilityState !== "visible") return;

      if (this.element.src) {
        this.element.reload();
      } else {
        this.element.src = this.urlValue;
      }
    }, this.intervalValue);
  }

  disconnect() {
    clearInterval(this.timer);
  }
}
