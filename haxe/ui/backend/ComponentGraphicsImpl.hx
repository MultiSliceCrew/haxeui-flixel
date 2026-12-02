package haxe.ui.backend;

import flixel.FlxSprite;
import haxe.io.Bytes;
import haxe.ui.core.Component;
import haxe.ui.loaders.image.ImageLoader;
import haxe.ui.util.Color;
import haxe.ui.util.Variant;
import haxe.ui.graphics.GradientType;
import openfl.display.BitmapData;
import openfl.display.GradientType as FlashGradientType;
import openfl.display.GraphicsPath;
import openfl.display.GraphicsPathCommand;
import openfl.display.Sprite;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFieldAutoSize;
import openfl.text.TextFormat;
import openfl.utils.ByteArray;

typedef GradientFill = {
    var type:GradientType;
    var colors:Array<Color>;
    var alphas:Array<Float>;
    var ratios:Array<Float>;
    var angle:Float;
}

@:allow(haxe.ui.backend.ComponentGraphicsSprite)
class ComponentGraphicsImpl extends ComponentGraphicsBase {
    private var _hasSize:Bool = false;
    private var bitmapData:BitmapData = null;
    private var sprite:ComponentGraphicsSprite;

    private var flashGfxSprite:Sprite = new Sprite();

    private var _currentFillColor:Null<Color> = null;
    private var _currentFillAlpha:Null<Float> = null;
    private var _globalFillColor:Null<Color> = null;
    private var _globalFillAlpha:Null<Float> = null;

    private var _globalLineThickness:Null<Float> = null;
    private var _globalLineColor:Null<Color> = null;
    private var _globalLineAlpha:Null<Float> = null;

    private var currentPath:GraphicsPath;

    private var _currentGradient:GradientFill = null;
    private var _globalGradient:GradientFill = null;
    private var _pathMinX:Float = 0;
    private var _pathMinY:Float = 0;
    private var _pathMaxX:Float = 0;
    private var _pathMaxY:Float = 0;

    public function new(component:Component) {
        super(component);
        sprite = new ComponentGraphicsSprite(this);
        sprite.active = false;
        sprite.visible = false;
        _component.add(sprite);
    }

    public override function clear() {
        super.clear();
        if (!_hasSize) {
            return;
        }
        flashGfxSprite.graphics.clear();
        flashGfxSprite.removeChildren();
        if (bitmapData != null) {
            bitmapData.dispose();
            bitmapData = null;
        }

        sprite.pixels.fillRect(sprite.pixels.rect, 0x00000000);
        sprite._needsDraw = true;
    }

    public override function setPixel(x:Float, y:Float, color:Color) {
        super.setPixel(x, y, color);
        if (!_hasSize) {
            return;
        }
        flashGfxSprite.graphics.beginFill(color);
        flashGfxSprite.graphics.drawRect(x, y, 1, 1);
        flashGfxSprite.graphics.endFill();
        sprite._needsDraw = true;
    }

    public override function setPixels(pixels:Bytes) {
        super.setPixels(pixels);
        if (!_hasSize) {
            return;
        }

        var w = Std.int(_component.width);
        var h = Std.int(_component.height);

        if (bitmapData != null && (bitmapData.width != w || bitmapData.height != h)) {
            bitmapData.dispose();
            bitmapData = null;
        }

        if (bitmapData == null) {
            bitmapData = new BitmapData(w, h, true, 0x00000000);
        }

        // convert RGBA -> ARGB (well, actually BGRA for some reason)
        var bytesData = pixels.getData();
        var length:Int = pixels.length;
        var newPixels = Bytes.alloc(length);
        var i:Int = 0;
        while (i < length) {
            var r = Bytes.fastGet(bytesData, i + 0);
            var g = Bytes.fastGet(bytesData, i + 1);
            var b = Bytes.fastGet(bytesData, i + 2);
            var a = Bytes.fastGet(bytesData, i + 3);
            newPixels.set(i + 0, b);
            newPixels.set(i + 1, g);
            newPixels.set(i + 2, r);
            newPixels.set(i + 3, a);
            i += 4;
        }
        var byteArray = ByteArray.fromBytes(newPixels);
        bitmapData.setPixels(new Rectangle(0, 0, bitmapData.width, bitmapData.height), byteArray);

        ensureSize(w, h);
        sprite.visible = (w > 0 && h > 0);
        sprite._needsDraw = true;
    }

    private function ensureSize(w:Int, h:Int) {
        if (w <= 0 || h <= 0) {
            return;
        }
        if (sprite.pixels == null || sprite.pixels.width != w || sprite.pixels.height != h) {
            sprite.makeGraphic(w, h, 0x00000000, true);
        }
    }

