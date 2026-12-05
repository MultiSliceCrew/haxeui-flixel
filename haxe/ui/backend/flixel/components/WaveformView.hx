package haxe.ui.backend.flixel.components;

import flixel.FlxG;
import flixel.FlxSprite;
import haxe.ui.events.MouseEvent;
import haxe.ui.events.UIEvent;
import lime.media.AudioBuffer;
import lime.utils.Float32Array;
import openfl.display.BitmapData;
import openfl.geom.Rectangle;

class WaveformView extends SpriteWrapper {
    public static inline var BUCKET_SIZE:Int = 256;

    public var waveColor(default, set):Int = 0xFF5FD3FF;
    public var centerColor(default, set):Int = 0x40FFFFFF;
    public var playheadColor(default, set):Int = 0xFFFF4060;
    public var selectionColor(default, set):Int = 0x5530A0FF;
    public var backgroundFill(default, set):Int = 0x00000000;
    public var vertical(default, set):Bool = false;
    public var gain(default, set):Float = 1;
    public var channel(default, set):Int = -1;

    public var startTime(default, set):Float = 0;
    public var endTime(default, set):Float = -1;
    public var playhead(default, set):Float = -1;
    public var selectionStart(default, set):Float = -1;
    public var selectionEnd(default, set):Float = -1;

    public var seekOnClick:Bool = true;
    public var onSeek:Float->Void = null;

    public var duration(default, null):Float = 0;
    public var sampleRate(default, null):Int = 0;
    public var channels(default, null):Int = 0;

    private var _view:FlxSprite;
    private var _bitmap:BitmapData = null;
    private var _mins:Array<Float32Array> = [];
    private var _maxs:Array<Float32Array> = [];
    private var _buckets:Int = 0;
    private var _dirty:Bool = true;
    private var _drawnWidth:Int = 0;
    private var _drawnHeight:Int = 0;
    private var _fillRect:Rectangle = new Rectangle();

    public function new() {
        super();
        scaleMode = "stretch";
        _view = new FlxSprite();
        _view.antialiasing = false;
        destroySpriteOnRemove = true;
        sprite = _view;
        registerEvent(MouseEvent.CLICK, onClicked);
    }

    public function loadFile(path:String):Bool {
        var buffer:AudioBuffer = null;
        try {
            buffer = AudioBuffer.fromFile(path);
        } catch (e:Dynamic) {}
        return loadBuffer(buffer);
    }

    public function loadBytes(bytes:haxe.io.Bytes):Bool {
        var buffer:AudioBuffer = null;
        try {
            buffer = AudioBuffer.fromBytes(bytes);
        } catch (e:Dynamic) {}
        return loadBuffer(buffer);
    }

    public function loadSound(sound:flixel.sound.FlxSound):Bool {
        if (sound == null) {
            return loadBuffer(null);
        }
        var buffer:AudioBuffer = null;
        try {
            @:privateAccess
            var openflSound:openfl.media.Sound = sound._sound;
            @:privateAccess
            buffer = openflSound != null ? openflSound.__buffer : null;
        } catch (e:Dynamic) {}
        return loadBuffer(buffer);
    }

