package haxe.ui.backend.flixel;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxState;
import flixel.group.FlxGroup;
import flixel.group.FlxSpriteGroup;

class StateHelper {
    public static var currentState(get, null):FlxState;
    private static function get_currentState():FlxState {
        var s:FlxState = FlxG.state;
        if (s != null && s.subState != null) {
            var r = s.subState;
            while (r != null) {
                if (r.subState == null) {
                    break;
                }
                r = r.subState;
            }
            s = r;
        }
        return s;
    }
    
    public static function hasMember(member:FlxBasic, group:FlxTypedGroup<FlxBasic> = null):Bool {
        // TODO: we drop frames because of this, need to revise / thing of a better way (or simply remove)
        return true;

        if (group == null) {
            group = currentState;
        }
        
        if (group == null || !group.exists) {
            return false;
        }
        
        if (member == group) {
            return true;
        }
        
        for (m in group.members) {
            if (m == member) {
                return true;
            }
            
            if ((m is FlxTypedGroup)) {
                if (hasMember(member, cast m)) {
                    return true;
                }
            } else if ((m is FlxSpriteGroup)) {
                if (groupHasMember(member, cast m)) {
                    return true;
                }
            }
        }
        
        return false;
    }
    
    private static function groupHasMember(member:FlxBasic, group:FlxSpriteGroup) {
        if (group == null || !group.exists) {
            return false;
        }
        
        if (member == group) {
            return true;
        }
        
        for (m in group.members) {
            if (m == member) {
                return true;
            }
            
            if ((m is FlxTypedGroup)) {
                if (hasMember(member, cast m)) {
                    return true;
                }
            } else if ((m is FlxSpriteGroup)) {
                if (groupHasMember(member, cast m)) {
                    return true;
                }
            }
        }
        
        return false;
    }
    
    /**
     * The cameras that a component is drawn on: the ones of the group that has it, or its own ones.
     */
    public static function findCameras(member:FlxBasic, group:FlxTypedGroup<FlxBasic> = null):Array<FlxCamera> {
        if (member == null) {
            return null;
        }
        if (group == null) {
            group = currentState;
        }
        
        if (group == null || !group.exists) {
            return null;
        }
        
        if (group.members.indexOf(member) < 0) {
            for (m in group.members) {
                if (m != null && (m is FlxTypedGroup) && isInside(member, cast m)) {
                    return m.cameras;
                }
            }
        }
        
        var cameras = member.cameras;
        return cameras != null && cameras.length > 0 ? cameras : null;
    }
    
    private static function isInside(member:FlxBasic, group:FlxTypedGroup<FlxBasic>):Bool {
        if (group.members == null) {
            return false;
        }
        for (m in group.members) {
            if (m == null) {
                continue;
            }
            if (m == member || ((m is FlxTypedGroup) && isInside(member, cast m))) {
                return true;
            }
        }
        return false;
    }
}
