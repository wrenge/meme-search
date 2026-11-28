import { Controller } from "@hotwired/stimulus";

// Immich-style multi-select for meme cards.
//
// Items: elements with data-selection-target="item" and data-meme-id. The same meme may appear
// in several views (list, grid, masonry); all copies share one selected state.
// - The check button on a card toggles it. Shift+click selects a range.
// - While anything is selected, clicking a card toggles it instead of opening it.
// - always: clicking a card always toggles it (picker windows).
// Forms with data-action="submit->selection#fillIds" receive image_core_ids[] on submit.
export default class extends Controller {
  static targets = ["item", "toolbar", "count"];
  static values = { always: Boolean };

  connect() {
    this.selected = new Set();
    this.lastId = null;
    this.onKeydown = this.onKeydown.bind(this);
    document.addEventListener("keydown", this.onKeydown);
    this.render();
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown);
  }

  // Re-apply the state to items that were (re)rendered, e.g. a picker page loaded in a turbo frame.
  itemTargetConnected() {
    if (this.selected) this.render();
  }

  toggle(event) {
    event.preventDefault();
    event.stopPropagation();
    this.toggleItem(event.currentTarget.closest("[data-selection-target='item']"), event.shiftKey);
  }

  // Card click: open the meme unless selecting.
  open(event) {
    if (!this.alwaysValue && this.selected.size === 0) return;

    event.preventDefault();
    this.toggleItem(event.currentTarget.closest("[data-selection-target='item']"), event.shiftKey);
  }

  clear() {
    this.selected.clear();
    this.lastId = null;
    this.render();
  }

  fillIds(event) {
    const form = event.target;
    form.querySelectorAll("input[data-selection-id]").forEach((input) => input.remove());
    this.selected.forEach((id) => {
      const input = document.createElement("input");
      input.type = "hidden";
      input.name = "image_core_ids[]";
      input.value = id;
      input.dataset.selectionId = "";
      form.appendChild(input);
    });
  }

  toggleItem(item, range) {
    if (!item) return;

    const id = item.dataset.memeId;
    if (range && this.lastId && this.lastId !== id) {
      const ids = this.visibleIds();
      const [from, to] = [ids.indexOf(this.lastId), ids.indexOf(id)].sort((a, b) => a - b);
      if (from >= 0) ids.slice(from, to + 1).forEach((rangeId) => this.selected.add(rangeId));
    } else if (this.selected.has(id)) {
      this.selected.delete(id);
    } else {
      this.selected.add(id);
    }
    this.lastId = id;
    this.render();
  }

  visibleIds() {
    const ids = this.itemTargets.filter((item) => item.offsetParent !== null).map((item) => item.dataset.memeId);
    return [...new Set(ids)];
  }

  onKeydown(event) {
    if (event.key === "Escape" && this.selected.size > 0 && !document.querySelector("dialog[open]")) {
      this.clear();
    }
  }

  render() {
    this.itemTargets.forEach((item) => {
      item.dataset.selected = this.selected.has(item.dataset.memeId) ? "true" : "false";
    });
    this.toolbarTargets.forEach((toolbar) => toolbar.classList.toggle("hidden", this.selected.size === 0));
    this.countTargets.forEach((count) => {
      count.textContent = `${this.selected.size} selected`;
    });
  }
}