    public function loadBuffer(buffer:AudioBuffer):Bool {
        _mins = [];
        _maxs = [];
        _buckets = 0;
        duration = 0;
        sampleRate = 0;
        channels = 0;
        if (buffer == null || buffer.data == null || buffer.channels <= 0 || buffer.sampleRate <= 0) {
            invalidateWave();
            return false;
        }

        var bits:Int = buffer.bitsPerSample;
        var bytesPerSample:Int = Std.int(Math.max(1, bits / 8));
        var data = buffer.data;
        var frameBytes:Int = bytesPerSample * buffer.channels;
        var frames:Int = Std.int(data.byteLength / frameBytes);
        channels = buffer.channels;
        sampleRate = buffer.sampleRate;
        duration = frames / sampleRate * 1000;
        _buckets = Std.int(Math.ceil(frames / BUCKET_SIZE));

        var bytes:haxe.io.Bytes = #if js haxe.io.Bytes.ofData(data.buffer) #else data.buffer #end;
        var base:Int = data.byteOffset;
        for (c in 0...channels) {
            _mins.push(new Float32Array(_buckets));
            _maxs.push(new Float32Array(_buckets));
        }

        for (bucket in 0..._buckets) {
            var first:Int = bucket * BUCKET_SIZE;
            var last:Int = Std.int(Math.min(frames, first + BUCKET_SIZE));
            for (c in 0...channels) {
                var low:Float = 1;
                var high:Float = -1;
                var frame:Int = first;
                while (frame < last) {
                    var offset:Int = base + frame * frameBytes + c * bytesPerSample;
                    var value:Float = switch (bits) {
                        case 8: (bytes.get(offset) - 128) / 128;
                        case 16:
                            var raw:Int = bytes.get(offset) | (bytes.get(offset + 1) << 8);
                            (raw >= 32768 ? raw - 65536 : raw) / 32768;
                        case 24:
                            var raw:Int = bytes.get(offset) | (bytes.get(offset + 1) << 8) | (bytes.get(offset + 2) << 16);
                            (raw >= 8388608 ? raw - 16777216 : raw) / 8388608;
                        case 32: bytes.getFloat(offset);
                        default: 0;
                    }
                    if (value < low) low = value;
                    if (value > high) high = value;
                    frame++;
                }
                if (low > high) {
                    low = high = 0;
                }
                _mins[c][bucket] = low;
                _maxs[c][bucket] = high;
            }
        }

        invalidateWave();
        return true;
    }

    public function setPeaks(mins:Array<Float>, maxs:Array<Float>, durationMs:Float):Void {
        var count:Int = Std.int(Math.min(mins.length, maxs.length));
        var low = new Float32Array(count);
        var high = new Float32Array(count);
        for (i in 0...count) {
            low[i] = mins[i];
            high[i] = maxs[i];
        }
        _mins = [low];
        _maxs = [high];
        _buckets = count;
        channels = 1;
        duration = durationMs;
        sampleRate = durationMs > 0 ? Std.int(count * BUCKET_SIZE / (durationMs / 1000)) : 0;
        invalidateWave();
    }

    public function timeAt(localX:Float, localY:Float):Float {
        var span:Float = visibleEnd() - startTime;
        var ratio:Float = vertical ? localY / Math.max(1, height) : localX / Math.max(1, width);
        return startTime + Math.max(0, Math.min(1, ratio)) * span;
    }

    public function peakAt(time:Float):Float {
        if (_buckets == 0 || duration <= 0) {
            return 0;
        }
        var bucket:Int = Std.int(Math.max(0, Math.min(_buckets - 1, time / duration * _buckets)));
        var peak:Float = 0;
        for (c in 0...channels) {
            peak = Math.max(peak, Math.max(Math.abs(_mins[c][bucket]), Math.abs(_maxs[c][bucket])));
        }
        return peak * gain;
    }

    public function zoom(factor:Float, ?around:Float):Void {
        var end:Float = visibleEnd();
        var center:Float = around == null ? (startTime + end) / 2 : around;
        var span:Float = Math.max(10, Math.min(duration, (end - startTime) / Math.max(0.0001, factor)));
        var start:Float = Math.max(0, Math.min(duration - span, center - (center - startTime) / (end - startTime) * span));
        setWindow(start, start + span);
    }

    public function setWindow(start:Float, end:Float):Void {
        startTime = Math.max(0, start);
        endTime = end;
    }

    public function invalidateWave():Void {
        _dirty = true;
    }

    public override function update(elapsed:Float) {
        super.update(elapsed);
        var w:Int = Std.int(Math.max(1, width));
        var h:Int = Std.int(Math.max(1, height));
        if (_dirty || w != _drawnWidth || h != _drawnHeight) {
            redraw(w, h);
        }
    }

