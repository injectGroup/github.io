{{flutter_js}}
{{flutter_build_config}}

// Why: older Flutter Hosting builds registered a PWA service worker that
// precached main.dart.js. The phone has no SW, so reviewers saw "new chat"
// on iPhone and a frozen shell on web.app. Skip SW registration entirely and
// always pull the entrypoint from the network (Cache-Control is no-cache).
//
// Also append a ship query to mainJsPath so intermediaries cannot reuse a
// previously cached entrypoint blob under the bare filename.
(function () {
  var ship = '1.0.0+15';
  try {
    var builds = (_flutter.buildConfig && _flutter.buildConfig.builds) || [];
    builds.forEach(function (b) {
      if (b && b.mainJsPath && b.mainJsPath.indexOf('?') === -1) {
        b.mainJsPath = b.mainJsPath + '?v=' + encodeURIComponent(ship);
      }
    });
  } catch (e) {}
})();

_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
  },
});
