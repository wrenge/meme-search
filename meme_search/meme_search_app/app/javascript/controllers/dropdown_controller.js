import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["menu"];

  connect() {
    this.closeOnOutsideClick = this.closeOnOutsideClick.bind(this);
  }

  toggle(event) {
    event.stopPropagation();
    this.trigger = event.currentTarget;
    if (this.menuTarget.classList.contains("hidden")) {
      this.menuTarget.classList.remove("hidden");
      this.trigger.setAttribute("aria-expanded", "true");
      document.addEventListener("click", this.closeOnOutsideClick);
    } else {
      this.close();
    }
  }

  close() {
    this.menuTarget.classList.add("hidden");
    this.trigger?.setAttribute("aria-expanded", "false");
    document.removeEventListener("click", this.closeOnOutsideClick);
  }

  closeOnOutsideClick(event) {
    if (!this.element.contains(event.target)) {
      this.close();
    }
  }

  disconnect() {
    document.removeEventListener("click", this.closeOnOutsideClick);
  }
}