    private function visibleEnd():Float {
        return endTime > startTime ? endTime : Math.max(startTime + 1, duration);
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

        var length:Int = vertical ? h : w;
        var thickness:Int = vertical ? w : h;
        var middle:Float = thickness / 2;
        var start:Float = startTime;
        var end:Float = visibleEnd();
        var span:Float = end - start;

        if (selectionStart >= 0 && selectionEnd > selectionStart) {
            var a:Int = toPixel(selectionStart, start, span, length);
            var b:Int = toPixel(selectionEnd, start, span, length);
            fill(a, 0, Std.int(Math.max(1, b - a)), thickness, selectionColor);
        }

        fill(0, Std.int(middle), length, 1, centerColor);

        if (_buckets > 0 && duration > 0) {
            for (pixel in 0...length) {
                var from:Float = start + pixel / length * span;
                var to:Float = start + (pixel + 1) / length * span;
                var firstBucket:Int = Std.int(Math.max(0, Math.floor(from / duration * _buckets)));
                var lastBucket:Int = Std.int(Math.min(_buckets - 1, Math.ceil(to / duration * _buckets)));
                if (firstBucket >= _buckets || lastBucket < 0) {
                    continue;
                }
                var low:Float = 0;
                var high:Float = 0;
                var bucket:Int = firstBucket;
                while (bucket <= lastBucket) {
                    for (c in 0...channels) {
                        if (channel >= 0 && channel != c) {
                            continue;
                        }
                        if (_mins[c][bucket] < low) low = _mins[c][bucket];
                        if (_maxs[c][bucket] > high) high = _maxs[c][bucket];
                    }
                    bucket++;
                }
                var top:Int = Std.int(middle - Math.min(1, high * gain) * middle);
                var bottom:Int = Std.int(middle - Math.max(-1, low * gain) * middle);
                fill(pixel, top, 1, Std.int(Math.max(1, bottom - top)), waveColor);
            }
        }

        if (playhead >= start && playhead <= end) {
            fill(toPixel(playhead, start, span, length), 0, 2, thickness, playheadColor);
        }

        _bitmap.unlock();

        if (created) {
            _view.loadGraphic(_bitmap, false, 0, 0, true);
            refreshSprite();
        } else {
            _view.dirty = true;
        }
    }

    private inline function toPixel(time:Float, start:Float, span:Float, length:Int):Int {
        return Std.int((time - start) / span * length);
    }

    private function fill(along:Int, across:Int, alongSize:Int, acrossSize:Int, color:Int):Void {
        if (vertical) {
            _fillRect.setTo(across, along, acrossSize, alongSize);
        } else {
            _fillRect.setTo(along, across, alongSize, acrossSize);
        }
        _bitmap.fillRect(_fillRect, color);
    }

    private function onClicked(event:MouseEvent):Void {
        if (!seekOnClick || duration <= 0) {
            return;
        }
        var time:Float = timeAt(event.localX, event.localY);
        playhead = time;
        if (onSeek != null) {
            onSeek(time);
        }
        dispatch(new UIEvent(UIEvent.CHANGE));
    }

    private function set_waveColor(value:Int):Int { waveColor = value; _dirty = true; return value; }
    private function set_centerColor(value:Int):Int { centerColor = value; _dirty = true; return value; }
    private function set_playheadColor(value:Int):Int { playheadColor = value; _dirty = true; return value; }
    private function set_selectionColor(value:Int):Int { selectionColor = value; _dirty = true; return value; }
    private function set_backgroundFill(value:Int):Int { backgroundFill = value; _dirty = true; return value; }
    private function set_vertical(value:Bool):Bool { vertical = value; _dirty = true; return value; }
    private function set_gain(value:Float):Float { gain = value; _dirty = true; return value; }
    private function set_channel(value:Int):Int { channel = value; _dirty = true; return value; }
    private function set_startTime(value:Float):Float { startTime = value; _dirty = true; return value; }
    private function set_endTime(value:Float):Float { endTime = value; _dirty = true; return value; }
    private function set_playhead(value:Float):Float { if (playhead != value) _dirty = true; playhead = value; return value; }
    private function set_selectionStart(value:Float):Float { selectionStart = value; _dirty = true; return value; }
    private function set_selectionEnd(value:Float):Float { selectionEnd = value; _dirty = true; return value; }

    public override function destroy():Void {
        if (_bitmap != null) {
            _bitmap.dispose();
            _bitmap = null;
        }
        _mins = [];
        _maxs = [];
        super.destroy();
    }
}
