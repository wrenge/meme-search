# Inline SVG icons and icon-only buttons with tooltips.
#
# Icons are from Lucide (https://lucide.dev), ISC License,
# Copyright (c) Lucide Contributors / Cole Bemis (Feather).
module IconsHelper
  ICONS = {
    "arrow-left" => '<path d="m12 19-7-7 7-7"/><path d="M19 12H5"/>',
    "chevron-left" => '<path d="m15 18-6-6 6-6"/>',
    "chevron-right" => '<path d="m9 18 6-6-6-6"/>',
    "download" => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" x2="12" y1="15" y2="3"/>',
    "pencil" => '<path d="M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z"/><path d="m15 5 4 4"/>',
    "trash" => '<path d="M3 6h18"/><path d="M19 6v14c0 1-1 2-2 2H7c-1 0-2-1-2-2V6"/><path d="M8 6V4c0-1 1-2 2-2h4c1 0 2 1 2 2v2"/><line x1="10" x2="10" y1="11" y2="17"/><line x1="14" x2="14" y1="11" y2="17"/>',
    "more" => '<circle cx="12" cy="12" r="1"/><circle cx="12" cy="5" r="1"/><circle cx="12" cy="19" r="1"/>',
    "x" => '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
    "plus" => '<path d="M5 12h14"/><path d="M12 5v14"/>',
    "check" => '<path d="M20 6 9 17l-5-5"/>',
    "circle-check" => '<circle cx="12" cy="12" r="10"/><path d="m9 12 2 2 4-4"/>',
    "search" => '<circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>',
    "sparkles" => '<path d="M9.937 15.5A2 2 0 0 0 8.5 14.063l-6.135-1.582a.5.5 0 0 1 0-.962L8.5 9.936A2 2 0 0 0 9.937 8.5l1.582-6.135a.5.5 0 0 1 .963 0L14.063 8.5A2 2 0 0 0 15.5 9.937l6.135 1.581a.5.5 0 0 1 0 .964L15.5 14.063a2 2 0 0 0-1.437 1.437l-1.582 6.135a.5.5 0 0 1-.963 0z"/><path d="M20 3v4"/><path d="M22 5h-4"/><path d="M4 17v2"/><path d="M5 18H3"/>',
    "refresh" => '<path d="M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8"/><path d="M21 3v5h-5"/><path d="M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16"/><path d="M8 16H3v5"/>',
    "folder-plus" => '<path d="M12 10v6"/><path d="M9 13h6"/><path d="M20 20a2 2 0 0 0 2-2V8a2 2 0 0 0-2-2h-7.9a2 2 0 0 1-1.69-.9L9.6 3.9A2 2 0 0 0 7.93 3H4a2 2 0 0 0-2 2v13a2 2 0 0 0 2 2Z"/>',
    "image-plus" => '<path d="M16 5h6"/><path d="M19 2v6"/><path d="M21 11.5V19a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h7.5"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/><circle cx="9" cy="9" r="2"/>',
    "image-minus" => '<path d="M21 9v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h7"/><line x1="16" x2="22" y1="5" y2="5"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/>',
    "share" => '<circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><line x1="8.59" x2="15.42" y1="13.51" y2="17.49"/><line x1="15.41" x2="8.59" y1="6.51" y2="10.49"/>',
    "activity" => '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
    "ban" => '<circle cx="12" cy="12" r="10"/><path d="m4.9 4.9 14.2 14.2"/>',
    "upload" => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" x2="12" y1="3" y2="15"/>',
    "settings" => '<path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/>',
    "log-out" => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" x2="9" y1="12" y2="12"/>',
    "sliders" => '<line x1="21" x2="14" y1="4" y2="4"/><line x1="10" x2="3" y1="4" y2="4"/><line x1="21" x2="12" y1="12" y2="12"/><line x1="8" x2="3" y1="12" y2="12"/><line x1="21" x2="16" y1="20" y2="20"/><line x1="12" x2="3" y1="20" y2="20"/><line x1="14" x2="14" y1="2" y2="6"/><line x1="8" x2="8" y1="10" y2="14"/><line x1="16" x2="16" y1="18" y2="22"/>',
    "circle-user" => '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="10" r="3"/><path d="M7 20.662V19a2 2 0 0 1 2-2h6a2 2 0 0 1 2 2v1.662"/>',
    "chevron-down" => '<path d="m6 9 6 6 6-6"/>'
  }.freeze

  ICON_BUTTON_CLASSES = "group relative inline-flex items-center justify-center w-10 h-10 rounded-full " \
    "text-slate-700 dark:text-slate-200 hover:bg-slate-200 dark:hover:bg-slate-700 " \
    "focus:outline-none focus-visible:ring-2 focus-visible:ring-indigo-500 transition cursor-pointer"

  MENU_ITEM_CLASSES = "w-full flex items-center gap-3 px-4 py-2 text-sm text-left text-slate-700 dark:text-slate-200 " \
    "hover:bg-slate-100 dark:hover:bg-slate-700 cursor-pointer"

  def icon(name, classes: "w-5 h-5")
    tag.svg(ICONS.fetch(name).html_safe, class: classes, xmlns: "http://www.w3.org/2000/svg", viewBox: "0 0 24 24",
      fill: "none", stroke: "currentColor", "stroke-width": 2, "stroke-linecap": "round", "stroke-linejoin": "round",
      "aria-hidden": "true")
  end

  # Icon-only controls. The label is the accessible name and the hover/focus tooltip.
  def icon_link(name, label, url, classes: nil, **options)
    link_to url, class: [ ICON_BUTTON_CLASSES, classes ], **options, aria: { label: label, **options.fetch(:aria, {}) } do
      icon(name) + tooltip(label)
    end
  end

  def icon_button(name, label, classes: nil, **options)
    button_tag type: "button", class: [ ICON_BUTTON_CLASSES, classes ], **options, aria: { label: label, **options.fetch(:aria, {}) } do
      icon(name) + tooltip(label)
    end
  end

  def icon_button_to(name, label, url, classes: nil, **options)
    button_to url, class: [ ICON_BUTTON_CLASSES, classes ], **options, aria: { label: label, **options.fetch(:aria, {}) } do
      icon(name) + tooltip(label)
    end
  end

  # Dropdown menu entries: icon + name.
  def menu_button(name, label, **options)
    button_tag type: "button", class: MENU_ITEM_CLASSES, role: "menuitem", **options do
      icon(name, classes: "w-4 h-4") + tag.span(label)
    end
  end

  def menu_button_to(name, label, url, **options)
    button_to url, class: MENU_ITEM_CLASSES, role: "menuitem", **options do
      icon(name, classes: "w-4 h-4") + tag.span(label)
    end
  end

  private

  def tooltip(label)
    tag.span(label, "aria-hidden": "true",
      class: "pointer-events-none absolute top-full left-1/2 -translate-x-1/2 mt-2 whitespace-nowrap rounded-md " \
        "bg-slate-900 px-2 py-1 text-xs font-medium text-white opacity-0 shadow-lg transition " \
        "group-hover:opacity-100 group-focus-visible:opacity-100 group-aria-expanded:!opacity-0 z-50")
  end
end
