import { Controller } from "@hotwired/stimulus";

// Points the "Add to album" form at the album chosen in the select.
export default class extends Controller {
  static targets = ["select"];

  retarget() {
    this.element.action = this.element.action.replace(
      /\/albums\/\d+\//,
      `/albums/${encodeURIComponent(this.selectTarget.value)}/`,
    );
  }
}