    private override function hasNativeShapes():Bool {
        return true;
    }

    private function beginShapeFill(x:Float, y:Float, width:Float, height:Float):Bool {
        if (_currentGradient != null && _currentGradient.colors.length > 0) {
            var gradient = _currentGradient;
            var matrix = new Matrix();
            matrix.createGradientBox(Math.max(1, width), Math.max(1, height), gradient.angle * Math.PI / 180, x, y);
            var colors:Array<Int> = [for (c in gradient.colors) (c : Int)];
            var ratios:Array<Int> = [for (r in gradient.ratios) Std.int(Math.max(0, Math.min(255, r * 255)))];
            var type = gradient.type == RADIAL ? FlashGradientType.RADIAL : FlashGradientType.LINEAR;
            flashGfxSprite.graphics.beginGradientFill(type, colors, gradient.alphas, ratios, matrix);
            return true;
        }
        if (_currentFillColor != null) {
            flashGfxSprite.graphics.beginFill(_currentFillColor, _currentFillAlpha);
            return true;
        }
        return false;
    }

    private function trackPoint(x:Float, y:Float) {
        if (currentPath == null) {
            return;
        }
        if (currentPath.commands == null || currentPath.commands.length == 0) {
            _pathMinX = _pathMaxX = x;
            _pathMinY = _pathMaxY = y;
            return;
        }
        _pathMinX = Math.min(_pathMinX, x);
        _pathMinY = Math.min(_pathMinY, y);
        _pathMaxX = Math.max(_pathMaxX, x);
        _pathMaxY = Math.max(_pathMaxY, y);
    }

    public override function ellipse(x:Float, y:Float, width:Float, height:Float) {
        super.ellipse(x, y, width, height);
        if (!_hasSize) {
            return;
        }
        var filled = beginShapeFill(x, y, width, height);
        flashGfxSprite.graphics.drawEllipse(x, y, width, height);
        if (filled) {
            flashGfxSprite.graphics.endFill();
        }
        sprite._needsDraw = true;
    }

    public override function roundedRectangle(x:Float, y:Float, width:Float, height:Float, radius:Float) {
        super.roundedRectangle(x, y, width, height, radius);
        if (!_hasSize) {
            return;
        }
        var r = Math.max(0, Math.min(radius, Math.min(width, height) / 2));
        var filled = beginShapeFill(x, y, width, height);
        flashGfxSprite.graphics.drawRoundRect(x, y, width, height, r * 2, r * 2);
        if (filled) {
            flashGfxSprite.graphics.endFill();
        }
        sprite._needsDraw = true;
    }

    public override function polygon(points:Array<Float>) {
        super.polygon(points);
        if (!_hasSize || points.length < 4) {
            return;
        }
        var minX = points[0];
        var minY = points[1];
        var maxX = minX;
        var maxY = minY;
        var i = 2;
        while (i + 1 < points.length) {
            minX = Math.min(minX, points[i]);
            minY = Math.min(minY, points[i + 1]);
            maxX = Math.max(maxX, points[i]);
            maxY = Math.max(maxY, points[i + 1]);
            i += 2;
        }
        var filled = beginShapeFill(minX, minY, maxX - minX, maxY - minY);
        flashGfxSprite.graphics.moveTo(points[0], points[1]);
        i = 2;
        while (i + 1 < points.length) {
            flashGfxSprite.graphics.lineTo(points[i], points[i + 1]);
            i += 2;
        }
        flashGfxSprite.graphics.lineTo(points[0], points[1]);
        if (filled) {
            flashGfxSprite.graphics.endFill();
        }
        sprite._needsDraw = true;
    }

    public override function arc(x:Float, y:Float, radius:Float, startAngle:Float, endAngle:Float) {
        super.arc(x, y, radius, startAngle, endAngle);
        if (!_hasSize) {
            return;
        }
        var points = arcPoints(x, y, radius, startAngle, endAngle);
        if (currentPath != null) {
            trackPoint(points[0], points[1]);
            if (currentPath.commands == null || currentPath.commands.length == 0) {
                currentPath.moveTo(points[0], points[1]);
            } else {
                currentPath.lineTo(points[0], points[1]);
            }
            var i = 2;
            while (i + 1 < points.length) {
                trackPoint(points[i], points[i + 1]);
                currentPath.lineTo(points[i], points[i + 1]);
                i += 2;
            }
            return;
        }
        flashGfxSprite.graphics.moveTo(points[0], points[1]);
        var i = 2;
        while (i + 1 < points.length) {
            flashGfxSprite.graphics.lineTo(points[i], points[i + 1]);
            i += 2;
        }
        sprite._needsDraw = true;
    }

