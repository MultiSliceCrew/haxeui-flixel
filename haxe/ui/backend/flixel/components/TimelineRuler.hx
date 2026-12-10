package haxe.ui.backend.flixel.components;

import flixel.FlxG;
import flixel.FlxSprite;
import haxe.ui.events.UIEvent;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.geom.Rectangle;
import openfl.text.TextField;
import openfl.text.TextFormat;

typedef TimelineMarker = {
    var time:Float;
    var color:Int;
    @:optional var label:String;
}

class TimelineRuler extends SpriteWrapper {
    public var bpm(default, set):Float = 100;
    public var beatsPerMeasure(default, set):Int = 4;
    public var stepsPerBeat(default, set):Int = 4;
    public var timeOffset(default, set):Float = 0;

    public var startTime(default, set):Float = 0;
    public var endTime(default, set):Float = 10000;
    public var duration(default, set):Float = -1;
    public var playhead(default, set):Float = -1;
    public var loopStart(default, set):Float = -1;
    public var loopEnd(default, set):Float = -1;

    public var measureColor(default, set):Int = 0xFFFFFFFF;
    public var beatColor(default, set):Int = 0xA0FFFFFF;
    public var stepColor(default, set):Int = 0x50FFFFFF;
    public var playheadColor(default, set):Int = 0xFFFF4060;
    public var loopColor(default, set):Int = 0x3330A0FF;
    public var backgroundFill(default, set):Int = 0xFF202028;
    public var textColor(default, set):Int = 0xFFDDDDDD;
    public var showNumbers(default, set):Bool = true;

    public var seekOnClick:Bool = true;
    public var scrubbing:Bool = true;
    public var snapToStep:Bool = false;
    public var allowZoom:Bool = true;
    public var wheelZoomStep:Float = 0.15;
    public var onSeek:Float->Void = null;

    public var markers(default, null):Array<TimelineMarker> = [];

    private var _view:FlxSprite;
    private var _bitmap:BitmapData = null;
    private var _dirty:Bool = true;
    private var _drawnWidth:Int = 0;
    private var _drawnHeight:Int = 0;
    private var _fillRect:Rectangle = new Rectangle();
    private var _dragging:Bool = false;
    private var _label:TextField = null;
    private var _labelMatrix:Matrix = new Matrix();

    public function new() {
        super();
        scaleMode = "stretch";
        _view = new FlxSprite();
        _view.antialiasing = false;
        destroySpriteOnRemove = true;
        sprite = _view;
    }

    public var stepLength(get, never):Float;
    private function get_stepLength():Float {
        return beatLength / Math.max(1, stepsPerBeat);
    }

    public var beatLength(get, never):Float;
    private function get_beatLength():Float {
        return 60000 / Math.max(1, bpm);
    }

    public var measureLength(get, never):Float;
    private function get_measureLength():Float {
        return beatLength * Math.max(1, beatsPerMeasure);
    }

    public function timeAt(localX:Float):Float {
        var span:Float = endTime - startTime;
        var ratio:Float = Math.max(0, Math.min(1, localX / Math.max(1, width)));
        return startTime + ratio * span;
    }

    public function snap(time:Float):Float {
        var step:Float = stepLength;
        if (step <= 0) {
            return time;
        }
        return timeOffset + Math.fround((time - timeOffset) / step) * step;
    }

    public function beatAt(time:Float):Float {
        return (time - timeOffset) / beatLength;
    }

    public function stepAt(time:Float):Float {
        return (time - timeOffset) / stepLength;
    }

    public function addMarker(time:Float, color:Int = 0xFFFFD040, ?label:String):TimelineMarker {
        var marker:TimelineMarker = {time: time, color: color, label: label};
        markers.push(marker);
        markers.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
        _dirty = true;
        return marker;
    }

    public function removeMarker(marker:TimelineMarker):Bool {
        _dirty = true;
        return markers.remove(marker);
    }

    public function clearMarkers():Void {
        markers.resize(0);
        _dirty = true;
    }

    public function nextMarker(time:Float):Null<TimelineMarker> {
        for (marker in markers) {
            if (marker.time > time + 0.5) {
                return marker;
            }
        }
        return null;
    }

    public function previousMarker(time:Float):Null<TimelineMarker> {
        var i:Int = markers.length - 1;
        while (i >= 0) {
            if (markers[i].time < time - 0.5) {
                return markers[i];
            }
            i--;
        }
        return null;
    }

    public function setWindow(start:Float, end:Float):Void {
        startTime = start;
        endTime = Math.max(start + 1, end);
    }

