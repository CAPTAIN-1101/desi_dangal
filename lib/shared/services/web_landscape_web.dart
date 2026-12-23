import "dart:js_interop";

// Defined in web/index.html (mobile-only fullscreen + landscape lock).
@JS("ddEnterLandscape")
external JSFunction? get _enterFn;

@JS("ddExitLandscape")
external JSFunction? get _exitFn;

void enterLandscape() => _enterFn?.callAsFunction();

void exitLandscape() => _exitFn?.callAsFunction();
