import { Controller } from "@hotwired/stimulus";

// Client-side search over a short list: hides items whose data-name does not contain the query.
export default class extends Controller {
  static targets = ["item", "empty"];

  filter(event) {
    const query = event.target.value.trim().toLowerCase();
    let shown = 0;
    this.itemTargets.forEach((item) => {
      item.hidden = query !== "" && !item.dataset.name.includes(query);
      if (!item.hidden) shown += 1;
    });
    if (this.hasEmptyTarget) this.emptyTarget.hidden = shown > 0;
  }
}