    public override function gradientStyle(type:GradientType, colors:Array<Color>, alphas:Array<Float> = null, ratios:Array<Float> = null, angle:Float = 0) {
        super.gradientStyle(type, colors, alphas, ratios, angle);
        if (alphas == null) {
            alphas = [for (_ in colors) 1.0];
        }
        if (ratios == null) {
            ratios = [for (i in 0...colors.length) colors.length > 1 ? i / (colors.length - 1) : 0];
        }
        var gradient:GradientFill = {type: type, colors: colors.copy(), alphas: alphas.copy(), ratios: ratios.copy(), angle: angle};
        if (currentPath == null) {
            _globalGradient = gradient;
        }
        _currentGradient = gradient;
    }

    public override function text(text:String, x:Float, y:Float, color:Color = 0x000000, size:Float = 13) {
        super.text(text, x, y, color, size);
        if (!_hasSize) {
            return;
        }
        var field = new TextField();
        field.selectable = false;
        field.mouseEnabled = false;
        field.autoSize = TextFieldAutoSize.LEFT;
        field.defaultTextFormat = new TextFormat(null, Std.int(size), color);
        field.text = text;
        field.x = x;
        field.y = y;
        flashGfxSprite.addChild(field);
        sprite._needsDraw = true;
    }

    public override function moveTo(x:Float, y:Float) {
        super.moveTo(x, y);
        if (!_hasSize) {
            return;
        }
        if (currentPath != null) {
            trackPoint(x, y);
            currentPath.moveTo(x, y);
        } else {
            flashGfxSprite.graphics.moveTo(x, y);
            sprite._needsDraw = true;
        }
    }

    public override function lineTo(x:Float, y:Float) {
        super.lineTo(x, y);
        if (!_hasSize) {
            return;
        }
        if (currentPath != null) {
            trackPoint(x, y);
            currentPath.lineTo(x, y);
        } else {
            flashGfxSprite.graphics.lineTo(x, y);
            sprite._needsDraw = true;
        }
    }

    public override function strokeStyle(color:Null<Color>, thickness:Null<Float> = 1, alpha:Null<Float> = 1) {
        super.strokeStyle(color, thickness, alpha);
        if (!_hasSize) {
            return;
        }
        if (currentPath == null) { 
            _globalLineThickness = thickness;
            _globalLineColor = color;
            _globalLineAlpha = alpha;
        }
        
        flashGfxSprite.graphics.lineStyle(thickness, color, alpha);
    }

    public override function circle(x:Float, y:Float, radius:Float) {
        super.circle(x, y, radius);
        if (!_hasSize) {
            return;
        }
        var filled = beginShapeFill(x - radius, y - radius, radius * 2, radius * 2);
        flashGfxSprite.graphics.drawCircle(x, y, radius);
        if (filled) {
            flashGfxSprite.graphics.endFill();
        }
        sprite._needsDraw = true;
    }

    public override function fillStyle(color:Null<Color>, alpha:Null<Float> = 1) {
        super.fillStyle(color, alpha);
        if (!_hasSize) {
            return;
        }
        if (currentPath == null) {
            _globalFillColor = color;
            _globalFillAlpha = alpha;
            _globalGradient = null;
        }
        _currentFillColor = color;
        _currentFillAlpha = alpha;
        _currentGradient = null;
    }

    public override  function curveTo(controlX:Float, controlY:Float, anchorX:Float, anchorY:Float) {
        super.curveTo(controlX, controlY, anchorX, anchorY);
        if (!_hasSize) {
            return;
        }
        
        if (currentPath != null) {
            trackPoint(controlX, controlY);
            trackPoint(anchorX, anchorY);
            currentPath.curveTo(controlX, controlY, anchorX, anchorY);
        } else {
            flashGfxSprite.graphics.curveTo(controlX, controlY, anchorX, anchorY);
            sprite._needsDraw = true;
        }
    }

