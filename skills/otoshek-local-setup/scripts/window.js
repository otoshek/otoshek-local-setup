// The small window on a Mac. Arguments: text file, app name, address, icon. It ends when the user stops the app.
ObjC.import("Cocoa");
function run(argv) {
  const [file, name, url, icon] = argv, app = $.NSApplication.sharedApplication;
  app.setActivationPolicy($.NSApplicationActivationPolicyRegular);
  const image = $.NSImage.alloc.initWithContentsOfFile(icon);
  if (!image.isNil()) app.setApplicationIconImage(image);
  const label = $.NSTextField.wrappingLabelWithString("");
  label.setFrame($.NSMakeRect(24, 64, 372, 130));
  label.setFont($.NSFont.systemFontOfSize(14));
  const button = (title, x, w, action) => {
    const b = $.NSButton.buttonWithTitleTargetAction(title, target, action);
    b.setFrame($.NSMakeRect(x, 16, w, 32));
    return b;
  };
  let open, stop, last = "";
  ObjC.registerSubclass({
    name: "OtoshekWindow",
    protocols: ["NSWindowDelegate", "NSApplicationDelegate"],
    methods: {
      "stop:": { types: ["void", ["id"]], implementation: () => app.terminate(null) },
      "open:": { types: ["void", ["id"]], implementation: () => $.NSWorkspace.sharedWorkspace.openURL($.NSURL.URLWithString(url)) },
      "windowWillClose:": { types: ["void", ["id"]], implementation: () => app.terminate(null) },
      "tick:": { types: ["void", ["id"]], implementation: () => {
        const text = ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(file, $.NSUTF8StringEncoding, null));
        if (!text || text === last) return;
        last = text;
        const state = text.split("\n")[0];
        label.setStringValue(text.slice(state.length + 1));
        open.setHidden(state !== "run");
        stop.setTitle(state === "error" ? "Close" : "Stop the app");
      } },
    },
  });
  const target = $.OtoshekWindow.alloc.init;
  open = button("Open in browser", 134, 134, "open:");
  stop = button("Stop the app", 276, 124, "stop:");
  const window = $.NSWindow.alloc.initWithContentRectStyleMaskBackingDefer($.NSMakeRect(0, 0, 420, 210),
    $.NSWindowStyleMaskTitled | $.NSWindowStyleMaskClosable | $.NSWindowStyleMaskMiniaturizable, $.NSBackingStoreBuffered, false);
  window.setTitle(name);
  window.setReleasedWhenClosed(false);
  window.setDelegate(target);
  [label, open, stop].forEach((v) => window.contentView.addSubview(v));
  // Cmd+Q
  const bar = $.NSMenu.alloc.init, item = $.NSMenuItem.alloc.init, menu = $.NSMenu.alloc.init;
  menu.addItemWithTitleActionKeyEquivalent("Stop the app", "terminate:", "q");
  item.setSubmenu(menu);
  bar.addItem(item);
  app.setMainMenu(bar);
  target["tick:"](null);
  $.NSTimer.scheduledTimerWithTimeIntervalTargetSelectorUserInfoRepeats(0.4, target, "tick:", null, true);
  window.center;
  window.makeKeyAndOrderFront(null);
  app.activateIgnoringOtherApps(true);
  app.run;
}
