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
