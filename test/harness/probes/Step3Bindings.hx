#if (flight >= "0.6.0")
import flight.Signals;
import flight.Node;
import flight.Scene2D;

class Step3Bindings {
    static function main():Void {
        var scope = createSignalScope();
        disconnectSignalScope(scope);
        freeSignalScope(scope);
        var timers = createSignalTimerState();
        freeSignalTimerState(timers);
        Sys.println("PASS Signals owned scope/timer-state lifecycle (no listener bridge)");

        var viewport = createViewport();
        viewport.width = 640;
        viewport.height = 320;
        var aspect = getViewportAspect(viewport);
        freeViewport(viewport);
        if (aspect != 2) throw "viewport aspect";
        var order = createNodeOrderList();
        clearNodeOrderList(order);
        disposeNodeOrderList(order);
        freeNodeOrderList(order);
        if (computeScene2dFitScale(100, 50, 300, 100) != 2) throw "fit scale";
        if (computeScene2dFitFillScale(100, 50, 300, 100) != 3) throw "fill scale";
        Sys.println("PASS Node owned viewport/order-list and scalar layout helpers (no node handles)");

        var runtime = createScene2dRuntime();
        freeScene2Druntime(runtime);
        var data = createSpriteData();
        freeSpriteData(data);
        Sys.println("PASS Scene2D owned runtime/data lifecycle (no published scene/sprite handles)");
    }
}

#else
#error "Step3Bindings requires Flight 0.6.0 native bindings"
#end