    public override function cubicCurveTo(controlX1:Float, controlY1:Float, controlX2:Float, controlY2:Float, anchorX:Float, anchorY:Float) {
        super.cubicCurveTo(controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
        if (!_hasSize) {
            return;
        }
        if (currentPath != null) {
            trackPoint(controlX1, controlY1);
            trackPoint(controlX2, controlY2);
            trackPoint(anchorX, anchorY);
            currentPath.cubicCurveTo(controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
        } else {
            flashGfxSprite.graphics.cubicCurveTo(controlX1, controlY1, controlX2, controlY2, anchorX, anchorY);
            sprite._needsDraw = true;
        }
    }

    public override function rectangle(x:Float, y:Float, width:Float, height:Float) {
        super.rectangle(x, y, width, height);
        if (!_hasSize) {
            return;
        }
        var filled = beginShapeFill(x, y, width, height);
        flashGfxSprite.graphics.drawRect(x, y, width, height);
        if (filled) {
            flashGfxSprite.graphics.endFill();
        }
        sprite._needsDraw = true;
    }

    public override function image(resource:Variant, x:Null<Float> = null, y:Null<Float> = null, width:Null<Float> = null, height:Null<Float> = null) {
        super.image(resource, x, y, width, height);
        if (!_hasSize) {
            return;
        }
        ImageLoader.instance.load(resource, function(imageInfo) {
            if (imageInfo != null) {
                if (x == null) x = 0;
                if (y == null) y = 0;
                if (width == null) width = imageInfo.width;
                if (height == null) height = imageInfo.height;
                
                var mat:Matrix = new Matrix();
                mat.scale(width / imageInfo.width, height / imageInfo.height);
                mat.translate(x, y);
                
                flashGfxSprite.graphics.beginBitmapFill(imageInfo.data.parent.bitmap, mat);
                flashGfxSprite.graphics.drawRect(x, y, width, height);
                flashGfxSprite.graphics.endFill();
                sprite._needsDraw = true;
            } else {
                trace("could not load: " + resource);
            }
        });
    }

    public override function beginPath() {
        super.beginPath();
        if (!_hasSize) {
            return;
        }
        currentPath = new GraphicsPath();
    }

    public override function closePath() {
        super.closePath();
        if (!_hasSize) {
            return;
        }
        if (currentPath != null && currentPath.commands != null && currentPath.commands.length > 0) {
            var filled = beginShapeFill(_pathMinX, _pathMinY, _pathMaxX - _pathMinX, _pathMaxY - _pathMinY);
            if (currentPath.commands[0] != GraphicsPathCommand.MOVE_TO) {
                currentPath.commands.insertAt(0, GraphicsPathCommand.MOVE_TO);
                #if !flash
                @:privateAccess currentPath.data.insertAt(0, flashGfxSprite.graphics.__positionX);
                @:privateAccess currentPath.data.insertAt(0, flashGfxSprite.graphics.__positionY);
                #end
            }
            flashGfxSprite.graphics.drawPath(currentPath.commands, currentPath.data);
            if (filled) {
                flashGfxSprite.graphics.endFill();
            }
            sprite._needsDraw = true;
        }
        currentPath = null; 
        _currentFillColor = _globalFillColor;
        _currentFillAlpha = _globalFillAlpha;
        _currentGradient = _globalGradient;

        // it seems openfl forgets about lineStyle after drawing a shape;
        flashGfxSprite.graphics.lineStyle(_globalLineThickness, _globalLineColor, _globalLineAlpha);
    }

    public override function resize(width:Null<Float>, height:Null<Float>) {
        if (width > 0 && height > 0) {
            if (!_hasSize) {
                _hasSize = true;
                sprite.makeGraphic(Std.int(width), Std.int(height), 0x00000000, true);
                sprite.visible = true;
                replayDrawCommands();
            } else if (sprite.pixels == null || sprite.pixels.width != Std.int(width) || sprite.pixels.height != Std.int(height)) {
                sprite.makeGraphic(Std.int(width), Std.int(height), 0x00000000, true);
                sprite._needsDraw = true;
            }
        }
    }
}

@:allow(haxe.ui.backend.ComponentGraphicsImpl)
class ComponentGraphicsSprite extends FlxSprite {
    private var componentGraphics:ComponentGraphicsImpl;

    private var _needsDraw:Bool = false;

    public function new(componentGraphics:ComponentGraphicsImpl) {
        super();
        this.componentGraphics = componentGraphics;
    }

    public override function draw() {
        if (pixels != null && _needsDraw) {
            var base = componentGraphics.bitmapData;
            if (base != null) {
                pixels.fillRect(pixels.rect, 0x00000000);
                pixels.copyPixels(base, base.rect, new Point(0, 0));
            } else {
                pixels.fillRect(pixels.rect, 0x00000000);
            }
            pixels.draw(componentGraphics.flashGfxSprite, null, null, null, null, true);
            dirty = true;
            _needsDraw = false;
        }
        super.draw();
    }
}