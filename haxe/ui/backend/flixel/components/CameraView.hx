package haxe.ui.backend.flixel.components;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxSprite;
import openfl.display.BitmapData;
import openfl.geom.Matrix;

class CameraView extends SpriteWrapper {
    public var targetCamera(default, set):FlxCamera = null;
    public var refreshRate:Float = 0;
    public var resolutionScale(default, set):Float = 0.5;
    public var live:Bool = true;
    public var allowPan:Bool = false;
    public var allowZoom:Bool = false;
    public var minZoom:Float = 0.1;
    public var maxZoom:Float = 8;
    public var wheelZoomStep:Float = 0.1;
    public var onCameraMoved:FlxCamera->Void = null;

    private var _dragging:Bool = false;
    private var _lastX:Float = 0;
    private var _lastY:Float = 0;
    private var _pinchDistance:Float = 0;

    private var _view:FlxSprite;
    private var _bitmap:BitmapData = null;
    private var _captureMatrix:Matrix = new Matrix();
    private var _elapsed:Float = 0;

    public function new() {
        super();
        scaleMode = "fit";
        _view = new FlxSprite();
        _view.antialiasing = true;
        destroySpriteOnRemove = true;
        sprite = _view;
    }

    private function set_targetCamera(value:FlxCamera):FlxCamera {
        targetCamera = value;
        _elapsed = 0;
        capture();
        return value;
    }

    private function set_resolutionScale(value:Float):Float {
        resolutionScale = Math.max(0.05, Math.min(1, value));
        disposeBitmap();
        capture();
        return resolutionScale;
    }

    public override function update(elapsed:Float) {
        super.update(elapsed);
        if (targetCamera != null && (allowPan || allowZoom)) {
            handleInput();
        }
        if (!live || targetCamera == null) {
            return;
        }
        _elapsed += elapsed;
        if (refreshRate > 0 && _elapsed < 1 / refreshRate) {
            return;
        }
        _elapsed = 0;
        capture();
    }

    public function capture():Bool {
        if (targetCamera == null || targetCamera.canvas == null || targetCamera.width <= 0 || targetCamera.height <= 0) {
            return false;
        }
        var width = Std.int(Math.max(1, targetCamera.width * resolutionScale));
        var height = Std.int(Math.max(1, targetCamera.height * resolutionScale));
        var created = false;
        if (_bitmap == null || _bitmap.width != width || _bitmap.height != height) {
            disposeBitmap();
            _bitmap = new BitmapData(width, height, true, 0);
            created = true;
        }
        _bitmap.fillRect(_bitmap.rect, targetCamera.bgColor);
        _captureMatrix.identity();
        _captureMatrix.scale(resolutionScale, resolutionScale);
        try {
            _bitmap.draw(targetCamera.canvas, _captureMatrix, null, null, null, true);
        } catch (e:Dynamic) {
            return false;
        }
        if (created) {
            _view.loadGraphic(_bitmap, false, 0, 0, true);
            refreshSprite();
        } else {
            _view.dirty = true;
        }
        return true;
    }

    public function displayScale():Float {
        if (targetCamera == null || targetCamera.width <= 0) {
            return 1;
        }
        return Math.max(0.0001, Math.min(width / targetCamera.width, height / targetCamera.height));
    }

    public function viewToWorld(localX:Float, localY:Float):flixel.math.FlxPoint {
        var point = flixel.math.FlxPoint.get();
        if (targetCamera == null) {
            return point;
        }
        var scale = displayScale();
        var cameraX = localX / scale;
        var cameraY = localY / scale;
        point.x = targetCamera.scroll.x + (cameraX - targetCamera.width / 2) / targetCamera.zoom + targetCamera.width / 2;
        point.y = targetCamera.scroll.y + (cameraY - targetCamera.height / 2) / targetCamera.zoom + targetCamera.height / 2;
        return point;
    }

    public function zoomBy(factor:Float, ?localX:Float, ?localY:Float):Void {
        if (targetCamera == null || factor == 1) {
            return;
        }
        var anchorX = localX == null ? width / 2 : localX;
        var anchorY = localY == null ? height / 2 : localY;
        var before = viewToWorld(anchorX, anchorY);
        targetCamera.zoom = Math.max(minZoom, Math.min(maxZoom, targetCamera.zoom * factor));
        var after = viewToWorld(anchorX, anchorY);
        targetCamera.scroll.x += before.x - after.x;
        targetCamera.scroll.y += before.y - after.y;
        before.put();
        after.put();
        moved();
    }

    public function panBy(localDX:Float, localDY:Float):Void {
        if (targetCamera == null) {
            return;
        }
        var scale = displayScale() * targetCamera.zoom;
        targetCamera.scroll.x -= localDX / scale;
        targetCamera.scroll.y -= localDY / scale;
        moved();
    }

    private function moved():Void {
        if (onCameraMoved != null) {
            onCameraMoved(targetCamera);
        }
        if (!live) {
            capture();
        }
    }

    private function handleInput():Void {
        #if FLX_TOUCH
        var touches = FlxG.touches.list.filter(touch -> touch.pressed && hitTest(touch.screenX / haxe.ui.Toolkit.scaleX, touch.screenY / haxe.ui.Toolkit.scaleY));
        if (touches.length >= 2) {
            var a = touches[0];
            var b = touches[1];
            var ax = a.screenX / haxe.ui.Toolkit.scaleX;
            var ay = a.screenY / haxe.ui.Toolkit.scaleY;
            var bx = b.screenX / haxe.ui.Toolkit.scaleX;
            var by = b.screenY / haxe.ui.Toolkit.scaleY;
            var distance = Math.sqrt(Math.pow(ax - bx, 2) + Math.pow(ay - by, 2));
            var centerX = (ax + bx) / 2 - screenLeft;
            var centerY = (ay + by) / 2 - screenTop;
            if (_pinchDistance > 0 && allowZoom) {
                zoomBy(distance / _pinchDistance, centerX, centerY);
            }
            if (_dragging && allowPan) {
                panBy(centerX - _lastX, centerY - _lastY);
            }
            _pinchDistance = distance;
            _lastX = centerX;
            _lastY = centerY;
            _dragging = true;
            return;
        }
        _pinchDistance = 0;
        #end

        #if FLX_MOUSE
        var mouseX = FlxG.mouse.screenX / haxe.ui.Toolkit.scaleX;
        var mouseY = FlxG.mouse.screenY / haxe.ui.Toolkit.scaleY;
        var over = hitTest(mouseX, mouseY);
        if (allowZoom && over && FlxG.mouse.wheel != 0) {
            zoomBy(1 + FlxG.mouse.wheel * wheelZoomStep, mouseX - screenLeft, mouseY - screenTop);
        }
        if (allowPan) {
            if (FlxG.mouse.justPressed && over) {
                _dragging = true;
                _lastX = mouseX - screenLeft;
                _lastY = mouseY - screenTop;
            } else if (_dragging && FlxG.mouse.pressed) {
                var localX = mouseX - screenLeft;
                var localY = mouseY - screenTop;
                panBy(localX - _lastX, localY - _lastY);
                _lastX = localX;
                _lastY = localY;
            } else if (!FlxG.mouse.pressed) {
                _dragging = false;
            }
        }
        #else
        _dragging = false;
        #end
    }

    public function snapshot():BitmapData {
        return _bitmap == null ? null : _bitmap.clone();
    }

    private function disposeBitmap() {
        if (_bitmap != null) {
            _bitmap.dispose();
            _bitmap = null;
        }
    }

    public override function destroy():Void {
        live = false;
        targetCamera = null;
        disposeBitmap();
        super.destroy();
    }
}
