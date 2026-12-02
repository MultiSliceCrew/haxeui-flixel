package haxe.ui.backend.flixel.components;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.util.FlxSpriteTools;
import haxe.ui.core.IDataComponent;
import haxe.ui.data.DataSource;
import haxe.ui.events.AnimationEvent;

/**
 * Shows an animated sprite inside a HaxeUI layout.
 *
 * ```xml
 * <animated-image resource="assets/images/BOYFRIEND" animationName="idle" scaleMode="fit" width="200" height="200">
 *     <data>
 *         <set name="idle" prefix="BF idle dance" frameRate="24" looped="true" />
 *         <set name="hey" prefix="BF HEY!!" frameRate="24" looped="false" />
 *     </data>
 * </animated-image>
 * ```
 *
 * `resource` finds the Sparrow (`.xml`), TexturePacker (`.json`) or Sprite Sheet Packer (`.txt`) file next to the image.
 * Set `gridWidth` and `gridHeight` to split a plain image into a grid instead, and use `frames="0,1,2"` in `<set>` items.
 * Set `autoAnimations` to add an animation for every frame prefix of the atlas.
 */
class AnimatedImage extends SpriteWrapper implements IDataComponent {
    private var _animated:FlxSprite;
    private var _pending:Array<FlxAnimationDef> = [];
    private var _loaded:Bool = false;

    public function new() {
        super();
        scaleMode = "fit";
        _animated = new FlxSprite();
        _animated.antialiasing = true;
        sprite = _animated;
        #if (flixel >= "5.9.0")
        _animated.animation.onFrameChange.add(onFrame);
        _animated.animation.onFinish.add(onFinish);
        #else
        _animated.animation.callback = onFrame;
        _animated.animation.finishCallback = onFinish;
        #end
    }

    private var _resource:String = null;
    public var resource(get, set):String;
    private function get_resource():String {
        return _resource;
    }
    private function set_resource(value:String):String {
        _resource = value;
        reload();
        return value;
    }

    private var _gridWidth:Int = 0;
    public var gridWidth(get, set):Int;
    private function get_gridWidth():Int {
        return _gridWidth;
    }
    private function set_gridWidth(value:Int):Int {
        _gridWidth = value;
        reload();
        return value;
    }

    private var _gridHeight:Int = 0;
    public var gridHeight(get, set):Int;
    private function get_gridHeight():Int {
        return _gridHeight;
    }
    private function set_gridHeight(value:Int):Int {
        _gridHeight = value;
        reload();
        return value;
    }

    private var _autoAnimations:Bool = false;
    public var autoAnimations(get, set):Bool;
    private function get_autoAnimations():Bool {
        return _autoAnimations;
    }
    private function set_autoAnimations(value:Bool):Bool {
        _autoAnimations = value;
        if (value && _loaded) {
            FlxSpriteTools.addAllAnimations(_animated, defaultFrameRate, defaultLooped, _animationName);
        }
        return value;
    }

    public var defaultFrameRate:Float = 24;
    public var defaultLooped:Bool = true;

    public var smoothing(get, set):Bool;
    private function get_smoothing():Bool {
        return _animated.antialiasing;
    }
    private function set_smoothing(value:Bool):Bool {
        _animated.antialiasing = value;
        return value;
    }

    public var mirrored(get, set):Bool;
    private function get_mirrored():Bool {
        return _animated.flipX;
    }
    private function set_mirrored(value:Bool):Bool {
        _animated.flipX = value;
        return value;
    }

    public var paused(get, set):Bool;
    private function get_paused():Bool {
        return _animated.animation.paused;
    }
    private function set_paused(value:Bool):Bool {
        _animated.animation.paused = value;
        return value;
    }

    public var animationSpeed(get, set):Float;
    private function get_animationSpeed():Float {
        return _animated.animation.timeScale;
    }
    private function set_animationSpeed(value:Float):Float {
        _animated.animation.timeScale = value;
        return value;
    }

    private var _animationName:String = null;
    public var animationName(get, set):String;
    private function get_animationName():String {
        return _animationName;
    }
    private function set_animationName(value:String):String {
        _animationName = value;
        if (_loaded && value != null) {
            play(value, true);
        }
        return value;
    }

    public var animationNames(get, never):Array<String>;
    private function get_animationNames():Array<String> {
        return _animated.animation.getNameList();
    }

    public var currentFrameNumber(get, never):Int;
    private function get_currentFrameNumber():Int {
        return _animated.animation.curAnim == null ? 0 : _animated.animation.curAnim.curFrame;
    }

    public var currentFrameCount(get, never):Int;
    private function get_currentFrameCount():Int {
        return _animated.animation.curAnim == null ? 0 : _animated.animation.curAnim.numFrames;
    }

    public var finished(get, never):Bool;
    private function get_finished():Bool {
        return FlxSpriteTools.animationFinished(_animated);
    }

    /**
     * The sprite shown by this component.
     */
    public var animatedSprite(get, never):FlxSprite;
    private function get_animatedSprite():FlxSprite {
        return _animated;
    }

    private var _dataSource:DataSource<Dynamic> = null;
    private override function get_dataSource():DataSource<Dynamic> {
        return _dataSource;
    }
    private override function set_dataSource(value:DataSource<Dynamic>):DataSource<Dynamic> {
        _dataSource = value;
        if (value == null) {
            return value;
        }
        for (i in 0...value.size) {
            var item:Dynamic = value.get(i);
            if (item == null || item.name == null) {
                continue;
            }
            addAnimation(parseDef(item));
        }
        return value;
    }

