import { Controller } from "@hotwired/stimulus";
import { Turbo } from "@hotwired/turbo-rails";

// Keyboard navigation on the meme page: ← previous, → next, Esc back to the list.
export default class extends Controller {
  static values = { previous: String, next: String, back: String };

  connect() {
    this.onKeydown = this.onKeydown.bind(this);
    document.addEventListener("keydown", this.onKeydown);
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown);
  }

  onKeydown(event) {
    if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
    if (document.querySelector("dialog[open]")) return;
    const target = event.target;
    if (target.isContentEditable || ["INPUT", "TEXTAREA", "SELECT"].includes(target.tagName)) return;
    if (target.closest?.("[role='menu']:not(.hidden)")) return;

    const url = { ArrowLeft: this.previousValue, ArrowRight: this.nextValue, Escape: this.backValue }[event.key];
    if (!url) return;

    event.preventDefault();
    Turbo.visit(url);
  }
}
