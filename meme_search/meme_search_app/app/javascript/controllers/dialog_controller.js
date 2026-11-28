import { Controller } from "@hotwired/stimulus";

// Opens native <dialog> windows by id and closes them on the close button or a backdrop click.
//   <button data-action="dialog#open" data-dialog-id-param="album_picker_dialog">
//   <dialog id="album_picker_dialog" data-action="click->dialog#backdrop">
export default class extends Controller {
  open(event) {
    const dialog = document.getElementById(event.params.id);
    if (!dialog) return;

    dialog.showModal();
    dialog.querySelector("[autofocus]")?.focus();
  }

  close(event) {
    event.target.closest("dialog")?.close();
  }

  backdrop(event) {
    if (event.target === event.currentTarget) event.currentTarget.close();
  }
}