    private function parseDef(item:Dynamic):FlxAnimationDef {
        var def:FlxAnimationDef = {
            name: Std.string(item.name),
            fps: item.frameRate != null ? Std.parseFloat(Std.string(item.frameRate)) : defaultFrameRate,
            loop: item.looped != null ? Std.string(item.looped) == "true" : defaultLooped,
            flipX: Std.string(item.flipX) == "true",
            flipY: Std.string(item.flipY) == "true"
        };
        if (item.prefix != null) {
            def.prefix = Std.string(item.prefix);
        }
        if (item.postfix != null) {
            def.postfix = Std.string(item.postfix);
        }
        if (item.indices != null) {
            def.indices = parseInts(item.indices);
        }
        if (item.frames != null) {
            def.frames = parseInts(item.frames);
        }
        return def;
    }

    private static function parseInts(value:Dynamic):Array<Int> {
        if (Std.isOfType(value, Array)) {
            return [for (entry in (value : Array<Dynamic>)) Std.parseInt(Std.string(entry))];
        }
        var result:Array<Int> = [];
        for (part in Std.string(value).split(",")) {
            var trimmed = StringTools.trim(part);
            if (trimmed.length == 0) {
                continue;
            }
            var range = trimmed.split("-");
            if (range.length == 2) {
                var from = Std.parseInt(range[0]);
                var to = Std.parseInt(range[1]);
                if (from != null && to != null) {
                    var step = from <= to ? 1 : -1;
                    var index = from;
                    while (true) {
                        result.push(index);
                        if (index == to) {
                            break;
                        }
                        index += step;
                    }
                    continue;
                }
            }
            var parsed = Std.parseInt(trimmed);
            if (parsed != null) {
                result.push(parsed);
            }
        }
        return result;
    }

    /**
     * Adds an animation, or keeps it until the frames are loaded.
     */
    public function addAnimation(def:FlxAnimationDef) {
        if (!_loaded) {
            _pending.push(def);
            return;
        }
        FlxSpriteTools.addAnimation(_animated, def);
        if (_animationName == def.name || _animated.animation.curAnim == null) {
            play(_animationName ?? def.name, true);
        }
    }

    public function addAnimationByPrefix(name:String, prefix:String, frameRate:Float = 24, looped:Bool = true, flipX:Bool = false, flipY:Bool = false) {
        addAnimation({name: name, prefix: prefix, fps: frameRate, loop: looped, flipX: flipX, flipY: flipY});
    }

    public function addAnimationByFrames(name:String, frames:Array<Int>, frameRate:Float = 24, looped:Bool = true) {
        addAnimation({name: name, frames: frames, fps: frameRate, loop: looped});
    }

    /**
     * Uses frames that were already loaded, for example from a character atlas.
     */
    public function useFrames(frames:FlxFramesCollection) {
        _animated.frames = frames;
        finishLoading();
    }

    /**
     * Plays an animation.
     *
     * @return Whether the animation exists.
     */
    public function play(name:String, force:Bool = false, reversed:Bool = false, frame:Int = 0):Bool {
        _animationName = name;
        if (!FlxSpriteTools.playIfExists(_animated, name, force, reversed, frame)) {
            return false;
        }
        refreshSprite();
        dispatch(new AnimationEvent(AnimationEvent.START));
        return true;
    }

    public function stop() {
        _animated.animation.stop();
    }

    private function reload() {
        if (_resource == null || _resource.length == 0) {
            return;
        }
        if (_gridWidth > 0 && _gridHeight > 0) {
            var image = StringTools.endsWith(_resource, ".png") ? _resource : _resource + ".png";
            FlxSpriteTools.loadGrid(_animated, image, _gridWidth, _gridHeight);
        } else {
            FlxSpriteTools.loadAtlas(_animated, _resource);
        }
        finishLoading();
    }

    private function finishLoading() {
        _loaded = _animated.frames != null;
        if (!_loaded) {
            return;
        }
        var pending = _pending;
        _pending = [];
        for (def in pending) {
            FlxSpriteTools.addAnimation(_animated, def);
        }
        if (_autoAnimations) {
            FlxSpriteTools.addAllAnimations(_animated, defaultFrameRate, defaultLooped, _animationName);
        }
        if (_animationName != null) {
            play(_animationName, true);
        } else {
            var names = _animated.animation.getNameList();
            if (names.length > 0) {
                play(names[0], true);
            }
        }
        refreshSprite();
        dispatch(new AnimationEvent(AnimationEvent.LOADED));
    }

    private var _lastFrameWidth:Int = -1;
    private var _lastFrameHeight:Int = -1;

    private function onFrame(name:String, frameNumber:Int, frameIndex:Int) {
        if (_animated.frameWidth != _lastFrameWidth || _animated.frameHeight != _lastFrameHeight) {
            _lastFrameWidth = _animated.frameWidth;
            _lastFrameHeight = _animated.frameHeight;
            refreshSprite();
        }
        dispatch(new AnimationEvent(AnimationEvent.FRAME));
    }

    private function onFinish(name:String) {
        dispatch(new AnimationEvent(AnimationEvent.END));
    }
}
