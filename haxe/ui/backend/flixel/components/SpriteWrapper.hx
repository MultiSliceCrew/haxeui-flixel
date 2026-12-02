package haxe.ui.backend.flixel.components;

import flixel.FlxSprite;
import haxe.ui.containers.Box;
import haxe.ui.core.Component;
import haxe.ui.geom.Size;
import haxe.ui.layouts.DefaultLayout;

/**
 * Shows a `FlxSprite` inside a HaxeUI layout.
 *
 * `scaleMode` decides how the sprite fills the component:
 * `stretch` (default) fills it exactly, `fit` keeps the aspect ratio inside it,
 * `fill` keeps the aspect ratio and covers it, and `none` keeps the sprite's own scale.
 * `spriteHorizontalAlign` (`left`, `center`, `right`) and `spriteVerticalAlign` (`top`, `center`, `bottom`)
 * place the sprite when it does not fill the component.
 */
@:composite(Layout)
class SpriteWrapper extends Box {
    public var spriteOffsetX:Float = 0;
    public var spriteOffsetY:Float = 0;

    private var _scaleMode:String = "stretch";
    public var scaleMode(get, set):String;
    private function get_scaleMode():String {
        return _scaleMode;
    }
    private function set_scaleMode(value:String):String {
        _scaleMode = value == null ? "stretch" : value.toLowerCase();
        invalidateComponentLayout();
        return value;
    }

    private var _spriteHorizontalAlign:String = "center";
    public var spriteHorizontalAlign(get, set):String;
    private function get_spriteHorizontalAlign():String {
        return _spriteHorizontalAlign;
    }
    private function set_spriteHorizontalAlign(value:String):String {
        _spriteHorizontalAlign = value == null ? "center" : value.toLowerCase();
        invalidateComponentLayout();
        return value;
    }

    private var _spriteVerticalAlign:String = "center";
    public var spriteVerticalAlign(get, set):String;
    private function get_spriteVerticalAlign():String {
        return _spriteVerticalAlign;
    }
    private function set_spriteVerticalAlign(value:String):String {
        _spriteVerticalAlign = value == null ? "center" : value.toLowerCase();
        invalidateComponentLayout();
        return value;
    }

    public var destroySpriteOnRemove:Bool = false;

    private var _spriteX:Float = 0;
    private var _spriteY:Float = 0;

    private var _sprite:FlxSprite = null;
    public var sprite(get, set):FlxSprite;
    private function get_sprite():FlxSprite {
        return _sprite;
    }
    private function set_sprite(value:FlxSprite):FlxSprite {
        if (_sprite == value) {
            return value;
        }
        if (_sprite != null) {
            remove(_sprite);
            if (destroySpriteOnRemove) {
                _sprite.destroy();
            }
        }
        _sprite = value;
        if (_sprite != null) {
            add(_sprite);
        }
        invalidateComponentLayout();
        return value;
    }

    /**
     * Call this after changing the sprite's graphic or frames so the layout updates.
     */
    public function refreshSprite() {
        invalidateComponentLayout();
    }

    private override function repositionChildren() {
        super.repositionChildren();
        if (sprite != null) {
            sprite.x = spriteOffsetX + _spriteX + this.cachedScreenX;
            sprite.y = spriteOffsetY + _spriteY + this.cachedScreenY;
        }
    }
}

@:access(haxe.ui.backend.flixel.components.SpriteWrapper)
private class Layout extends DefaultLayout {
    public override function resizeChildren() {
        super.resizeChildren();

        var wrapper = cast(_component, SpriteWrapper);
        var sprite = wrapper.sprite;
        if (sprite == null) {
            return;
        }

        var areaX = paddingLeft;
        var areaY = paddingTop;
        var areaWidth = Math.max(0, innerWidth);
        var areaHeight = Math.max(0, innerHeight);
        var frameWidth = sprite.frameWidth > 0 ? sprite.frameWidth : sprite.width;
        var frameHeight = sprite.frameHeight > 0 ? sprite.frameHeight : sprite.height;

        sprite.origin.set(0, 0);
        switch (wrapper.scaleMode) {
            case "none":
            case "fit" | "contain":
                if (frameWidth > 0 && frameHeight > 0) {
                    var scale = Math.min(areaWidth / frameWidth, areaHeight / frameHeight);
                    sprite.scale.set(scale, scale);
                }
            case "fill" | "cover":
                if (frameWidth > 0 && frameHeight > 0) {
                    var scale = Math.max(areaWidth / frameWidth, areaHeight / frameHeight);
                    sprite.scale.set(scale, scale);
                }
            default:
                sprite.setGraphicSize(Std.int(areaWidth), Std.int(areaHeight));
        }
        sprite.updateHitbox();
        sprite.offset.set(0, 0);

        var spriteWidth = frameWidth * Math.abs(sprite.scale.x);
        var spriteHeight = frameHeight * Math.abs(sprite.scale.y);
        wrapper._spriteX = areaX + switch (wrapper.spriteHorizontalAlign) {
            case "left": 0;
            case "right": areaWidth - spriteWidth;
            default: (areaWidth - spriteWidth) / 2;
        }
        wrapper._spriteY = areaY + switch (wrapper.spriteVerticalAlign) {
            case "top": 0;
            case "bottom": areaHeight - spriteHeight;
            default: (areaHeight - spriteHeight) / 2;
        }
        if (wrapper.scaleMode == "stretch") {
            wrapper._spriteX = areaX;
            wrapper._spriteY = areaY;
        }
    }

    public override function calcAutoSize(exclusions:Array<Component> = null):Size {
        var wrapper = cast(_component, SpriteWrapper);
        var sprite = wrapper.sprite;
        if (sprite == null) {
            return super.calcAutoSize(exclusions);
        }
        var size = new Size();
        var frameWidth = sprite.frameWidth > 0 ? sprite.frameWidth * Math.abs(sprite.scale.x) : sprite.width;
        var frameHeight = sprite.frameHeight > 0 ? sprite.frameHeight * Math.abs(sprite.scale.y) : sprite.height;
        size.width = frameWidth + paddingLeft + paddingRight;
        size.height = frameHeight + paddingTop + paddingBottom;
        return size;
    }
}
