{{flutter_js}}
{{flutter_build_config}}

// Why: older Flutter Hosting builds registered a PWA service worker that
// precached main.dart.js. The phone has no SW, so reviewers saw "new chat"
// on iPhone and a frozen shell on web.app. Skip SW registration entirely and
// always pull the entrypoint from the network (Cache-Control is no-cache).
_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
  },
});
