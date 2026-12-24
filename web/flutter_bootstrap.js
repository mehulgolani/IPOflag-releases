{{flutter_js}}
{{flutter_build_config}}
/* Everything lies next to this file, in a folder whose name changes with every version. See tools/web.sh */
const at = document.currentScript.src.replace(/[^/]*$/, '');
_flutter.loader.load({ config: { entrypointBaseUrl: at, assetBase: at, canvasKitBaseUrl: at + 'canvaskit/', canvasKitVariant: 'full' } });