    public function zoom(factor:Float, ?around:Float):Void {
        var span:Float = endTime - startTime;
        var center:Float = around == null ? (startTime + endTime) / 2 : around;
        var newSpan:Float = Math.max(stepLength, span / Math.max(0.0001, factor));
        if (duration > 0) {
            newSpan = Math.min(newSpan, duration);
        }
        var start:Float = center - (center - startTime) / span * newSpan;
        if (duration > 0) {
            start = Math.max(0, Math.min(duration - newSpan, start));
        }
        setWindow(start, start + newSpan);
    }

    public function scrollBy(time:Float):Void {
        var span:Float = endTime - startTime;
        var start:Float = startTime + time;
        if (duration > 0) {
            start = Math.max(0, Math.min(Math.max(0, duration - span), start));
        }
        setWindow(start, start + span);
    }

    public function follow(time:Float, margin:Float = 0.2):Void {
        var span:Float = endTime - startTime;
        if (time < startTime + span * margin || time > endTime - span * margin) {
            scrollBy(time - (startTime + span / 2));
        }
    }

    public function invalidateRuler():Void {
        _dirty = true;
    }

    public override function update(elapsed:Float) {
        super.update(elapsed);
        handleInput();
        var w:Int = Std.int(Math.max(1, width));
        var h:Int = Std.int(Math.max(1, height));
        if (_dirty || w != _drawnWidth || h != _drawnHeight) {
            redraw(w, h);
        }
    }

    private function handleInput():Void {
        #if FLX_TOUCH
        for (touch in FlxG.touches.list) {
            var touchX:Float = touch.screenX / haxe.ui.Toolkit.scaleX;
            var touchY:Float = touch.screenY / haxe.ui.Toolkit.scaleY;
            if (touch.justPressed && seekOnClick && hitTest(touchX, touchY)) {
                _dragging = true;
                seekTo(timeAt(touchX - screenLeft));
                return;
            }
            if (_dragging && touch.pressed) {
                if (scrubbing) {
                    seekTo(timeAt(touchX - screenLeft));
                }
                return;
            }
        }
        #end
        #if FLX_MOUSE
        var mouseX:Float = FlxG.mouse.screenX / haxe.ui.Toolkit.scaleX;
        var mouseY:Float = FlxG.mouse.screenY / haxe.ui.Toolkit.scaleY;
        var over:Bool = hitTest(mouseX, mouseY);
        if (allowZoom && over && FlxG.mouse.wheel != 0) {
            zoom(1 + FlxG.mouse.wheel * wheelZoomStep, timeAt(mouseX - screenLeft));
        }
        if (!seekOnClick) {
            _dragging = false;
            return;
        }
        if (FlxG.mouse.justPressed && over) {
            _dragging = true;
            seekTo(timeAt(mouseX - screenLeft));
        } else if (_dragging && FlxG.mouse.pressed) {
            if (scrubbing) {
                seekTo(timeAt(mouseX - screenLeft));
            }
        } else {
            _dragging = false;
        }
        #end
    }

    private function seekTo(time:Float):Void {
        var target:Float = snapToStep ? snap(time) : time;
        if (duration > 0) {
            target = Math.max(0, Math.min(duration, target));
        }
        if (target == playhead) {
            return;
        }
        playhead = target;
        if (onSeek != null) {
            onSeek(target);
        }
        dispatch(new UIEvent(UIEvent.CHANGE));
    }

