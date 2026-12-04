// Loaded before the sample scripts when OPENFL_TRACE_STARLING is enabled.
(() => {
  const entries = [];
  const counts = Object.create(null);
  const describe = value => {
    if (value instanceof Error) return value.stack || String(value);
    if (typeof value === 'function') return value.prototype?.ROYALE_CLASS_INFO?.names?.[0]?.qName || value.name;
    if (Array.isArray(value)) return value.map(item =>
      Array.isArray(item) ? Object.prototype.toString.call(item) : describe(item));
    if (typeof value === 'bigint') return String(value);
    return value == null || typeof value !== 'object' ? value : Object.prototype.toString.call(value);
  };
  function log(label, ...args) {
    counts[label] = (counts[label] || 0) + 1;
    if (['Stage.event.enterFrame', 'Starling.onEnterFrame', 'Starling.nextFrame', 'Starling.render'].includes(label)
        && counts[label] > 1) return;
    entries.push([label, ...args.map(describe)]);
  }
  function traceMethod(object, name, label, results = false) {
    if (typeof object?.[name] !== 'function') return;
    const original = object[name];
    const traced = function (...args) {
      log(label, ...args);
      try {
        const value = original.apply(this, args);
        if (results) log(label + ':return', value);
        return value;
      } catch (error) {
        log(label + ':throw', error);
        throw error;
      }
    };
    Object.defineProperty(traced, 'length', { value: original.length });
    object[name] = traced;
  }
  for (const name of ['debug', 'log', 'info', 'warn', 'error', 'trace', 'assert', 'dir', 'table']) {
    traceMethod(console, name, 'console.' + name);
  }
  window.addEventListener('error', event => log('error', event.error || event.message || event.target?.src), true);
  window.addEventListener('unhandledrejection', event => log('unhandledrejection', event.reason));
  const then = Promise.prototype.then;
  Promise.prototype.then = function (fulfilled, rejected) {
    return then.call(this, fulfilled, typeof rejected !== 'function' ? rejected : function (reason) {
      log('handledRejection', reason);
      return rejected.call(this, reason);
    });
  };
  window.openflStarlingTrace = { entries, counts };
  window.traceOpenFLStarling = stage => {
    log('Capabilities.version', openfl.system.Capabilities.version);
    const type = starling.core.Starling;
    for (const name of ['initialize', 'initializeRoot', 'onContextCreated', 'onContextRestored',
      'onStage3DError', 'onEnterFrame', 'handleLostContext']) {
      traceMethod(type.prototype, 'starling_core_Starling_' + name, 'Starling.' + name);
    }
    for (const name of ['start', 'nextFrame', 'stopWithFatalError', 'render', 'handleLostContext']) {
      traceMethod(type.prototype, name, 'Starling.' + name);
    }
    traceMethod(starling.rendering.Painter.prototype, 'requestContext3D', 'Painter.requestContext3D');
    for (const name of ['onAddedToStage', 'start']) {
      traceMethod(Demo_Web.prototype, 'Demo_Web_' + name, 'Demo_Web.' + name);
    }
    for (const name of ['getQualifiedClassName', 'getDefinitionByName']) {
      traceMethod(openfl.utils, name, 'openfl.utils.' + name, true);
    }
    const layer = stage?.stage3Ds?.[0];
    log('stage3D.available', !!layer);
    // Royale treats own methods as already bound when it creates AS3 method closures.
    const stage3DPrototype = layer && Object.getPrototypeOf(layer);
    for (const name of ['requestContext3DMatchingProfiles', 'requestContext3D']) {
      traceMethod(stage3DPrototype, name, 'Stage3D.' + name);
    }
    for (const event of ['context3DCreate', 'error']) {
      layer?.addEventListener(event, e => log('Stage3D.event.' + event, e.text));
    }
    stage?.addEventListener('enterFrame', () => log('Stage.event.enterFrame'));
  };
})();
