package haxe.ui.backend.flixel.components;

#if flixel_animate
import animate.FlxAnimate;
import animate.FlxAnimateFrames;
import haxe.ui.events.AnimationEvent;

class AtlasPlayer extends SpriteWrapper {
    public var atlas(default, null):FlxAnimate;

    public function new() {
        super();
        scaleMode = "fit";
        atlas = new FlxAnimate();
        destroySpriteOnRemove = true;
        sprite = atlas;
    }

    private var _atlasPath:String = null;
    public var atlasPath(get, set):String;
    private function get_atlasPath():String {
        return _atlasPath;
    }
    private function set_atlasPath(value:String):String {
        _atlasPath = value;
        loadAtlas(value);
        return value;
    }

    public var loaded(default, null):Bool = false;

    public function loadAtlas(path:String):Bool {
        loaded = false;
        if (path == null || path.length == 0) {
            return false;
        }
        var frames:FlxAnimateFrames = null;
        try {
            frames = FlxAnimateFrames.fromAnimate(path);
        } catch (e:Dynamic) {
            frames = null;
        }
        if (frames == null) {
            return false;
        }
        atlas.frames = frames;
        loaded = true;
        refreshSprite();
        if (_pendingAnimation != null) {
            var pending = _pendingAnimation;
            _pendingAnimation = null;
            animationName = pending;
        }
        dispatch(new AnimationEvent(AnimationEvent.LOADED));
        return true;
    }

    private var _pendingAnimation:String = null;
    private var _animationName:String = null;
    public var animationName(get, set):String;
    private function get_animationName():String {
        return _animationName;
    }
    private function set_animationName(value:String):String {
        if (!loaded) {
            _pendingAnimation = value;
            return value;
        }
        _animationName = value;
        if (value == null || value.length == 0) {
            return value;
        }
        if (atlas.anim.getByName(value) != null) {
            atlas.anim.play(value, true);
        } else if (atlas.anim.hasFrameLabel(value)) {
            atlas.anim.playFrameLabel(value, true, looped, frameRate);
        } else if (atlas.anim.hasSymbol(value)) {
            atlas.anim.playSymbol(value, true, looped, frameRate);
        } else {
            return value;
        }
        refreshSprite();
        dispatch(new AnimationEvent(AnimationEvent.START));
        return value;
    }

    public var looped:Bool = true;
    public var frameRate:Null<Float> = null;

    public var playing(get, set):Bool;
    private function get_playing():Bool {
        return loaded && !atlas.anim.paused;
    }
    private function set_playing(value:Bool):Bool {
        if (loaded) {
            atlas.anim.paused = !value;
        }
        return value;
    }

    public function play(name:String = null):Void {
        if (name != null) {
            animationName = name;
        } else {
            playing = true;
        }
    }

    public function pause():Void {
        playing = false;
    }

    public function symbols():Array<String> {
        return loaded ? atlas.library.listSymbols() : [];
    }

    public function frameLabels():Array<String> {
        return loaded ? atlas.library.getFrameLabels() : [];
    }

    public function animations():Array<String> {
        return loaded ? atlas.anim.getNameList() : [];
    }
}
#end