    private function redraw(w:Int, h:Int):Void {
        _dirty = false;
        var created:Bool = false;
        if (_bitmap == null || _bitmap.width != w || _bitmap.height != h) {
            if (_bitmap != null) {
                _bitmap.dispose();
            }
            _bitmap = new BitmapData(w, h, true, 0);
            created = true;
        }
        _drawnWidth = w;
        _drawnHeight = h;

        _bitmap.lock();
        _bitmap.fillRect(_bitmap.rect, backgroundFill);

        var span:Float = Math.max(1, endTime - startTime);
        if (loopStart >= 0 && loopEnd > loopStart) {
            var a:Int = toPixel(loopStart, span, w);
            var b:Int = toPixel(loopEnd, span, w);
            fill(a, 0, Std.int(Math.max(1, b - a)), h, loopColor);
        }

        var step:Float = stepLength;
        var pixelsPerStep:Float = step / span * w;
        var drawSteps:Bool = pixelsPerStep >= 4;
        var beatEvery:Int = 1;
        while (beatLength * beatEvery / span * w < 6 && beatEvery < 4096) {
            beatEvery *= 2;
        }
        var measureEvery:Int = 1;
        while (measureLength * measureEvery / span * w < 40 && measureEvery < 4096) {
            measureEvery *= 2;
        }

        var firstStep:Int = Std.int(Math.floor((startTime - timeOffset) / step));
        var lastStep:Int = Std.int(Math.ceil((endTime - timeOffset) / step));
        var stepsPerMeasure:Int = Std.int(Math.max(1, stepsPerBeat * beatsPerMeasure));
        var count:Int = 0;
        var index:Int = firstStep;
        while (index <= lastStep && count < 20000) {
            count++;
            var time:Float = timeOffset + index * step;
            var x:Int = toPixel(time, span, w);
            var isMeasure:Bool = index % stepsPerMeasure == 0;
            var isBeat:Bool = index % Std.int(Math.max(1, stepsPerBeat)) == 0;
            if (isMeasure) {
                var measure:Int = Std.int(index / stepsPerMeasure);
                if (measure % measureEvery == 0) {
                    fill(x, 0, 1, h, measureColor);
                    if (showNumbers) {
                        drawNumber(measure + 1, x + 3, 1, h);
                    }
                } else if (isBeat) {
                    fill(x, Std.int(h * 0.45), 1, h - Std.int(h * 0.45), beatColor);
                }
            } else if (isBeat) {
                var beat:Int = Std.int(index / Math.max(1, stepsPerBeat));
                if (beat % beatEvery == 0) {
                    fill(x, Std.int(h * 0.45), 1, h - Std.int(h * 0.45), beatColor);
                }
            } else if (drawSteps) {
                fill(x, Std.int(h * 0.72), 1, h - Std.int(h * 0.72), stepColor);
            }
            index++;
        }

        for (marker in markers) {
            if (marker.time < startTime || marker.time > endTime) {
                continue;
            }
            var x:Int = toPixel(marker.time, span, w);
            fill(x - 1, 0, 3, Std.int(Math.max(3, h * 0.3)), marker.color);
        }

        if (playhead >= startTime && playhead <= endTime) {
            fill(toPixel(playhead, span, w) - 1, 0, 2, h, playheadColor);
        }

        _bitmap.unlock();

        if (created) {
            _view.loadGraphic(_bitmap, false, 0, 0, true);
            refreshSprite();
        } else {
            _view.dirty = true;
        }
    }

    private function drawNumber(value:Int, x:Int, y:Int, h:Int):Void {
        if (h < 14) {
            return;
        }
        if (_label == null) {
            _label = new TextField();
            _label.selectable = false;
            _label.autoSize = openfl.text.TextFieldAutoSize.LEFT;
        }
        var size:Int = Std.int(Math.max(8, Math.min(14, h * 0.4)));
        _label.defaultTextFormat = new TextFormat("_sans", size, textColor & 0xFFFFFF);
        _label.text = Std.string(value);
        _label.alpha = ((textColor >>> 24) & 0xFF) / 255;
        _labelMatrix.identity();
        _labelMatrix.translate(x, y - 2);
        _bitmap.draw(_label, _labelMatrix);
    }

    private inline function toPixel(time:Float, span:Float, w:Int):Int {
        return Std.int((time - startTime) / span * w);
    }

    private function fill(x:Int, y:Int, w:Int, h:Int, color:Int):Void {
        _fillRect.setTo(x, y, w, h);
        _bitmap.fillRect(_fillRect, color);
    }

    private function set_bpm(value:Float):Float { bpm = value; _dirty = true; return value; }
    private function set_beatsPerMeasure(value:Int):Int { beatsPerMeasure = value; _dirty = true; return value; }
    private function set_stepsPerBeat(value:Int):Int { stepsPerBeat = value; _dirty = true; return value; }
    private function set_timeOffset(value:Float):Float { timeOffset = value; _dirty = true; return value; }
    private function set_startTime(value:Float):Float { startTime = value; _dirty = true; return value; }
    private function set_endTime(value:Float):Float { endTime = value; _dirty = true; return value; }
    private function set_duration(value:Float):Float { duration = value; _dirty = true; return value; }
    private function set_playhead(value:Float):Float { if (playhead != value) _dirty = true; playhead = value; return value; }
    private function set_loopStart(value:Float):Float { loopStart = value; _dirty = true; return value; }
    private function set_loopEnd(value:Float):Float { loopEnd = value; _dirty = true; return value; }
    private function set_measureColor(value:Int):Int { measureColor = value; _dirty = true; return value; }
    private function set_beatColor(value:Int):Int { beatColor = value; _dirty = true; return value; }
    private function set_stepColor(value:Int):Int { stepColor = value; _dirty = true; return value; }
    private function set_playheadColor(value:Int):Int { playheadColor = value; _dirty = true; return value; }
    private function set_loopColor(value:Int):Int { loopColor = value; _dirty = true; return value; }
    private function set_backgroundFill(value:Int):Int { backgroundFill = value; _dirty = true; return value; }
    private function set_textColor(value:Int):Int { textColor = value; _dirty = true; return value; }
    private function set_showNumbers(value:Bool):Bool { showNumbers = value; _dirty = true; return value; }

    public override function destroy():Void {
        if (_bitmap != null) {
            _bitmap.dispose();
            _bitmap = null;
        }
        _label = null;
        super.destroy();
    }
}
