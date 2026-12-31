"""Runs the mod in build/ in a simple model (needs lupa). Shows only part of it. Check looks and real behavior in the game."""
import sys
from pathlib import Path
from lupa.lua54 import LuaRuntime
sys.stdout.reconfigure(encoding="utf-8", errors="replace")
MOD = Path(__file__).resolve().parent.parent / "build" / "field-free-camera"
MODEL = r'''
LOG={} KEYS={} JUST={} STICK={} MOUSE={0,0} MAP=62 BATTLE=false CAMP=false EVENT=false PAUSED=false GROUND=true ENGINE=false IGNORED=false
VIEW="pawn" PAWN="pawn" HERO={X=0,Y=0,Z=100} CAM=nil N=0 TABLE=40 HOLD=0 STARTS=0 CURSOR=0 KEEP=false RELOADS=0 WALL=nil STUCK=0
FAIL=nil COUNT=0 SEEN={}            -- FAIL: the number of the call to the game that fails (or a name: every call of it)
local function V(v) return {X=v.X,Y=v.Y,Z=v.Z} end
local function touch(name) COUNT=COUNT+1 SEEN[name]=true if FAIL==COUNT or FAIL==name then error("made to fail: "..name) end end
local C={}
function C.K2_GetPawn() return PAWN end
function C.GetViewTarget() return VIEW end
STOP=false
function C.IsProjectActionInputIgnored() return IGNORED or PAUSED or STOP end C.IsProjectMoveInputIgnored=C.IsProjectActionInputIgnored
function C.IsProjectLookInputIgnored() return STOP or PAUSED and not LOOK_BACK end
function C.SetProjectIgnoreAllInput(o,v,why) assert(o==PLAYER and why=="MapGimmick") STOP=v end
function C.WasInputKeyJustPressed(_,k) return JUST[k]==true end
function C.IsInputKeyDown(_,k) return KEYS[k]==true end
function C.GetInputAnalogKeyState(_,k) return STICK[k] or 0 end
function C.GetInputMouseDelta() return MOUSE[1],MOUSE[2] end
function C.GetCameraLocation() return {X=-600,Y=0,Z=300} end
function C.GetCameraRotation() return {Pitch=345,Yaw=0,Roll=0} end      -- the game gives 0 to 360
function C.GetFOVAngle() return 55 end
function C.SetForceKeepMeshesVisible(_,v) KEEP=v end
function C.BPI_CheckMapPause() return PAUSED end
function C.BPI_IsEventPlay() return EVENT end
function C.BPI_MapPause(_,a,b,c,d,e,f,g,h) assert(a==false and b==false and c==true and d==false and e==false and f==false and g==false and h==false) PAUSED=true end
function C.BPI_MapStart() STARTS=STARTS+1 if STUCK>0 then STUCK=STUCK-1 else PAUSED=false C.CheckShowButtonHelp("common") end end
DRAWN=40 function C.CheckShowButtonHelp(o) assert(o=="common") DRAWN=TABLE end      -- the button help: how many buttons the game knew when it drew it
function C.IsMovingOnGround(o) assert(o:find("PlayerMovement") or o:find(":part")) return GROUND end function C.StopMovementImmediately() end
function C.GetComponentByClass(o,c) return o..(c:find("Camera") and ":lens" or ":part") end
function C.SetFieldOfView(_,v) assert(v==55) end function C.SetConstraintAspectRatio(_,v) assert(v==true) end
function C.K2_GetActorLocation(o) assert(o==PAWN) return V(HERO) end
function C.K2_SetActorLocationAndRotation(o,at,turn) assert(CAM and o==CAM.id,"no such camera") CAM.at=V(at) CAM.yaw=turn.Yaw CAM.pitch=turn.Pitch end
function C.SetViewTargetWithBlend(_,o) VIEW=o end
function C.ActorHasTag(o,t) return CAM~=nil and o==CAM.id and t=="FieldFreeCamera" and CAM.tag==true and CAM.age>=6 end     -- the mark arrives after about 0.1 seconds
WIN={["WB_MoonAge_C_1"]=1,["WB_BtnHelp2_C_1"]=0.8,["WB_Closed_C_1"]=0,["WB_ScreenFade_C_1"]=1,["WB_MapUI_C_1"]=1}
KIDS={"kid:SsPlayerPosition","kid:WB_Minimap","kid:Text"} WIN["kid:SsPlayerPosition"]=1 WIN["kid:WB_Minimap"]=1 WIN["kid:Text"]=0.5     -- inside the window of the map
HELP={}                             -- the list of controls: { [number] = text, or "box" }
function C.GetChildrenCount(o) assert(o=="WB_MapUI_C_1:root") return #KIDS end
function C.GetChildAt(o,i) assert(o=="WB_MapUI_C_1:root") return assert(KIDS[i+1]) end
function C.GetConnectedGamepadType_ForSteam() return PADKIND or "E_GAMEPAD_XBOX" end
function help(text) local n=0 for _,t in pairs(HELP) do if not text or t==text then n=n+1 end end return n end
function clean() for i=4,#KIDS do if WIN[KIDS[i]]~=1 or VIS[KIDS[i]] then return false end end return WIN.WB_MapUI_C_1==1 and seen("WB_MapUI_C_1")=="Visible" end      -- the list itself and its window are not hidden
function C.GetRenderOpacity(o) return assert(WIN[o],"no such window") end
function C.SetRenderOpacity(o,v) assert(WIN[o],"no such window") WIN[o]=v end
local function near(x,y) return math.abs(x-y)<0.002 end
VIS={} function seen(n) return VIS[n] or "Visible" end
local function named(o) if o=="kid:Text" or o=="kid:SsPlayerPosition" or o:find("^kid:own") then return o end return (assert(o:match("^(.+):root$"))) end
function C.GetVisibility(o) local n=named(o) assert(WIN[n],"no such window") return "ESlateVisibility::"..seen(n) end
function C.SetVisibility(o,v) local n=named(o) assert(WIN[n],"no such window") VIS[n]=v end
UI=true function C.BPI_HideMapUI(o) assert(o=="map ui") UI=false end function C.BPI_ShowMapUI(o,v) assert(o=="map ui" and v==false) UI=true end
function roots(a) return seen("kid:Text")==a and seen("kid:SsPlayerPosition")==a and seen("kid:WB_Minimap")==a and seen("WB_MoonAge_C_1")==a and seen("WB_BtnHelp2_C_1")==a and seen("WB_Closed_C_1")=="Visible" and seen("WB_ScreenFade_C_1")=="Visible" end
function hud(a,b) return near(WIN["kid:Text"],a/2) and near(WIN["kid:SsPlayerPosition"],a) and near(WIN["kid:WB_Minimap"],a) and clean() and near(WIN.WB_MoonAge_C_1,a) and near(WIN.WB_BtnHelp2_C_1,b) and WIN.WB_Closed_C_1==0 and WIN.WB_ScreenFade_C_1==1 end
function C.K2_DestroyActor(o) assert(CAM and o==CAM.id) if VIEW==o then VIEW=PAWN end CAM=nil end
-- what can be seen of the hero, the navigator and the others. OFF: the parts that are hidden by their own switch
PARTS={pawn={"pawn.Mesh","pawn.Capsule","pawn.Light"},sword={"sword.Blade"},navi={"navi.Mesh"},follower={"follower.Mesh"}} OFF={["pawn.Capsule"]=true} NAVI="navi" HANGS={pawn={"sword"},sword={"pawn"}}
function C.BPI_GetNaviDevilPawn(o) assert(o=="common") return NAVI end
function C.GetAttachedActors(o,v) assert(v==true) return HANGS[o] or {} end
function C.K2_GetComponentsByClass(o,c) local out={} for _,p in ipairs(PARTS[o] or {}) do if (p:find("Light")~=nil)==(c:find("LightComponentBase")~=nil) then out[#out+1]=p end end return out end
function C.SetHiddenInGame(o,v,all) assert(o:find("%.") and all==false) if GONE and o:find(GONE) then error("no such part") end OFF[o]=v or nil end
function off() local out={} for p in pairs(OFF) do out[#out+1]=p end table.sort(out) return table.concat(out," ") end
function tab(n,key) for _=1,n or 1 do JUST={[key or "Tab"]=true} frame() end end
HEROLESS="pawn.Capsule pawn.Light pawn.Mesh sword.Blade" NAVILESS="navi.Mesh pawn.Capsule"
ALONE="navi.Mesh pawn.Capsule pawn.Light pawn.Mesh sword.Blade"
local on={on=function() end}
-- messages through yayoi-mcm arrive in the next frame. SENT: those of the free camera, tell(): one of another mod
QUEUE={} SENT={} local CHANNEL="makiyayoi.field-free-camera"
local function copy(v) assert(type(v)~="function") if type(v)~="table" then return v end local o={} for k,x in pairs(v) do o[k]=copy(x) end return o end
function send(c,m) touch("send") assert(type(c)=="string" and c~="" and m~=nil) QUEUE[#QUEUE+1]={c,copy(m)} if m.event~="actions" and m.event~="text" then SENT[#SENT+1]=m.event..(m.action and " "..m.to.." "..m.action or "") end end
function tell(m,c) QUEUE[#QUEUE+1]={c or CHANNEL,copy(m)} end
local function deliver() local q=QUEUE QUEUE={} for _,x in ipairs(q) do MESSAGE({arguments=x}) end end
MOTIONS={event="actions",from="other",lines={{text="Change Motion",keys={{action="previous",key="Z",pad="Gamepad_LeftShoulder"},{action="next",key="X",pad="Gamepad_RightShoulder"}}},{text="Play Again",keys={{action="again",key="R",pad="Gamepad_FaceButton_Bottom"}}}}}
SET={} MENU={send=send,message={on=function(_,f) MESSAGE=f end},open_screen=on,pressed={on=function(_,f) PRESSED=f end},adjusted=on,changed={on=function(_,f) CHANGED=f end},register=function(id,t) assert(id=="makiyayoi.field-free-camera") REG=t
 local v={} for _,i in ipairs(t.items) do v[i.name]=i.default if SET[i.name]~=nil then v[i.name]=SET[i.name] end end return v end}
function set(k,v) SET[k]=v CHANGED({arguments={"makiyayoi.field-free-camera",k,v}}) end
infinifusion={mod=function(id) assert(id=="makiyayoi.yayoi-mcm") return MENU end,log=function(t) LOG[#LOG+1]=tostring(t) end,tick={on=function(f) tick_list=tick_list or {} tick_list[#tick_list+1]=f TICK=function(e) for _,g in ipairs(tick_list) do g(e) end end end},save={loaded={on=function(f) LOADED=f end}}}
smtvv={common={GetMapCommon=function() touch("GetMapCommon") return "common" end,GetMapUICtrl=function() touch("GetMapUICtrl") return "map ui" end},map_data={GetMapID=function() touch("GetMapID") return MAP end},
 external_reference={BPL_IsBattleExcuting=function() touch("battle") return BATTLE end},camp={IsCampOpen=function() touch("camp") return CAMP end},
 key_config={LoadActionAxisMapping=function() touch("LoadActionAxisMapping") RELOADS=RELOADS+1 TABLE=40 HOLD=0 end},
 show_mouse_cursor={PushShowMouseCursor=function(_,v) touch("push") assert(v==false) CURSOR=CURSOR+1 end,PopShowMouseCursor=function() touch("pop") CURSOR=math.max(0,CURSOR-1) end}}
LANGUAGE="ja" unreal={internationalization={GetCurrentLanguage=function() touch("language") return LANGUAGE end},gameplay_statics={GetPlayerController=function() return PLAYER end,GetPlayerCameraManager=function() touch("manager") return "manager" end,
  IsGamePaused=function() touch("IsGamePaused") return ENGINE end,GetAllActorsWithTag=function() return CAM and CAM.tag and {CAM.id} or {} end,
  BeginDeferredActorSpawnFromClass=function(c,p) touch("spawn") assert(c=="/Script/Engine.CameraActor") N=N+1 CAM={id="camera"..N,age=0,at=V(p.Translation)} return CAM.id end,FinishSpawningActor=function() touch("finish") end},
 system={GetPathName=function(o) touch("GetPathName") return "/Game/M.M:PersistentLevel."..o end,IsValid=function(o) touch("IsValid") return o=="font" and not FONT_GONE end,SphereTraceSingle=function(a,b,r) touch("trace") if not WALL then return false,nil end      -- a wall: X = WALL, reached from the smaller side
  if a.X>WALL-r then return true,{Location=V(a),Normal={X=-1,Y=0,Z=0},bStartPenetrating=true,PenetrationDepth=a.X-(WALL-r)} end
  if b.X<=WALL-r then return false,nil end
  local t=(WALL-r-a.X)/(b.X-a.X) return true,{Location={X=WALL-r,Y=a.Y+(b.Y-a.Y)*t,Z=a.Z+(b.Z-a.Z)*t},Normal={X=-1,Y=0,Z=0},bStartPenetrating=false} end}}
unreal.object=setmetatable({call=function(o,n,...) assert(o,"no object for "..n) touch(n) return assert(C[n],"no function "..n)(o,...) end,
 get=function(o,p) touch("get "..p) if p=="bHiddenInGame" then return OFF[o]==true end if p=="Tags" then return CAM.names end if p=="ActionMappings" then local t={} for i=1,TABLE do t[i]={} end return t end if p=="bConstrainAspectRatio" then return true end
  if p=="Text" then return TEXT end if p=="Font.FontObject" then return "font" end if p=="Font.TypefaceFontName" then return "Bold" end
  if p=="WidgetTree" and named_ok(o) then assert(WIN[o]) return o..":tree" end if p=="RootWidget" then return (o:gsub(":tree$",":root")) end
  if not (HAS[p] and o:find(HAS[p])) then error(o..", "..p..": there is no "..p) end return o..":"..p end,     -- as the game says it
 find=function() touch("find") FINDS=(FINDS or 0)+1 return {"text"} end},
 {__call=function(_,d) if d.set.Tags then touch("tag") if CAM then CAM.tag=true end return {remove=function() end,replace=function(_,d) touch("tag again") assert(d.set.Tags[1]=="FieldFreeCamera" and d.persistent and d.restore==false) CAM.names=d.set.Tags end} end
  touch("empty") TABLE=0 return {remove=function() touch("give back") HOLD=2 end} end})
unreal.widget=setmetatable({GetAllWidgetsOfClass=function(c,top) touch("windows") assert(c=="/Script/UMG.UserWidget" and top==true) local o={} for n in pairs(WIN) do if not n:find("^kid:") then o[#o+1]=n end end return o end},
 {__call=function(_,d) touch("widget")
  if d.slot.Anchors.Minimum.Y==1 then
   local id="kid:own"..(#KIDS+1) KIDS[#KIDS+1]=id WIN[id]=1 local function set(d) HELP[id]=d.set.Text or "box" end set(d)
   return {replace=function(_,d) touch("replace") set(d) end,remove=function() touch("take off help") HELP[id]=nil for i,k in ipairs(KIDS) do if k==id then table.remove(KIDS,i) break end end end} end
  SHOWN=d.set.Text WIDGETS=WIDGETS+1 return {remove=function() touch("take off") WIDGETS=WIDGETS-1 SHOWN=nil end} end})
function named_ok(o) return not (o=="kid:Text" or o=="kid:SsPlayerPosition" or o:find("^kid:own")) end
PLAYER="player" TEXT="日本語" WIDGETS=0 SHOWN=nil
HAS={PlayerMovement="^pawn$",CameraComponent="^camera%d+$"}      -- the real properties. The hero has no CharacterMovement (seen in the game)
local real=require
function boot() tick_list={} HELP={} for i=#KIDS,4,-1 do KIDS[i]=nil end local had={} require=function(n) if had[n]==nil then had[n]=assert(load(R(n),"="..n))() end return had[n] end assert(load(R("main"),"=main"))() end
function frame(s) if HOLD>0 then HOLD=HOLD-1 if HOLD==0 and not LOST then TABLE=40 end end if CAM then CAM.age=CAM.age+1 end deliver() TICK({seconds=s or 1/60}) JUST={} MOUSE={0,0} end
function frames(n) for _=1,n do frame() end end
function f7() local new=CAM==nil JUST={F7=true} frame() if new and CAM then for _=1,10 do if VIEW==PAWN and CAM then frame() end end end end    -- until it is open
function has(t) for _,l in ipairs(LOG) do if l:find(t,1,true) then return true end end return false end
function normal() return VIEW==PAWN and CAM==nil and not PAUSED and TABLE==40 and CURSOR==0 and not KEEP and not STOP and hud(1,0.8) and roots("Visible") and UI and help()==0 and DRAWN==40 and off()=="pawn.Capsule" end
function flying() return CAM~=nil and VIEW==CAM.id and PAUSED and TABLE==0 and CURSOR==1 and KEEP and STOP and hud(0,0) and roots("Hidden") end
function far() local x,y,z=CAM.at.X-HERO.X,CAM.at.Y-HERO.Y,CAM.at.Z-HERO.Z return math.sqrt(x*x+y*y+z*z) end
boot() frames(2)
'''
bad = 0


def world():
    lua = LuaRuntime()
    lua.globals().R = lambda n: (MOD / (n + ".lua")).read_text(encoding="utf-8")
    lua.execute(MODEL)
    return lua


def ok(name, lua, test):
    global bad
    good = bool(lua.eval(test))
    bad += not good
    print("OK " if good else "NG ", name)
    if not good:
        print("    " + " / ".join(lua.eval("LOG").values()))


L = world()
ok("Nothing changes before F7 is pressed", L, "normal()")
L.execute("f7()")
ok("F7: the camera leaves the hero, and enemies, moon and buttons stop", L, "flying()")
ok("The view starts at the present place and direction", L, "CAM.at.X==-600 and CAM.at.Z==300 and CAM.yaw==0 and CAM.pitch%360==345")
L.execute("frames(30) x=CAM.at.X")
ok("It does not move without input", L, "x==-600")
L.execute("KEYS={D=true} frames(60) KEYS={} frames(60)")
ok("D goes right at about 7 m/s", L, "CAM.at.Y>600 and CAM.at.Y<760 and math.abs(CAM.at.X+600)<1")
L.execute("y=CAM.at.Y KEYS={D=true,LeftShift=true} frames(60) KEYS={} frames(60)")
ok("Shift goes slowly", L, "CAM.at.Y-y>80 and CAM.at.Y-y<110")
L.execute("z=CAM.at.Z KEYS={E=true} frames(30) KEYS={} frames(60)")
ok("E goes up", L, "CAM.at.Z-z>300")
L.execute("MOUSE={10,0} frame()")
ok("Moving the mouse right looks right", L, "math.abs(CAM.yaw-20)<0.01")
L.execute("for _=1,50 do MOUSE={0,50} frame() end")
ok("Up to 70 degrees upwards", L, "CAM.pitch==70")
L.execute("for _=1,50 do MOUSE={0,-50} frame() end")
ok("Up to 60 degrees downwards", L, "CAM.pitch==-60")
L.execute("a=CAM.pitch STICK={Gamepad_RightY=-1} frames(5) STICK={} b=CAM.pitch STICK={Gamepad_RightY=1} frames(2) STICK={}")
ok("The right stick pushed up looks up, pulled down looks down", L, "b>a and CAM.pitch<b")
L.execute("STICK={Gamepad_LeftY=1,Gamepad_LeftX=1,Gamepad_RightX=1} KEYS={RightMouseButton=true} most=0 for _=1,1200 do frame() most=math.max(most,far()) end STICK={} KEYS={}")
ok("Flying around fast with a gamepad never goes beyond 30 m from the hero", L, "most<=3000.01 and most>2900")
L.execute("f7() frames(4)")
ok("F7 again: the view goes back to the hero", L, "VIEW=='pawn' and CAM==nil and not PAUSED and CURSOR==0")
L.execute("frames(10)")
ok("The buttons work again", L, "normal()")
L.execute("for _=1,10 do f7() frames(5) f7() frames(10) end")
ok("After 10 times everything is still as before", L, "normal() and STARTS==11")

L = world()
L.execute("f7() frames(5) STOP=false LOOK_BACK=true frame()")
ok("If the game gives the controls back, they are stopped again at once", L, "flying()")
L.execute("LOOK_BACK=false f7() frames(10)")
ok("In the end all controls come back", L, "normal() and not STOP")
L = world()
L.execute("f7() frames(5) IGNORED=true VIEW='scene' EVENT=true frames(5)")
ok("Ended by a scene, only what this mod stopped is given back, not what the scene stopped", L, "not STOP and IGNORED and VIEW=='scene'")
L = world()
L.execute("f7() frames(5) VIS.WB_MoonAge_C_1='HitTestInvisible' frames(20) a=seen('WB_MoonAge_C_1') f7() frames(10)")
ok("Windows that the game shows again meanwhile are hidden too, and get their latest state back", L, "a=='Hidden' and seen('WB_MoonAge_C_1')=='HitTestInvisible'")
L = world()
L.execute("f7() frames(5) VIS.WB_MoonAge_C_1='Collapsed' f7() frames(10)")
ok("Windows that the game closed meanwhile are not opened when everything comes back", L, "seen('WB_MoonAge_C_1')=='Collapsed'")

# settings
L = world()
ok("The defaults of the settings behave as it did without settings", L, "REG.items[1].default=='F7' and REG.items[2].default==100 and REG.items[3].default==30 and REG.items[4].default==true")
langs = L.eval("(function() for _,i in ipairs(REG.items) do for _,l in ipairs{'ja','en','ko','zh-Hans','zh-Hant'} do local t=i.help[l] if not t or select(2,t:gsub('\\n',''))>1 then return false end for line in (t..'\\n'):gmatch('(.-)\\n') do local w=0 for _,c in utf8.codes(line) do w=w+(c<0x2000 and 1 or 2) end if w>72 then return line end end end end return true end)()")
ok("The help texts are in 5 languages, up to 2 rows and 72 characters " + (str(langs) if langs is not True else ""), L, "true" if langs is True else "false")
L.execute("set('key','G') f7() a=CAM JUST={G=true} frame() frames(10) b=flying() JUST={F7=true} frame() c=flying() JUST={G=true} frame() frames(10)")
ok("A changed key starts and ends it. F7 does nothing", L, "a==nil and b and c and normal()")
L.execute("set('key','') JUST={F7=true,G=true} frame() frames(10)")
ok("Without a key it does not start", L, "normal()")
L = world()
L.execute("set('speed',200) set('distance',50) f7() KEYS={D=true} frames(60) y=CAM.at.Y KEYS={D=true,RightMouseButton=true} for _=1,600 do frame() end KEYS={}")
ok("Speed 200%, distance 50 m", L, "y>1200 and y<1450 and far()<=5000.01 and far()>4900")
L = world()
L.execute("set('stop',false) f7() frames(5) a=CAM and VIEW==CAM.id and not PAUSED and STOP and TABLE==0 and not UI and hud(0,0) and roots('Hidden') KEYS={W=true} frames(60) KEYS={} b=CAM~=nil f7() frames(10)")
ok("Enemies not stopped: they keep moving, controls and HUD are off. Afterwards all is as before", L, "a and b and normal() and STARTS==0")
L.execute("f7() frames(5) BATTLE=true VIEW='battle' frames(30) a=not UI and CAM==nil and not STOP UI=true BATTLE=false VIEW='pawn' frames(100)")
ok("  If an enemy starts a battle, it lets go and leaves the HUD to the game", L, "a and normal() and STARTS==0")
L.execute("f7() frames(5) EVENT=true frames(5) a=CAM==nil and not UI EVENT=false UI=true frames(100)")
ok("  It ends when an event begins", L, "a and normal()")
L.execute("f7() frames(8) TABLE=40 boot() frames(200) a=roots('SelfHitTestInvisible') VIS={}")
ok("  Reloaded (F6), it goes back too", L, "a and normal()")

# the list of controls, and Esc
L = world()
L.execute("f7() frames(5)")
ok("The list of controls appears at the start. The HUD stays hidden", L, "flying() and help()==16 and help('F7 / Esc')==1 and help('W A S D')==1 and help('Tab')==1")
L.execute("JUST={Tab=true} frame() a=help() frames(60) b=help()+0 c=flying() tab(4) frames(60)")
ok("Tab removes everything, and shows it again", L, "a==0 and b==0 and c and help()==16 and flying()")
L.execute("STICK={Gamepad_LeftY=0.1} MOUSE={0.1,0} frame() a=help('W A S D') STICK={Gamepad_LeftY=1} frame() STICK={} b=help('Left Stick') c=help('B / Hold Right Stick') frames(30) d=help('Left Stick') JUST={Gamepad_FaceButton_Top=true} frame() e=help() tab(4,'Gamepad_FaceButton_Top') f=help('RT') MOUSE={5,0} frame()")
ok("The list changes to the device used, but not for a slight movement. Y hides it too", L, "a==1 and b==1 and c==1 and d==1 and e==0 and f==1 and help('W A S D')==1 and help()==16 and flying()")
L.execute("JUST={Tab=true} frame() f7() frames(10) a=normal() f7()")
ok("Hidden at the end, it is shown again at the next start", L, "a and help()==16")
L.execute("JUST={Escape=true} KEYS={Escape=true} frames(20) a=flying() KEYS={} frames(4) b=CAM==nil frames(10)")
ok("Esc ends it on release (the controls stay stopped while it is held)", L, "a and b and normal()")
L.execute("PADKIND='E_GAMEPAD_PS5' JUST={Gamepad_RightThumbstick=true} KEYS={Gamepad_RightThumbstick=true} frames(50) KEYS={}")
ok("Started with a gamepad, it lists the gamepad. PlayStation names work too", L, "flying() and help('Circle / Hold Right Stick')==1 and help('Triangle')==1")
for key, name in (("Tab", "Esc"), ("W", "Esc"), ("NumPadOne", "Num 1 / Esc"), ("G", "G / Esc")):
    L = world()
    L.execute(f"set('key','{key}') JUST={{{key}=true}} frame() frames(10) a=flying() and help('{name}')==1 JUST={{{key}=true}} frames(4) b=CAM~=nil frames(10) JUST={{Escape=true}} frame() frames(10)")
    ok(f"Start key {key}: " + ("it only starts, and Esc ends it" if name == "Esc" else "its name is in the list, and the same key ends it"), L, "a and normal() and b==" + ("true" if name == "Esc" else "false"))
L = world()
L.execute("FAIL='GetChildAt' f7() frames(5) a=CAM~=nil and WIN.WB_MapUI_C_1<0.002 and seen('WB_MapUI_C_1')=='Hidden' FAIL=nil f7() frames(10)")
ok("If the inside of the map window cannot be read, the whole window is hidden and shown again", L, "a and normal() and seen('WB_MapUI_C_1')=='Visible'")
L = world()
L.execute("a=FINDS f7() frames(5) tab(5) f7() frames(10) f7() b=FINDS")
ok("The fonts are looked up once, before the start", L, "a==1 and b==1 and help()==16")
L.execute("f7() frames(10) FONT_GONE=true f7() FONT_GONE=nil")
ok("  They are looked up again if they are gone", L, "FINDS==2 and flying()")
L.execute("f7() frames(10) TEXT='Menu' boot() frames(2) TEXT='日本語' GROUND=false f7()")
ok("  If not found before the start, they are looked up when needed", L, "SHOWN and SHOWN:find('始められません')")
L.execute("GROUND=true TEXT='Menu' boot() frames(2) f7() a=FINDS tab(5) f7() frames(10) f7()")
ok("  Without Japanese, they are not looked up again and again", L, "FINDS==a and flying()")
L = world()
L.execute("f7() frames(5) FAIL='take off help' f7() frames(10) a=help() FAIL=nil frames(100)")
ok("If the list of controls cannot be removed at once, it is removed later", L, "a>0 and normal()")
L.execute("f7() frames(5) BATTLE=true frames(3) a=help() BATTLE=false frames(200)")
ok("A battle removes the list of controls too", L, "a==0")
for title, mode in (("Enemies stopped", ""), ("Enemies not stopped", "set('stop',false) ")):
    for what, change in (("a battle (the map stops first)", "PAUSED=true frames(3) BATTLE=true VIEW='battle'"), ("a battle", "BATTLE=true"), ("a scene", "VIEW='scene' EVENT=true")):
        L = world()
        L.execute(mode + "f7() frames(5) " + change + " frames(30)")
        ok(f"{title}: ended by {what}, it writes nothing", L, "CAM==nil and not SHOWN")
L = world()
L.execute("f7() frames(5) HERO.X=900 frames(3)")
ok("Ended for another reason, the reason is shown", L, "SHOWN and SHOWN:find('終わりました')")

L = world()
L.execute("FAIL='GetChildAt' f7() frames(5) FAIL=nil TABLE=40 boot() frames(200) VIS={}")
ok("  Reloaded like that (F6), it goes back too", L, "normal()")

# hiding the hero and the navigator
L = world()
L.execute("f7() frames(5) a=off()=='pawn.Capsule' and help()==16 tab() frames(20) b=off()=='pawn.Capsule' and help()==0 tab() c=off()==ALONE frames(60)")
ok("Tab hides the list, then the hero, what hangs on them, and the navigator. Those that follow stay", L, "a and b and c and off()==ALONE and help()==0 and flying()")
L.execute("tab() a=off() frames(20) b=off() tab() c=off() frames(20) d=off() e=help() tab() frames(2)")
ok("  Then only the hero, then only the navigator, then all is there again. What was hidden before stays hidden", L, "a==HEROLESS and b==a and c==NAVILESS and d==c and e==0 and off()=='pawn.Capsule' and help()==16 and flying()")
L.execute("tab(2,'Gamepad_FaceButton_Top') a=off()==ALONE and help()==0 f7() frames(10) b=normal() f7() frames(5)")
ok("  Y on a gamepad does it too. The end shows them, and the next start too", L, "a and b and off()=='pawn.Capsule' and help()==16 and flying()")
L.execute("tab(2) PARTS.navi[2]='navi.Effect' OFF['pawn.Mesh']=nil frames(20) a=off() OFF['pawn.Mesh']=nil frame() b=off() f7() frames(10)")
ok("  New parts, and those that the game shows again, are hidden too", L, "a=='navi.Effect '..ALONE and b==a and normal()")
L.execute("NAVI=nil f7() frames(5) tab(2) a=off() tab() frames(2) b=off()=='pawn.Capsule' and help()==16 tab(2) c=off()==HEROLESS f7() frames(10) NAVI='navi'")
ok("  Without a navigator there are only three steps", L, "a==HEROLESS and b and c and normal()")
L.execute("f7() frames(5) tab(4) NAVI=nil frames(20) a=help() tab() frames(2) b=help() NAVI='navi' f7() frames(10)")
ok("  If the navigator goes away meanwhile, the next step shows all", L, "a==0 and b==16 and normal()")
L.execute("HANGS.pawn={'sword','navi'} f7() frames(5) tab(3) a=off() f7() frames(10) HANGS.pawn={'sword'}")
ok("  A navigator that hangs on the hero is not hidden with them", L, "a==HEROLESS and normal()")
L.execute("f7() frames(5) tab(2) NAVI='second' PARTS.second={'second.Mesh'} GONE='^navi' frames(30) a=OFF['second.Mesh'] f7() frames(600) GONE=nil OFF['navi.Mesh'],OFF['navi.Effect']=nil,nil NAVI='navi'")
ok("  If the navigator was replaced, the new one is hidden, and the old one holds nothing up", L, "a and normal()")
for what, change, after in (("a battle", "BATTLE=true VIEW='battle'", "BATTLE=false VIEW='pawn' PAUSED=false"), ("a scene", "VIEW='scene' EVENT=true", "VIEW='pawn' EVENT=false"), ("a menu", "CAMP=true", "CAMP=false")):
    for steps, wanted in ((2, "ALONE"), (3, "HEROLESS"), (4, "NAVILESS")):
        L = world()
        L.execute(f"f7() frames(5) tab({steps}) a=off()=={wanted} {change} frames(3) b=off() {after} frames(200)")
        ok(f"  Ended by {what} at step {steps + 1}, they are back at once", L, "a and b=='pawn.Capsule' and normal()")
L = world()
L.execute("f7() frames(5) tab(2) a=#CAM.names TABLE=40 boot() frames(200) VIS={}")
ok("  Reloaded (F6), they are back, and what was hidden before is not", L, "a==5 and normal()")
L = world()
L.execute("FAIL='K2_GetComponentsByClass' f7() frames(5) tab(2) frames(30) a=flying() and has('hero and navigator') FAIL=nil frames(20) b=off()==ALONE f7() frames(10)")
ok("  If it does not work at once, it is tried again and the camera goes on", L, "a and b and normal()")
L.execute("f7() frames(5) tab(2) FAIL='SetHiddenInGame' tab(3) FAIL=nil frames(30) a=off() f7() frames(10)")
ok("  The same when they are to be shown again", L, "a=='pawn.Capsule' and normal()")

# buttons of other mods
L = world()
L.execute("tell(MOTIONS) frames(2) f7() frames(5)")
ok("Other mods: the start is announced. Nothing is taken before it, and without other mods all is as before", L, "SENT[1]=='opened' and #SENT==1 and help()==16 and help('Change Motion')==0")
L.execute("tell(MOTIONS) frames(2) a=help()==20 and help('Z / X')==1 and help('Change Motion')==1 and help('R')==1 tell({event='text',from='other',text='コンス 攻撃 3 / 12'}) frames(2)")
ok("Other mods: registered buttons are added to the list, and one line of text appears", L, "a and help()==21 and help('コンス 攻撃 3 / 12')==1 and flying()")
L.execute("JUST={X=true} frame() JUST={R=true} frame() JUST={Gamepad_LeftShoulder=true} KEYS={Gamepad_LeftShoulder=true} frame() KEYS={} a=table.concat(SENT,',') b=help('LB / RB')==1 and help('A')==1")
ok("Other mods: a press is sent to the mod that registered it. Gamepad names are shown too", L, "a=='opened,pressed other next,pressed other again,pressed other previous' and b")
L.execute("JUST={Tab=true} frame() frames(30) a=help() JUST={X=true} frame() b=SENT[#SENT] c=help() tab(4) frames(2)")
ok("Other mods: Tab hides the text too, and the buttons still work. Again, and all is shown", L, "a==0 and c==0 and b=='pressed other next' and help()==21")
L.execute("tell({event='text',from='other',text=''}) frames(2) a=help() tell({event='actions',from='other',lines={MOTIONS.lines[2]}}) frames(2) b=help() tell({event='actions',from='other',lines={}}) frames(2)")
ok("Other mods: text and buttons can be reduced", L, "a==20 and b==18 and help()==16")
L.execute("n=#SENT JUST={X=true} frame()")
ok("Other mods: a key no longer registered sends nothing", L, "#SENT==n")
L.execute("tell(MOTIONS) frames(2) f7() frames(10) a=normal() and SENT[#SENT]=='closed' f7() frames(5)")
ok("Other mods: the end is announced and the buttons are forgotten", L, "a and SENT[#SENT]=='opened' and help()==16")
L.execute("""tell({event='actions',from='bad',lines={{text='Move',keys={{action='w',key='W'},{action='esc',key='Escape',pad='Gamepad_FaceButton_Right'}}},{text='Mine',keys={{action='w',key='W',pad='Gamepad_LeftShoulder'}}}}})
tell(MOTIONS) for _,m in ipairs{1,'x',{event='actions'},{event='actions',from='z',lines=5},{event='actions',from='z',lines={1,{keys=1},{text='a',keys={1,{}}},{text=5,keys={{action='q',key='Y'}}}}},{event='text',from='z',text=5},{event='what',from='z'}} do tell(m) end tell(MOTIONS,'someone.else') frames(3)""")
ok("Other mods: keys of the free camera or of another mod are refused, and wrong messages do not stop it", L, "flying() and help('Move')==1 and help('Mine')==0 and help('Z / X')==1 and #LOG<12 and SHOWN==nil and has('cannot have')")
L = world()
L.execute("set('key','Z') JUST={Z=true} frame() frames(10) tell(MOTIONS) frames(2) a=help('Esc')==1 JUST={Z=true} frame() b=CAM~=nil and SENT[#SENT]=='pressed other previous' JUST={Escape=true} frame() frames(10)")
ok("Other mods: a button on the start key is only used to start, and Esc ends it", L, "a and b and normal()")
L = world()
L.execute("f7() tell(MOTIONS) tell({event='text',from='other',text='x'}) frames(3) BATTLE=true frames(3) a=help()==0 and SENT[#SENT]=='closed' BATTLE=false frames(200)")
ok("Other mods: a battle removes everything and announces the end", L, "a and normal()")

# gamepad
L = world()
L.execute("""R3="Gamepad_RightThumbstick" B="Gamepad_FaceButton_Right"
function hold(k,n) JUST={[k]=true} KEYS[k]=true frames(n) end function up(k) KEYS[k]=nil frame() end
hold(R3,20) up(R3) frames(60)""")
ok("A short press of the right stick does not start it", L, "normal() and not SHOWN")
L.execute("hold(R3,45) a=flying() frames(200) b=flying() up(R3) frames(60)")
ok("Holding the right stick starts it, and neither holding on nor letting go ends it", L, "a and b and flying()")
L.execute("hold(R3,20) up(R3) frames(30) a=flying() hold(R3,36) b=CAM==nil frames(120) up(R3) frames(30)")
ok("A short press does not end it, holding again does. Holding on does not start it again", L, "a and b and normal()")
L.execute("hold(R3,45) up(R3) hold(B,30) a=flying() up(B) frames(4) b=CAM==nil frames(10)")
ok("B ends it on release (the controls stay stopped while it is held)", L, "a and b and normal()")
L.execute("hold(B,5) hold(R3,45) up(B) frames(10)")
ok("A B held since before the start does not end it", L, "flying()")
L = world()
L.execute("""R3="Gamepad_RightThumbstick"
IGNORED=true JUST={[R3]=true} KEYS[R3]=true frames(60) IGNORED=false frames(60)""")
ok("Held since a menu, the MCM or a talk, it does not start after closing them", L, "normal() and not SHOWN")
L.execute("KEYS={} frame() GROUND=false JUST={[R3]=true} KEYS[R3]=true frames(60) GROUND=true frames(60)")
ok("Holding it during a jump does not start it, and the reason is shown", L, "normal() and SHOWN")

L = world()
L.execute("JUST={F7=true} frame()")
ok("Until the camera is marked, view and enemies stay as they are", L, "CAM and VIEW=='pawn' and not PAUSED and hud(1,0.8)")
L.execute("frames(10)")
ok("It starts once the camera is marked, and the mark is already there (Demon Followers looks at it)", L, "flying() and CAM.tag")
L = world()
L.execute("JUST={F7=true} frame() EVENT=true frames(10) EVENT=false frames(60)")
ok("If a scene begins while it waits for the mark, it does not start and nothing changes", L, "normal() and STARTS==0")
L = world()
L.execute("f7() frames(5) WIN.WB_New_C_1=1 frames(80) a=WIN.WB_New_C_1 f7() frames(10)")
ok("Windows that appear meanwhile are hidden too, and shown afterwards", L, "a<0.002 and WIN.WB_New_C_1==1 and normal()")
L = world()
L.execute("WIN.WB_Gone_C_1=1 f7() frames(5) WIN.WB_Gone_C_1=nil f7() frames(400) f7()")
ok("If a window is gone meanwhile, the others come back and it can start again", L, "flying()")

L = world()
L.execute("WALL=500 f7() KEYS={W=true,D=true,RightMouseButton=true} top=-1e9 for _=1,240 do frame() top=math.max(top,CAM.at.X) end")
ok("It stops at walls and slides along them", L, "top<=475 and top>470 and CAM.at.Y>1000")
L.execute("KEYS={S=true} frames(60)")
ok("It can move away from a wall", L, "CAM.at.X<300")
L = world()
L.execute("WALL=-590 f7() frames(5) KEYS={W=true} frames(120)")
ok("Started while touching a wall, it does not pass through but gets out", L, "CAM.at.X<=-615")

for name, before in (("a battle", "BATTLE=true"), ("a menu", "CAMP=true"), ("a talk or a scene", "VIEW='scene'"), ("stopped controls", "IGNORED=true"), ("an event", "EVENT=true"),
                     ("a jump", "GROUND=false"), ("not on the field", "MAP=10"), ("a map stopped for another reason", "PAUSED=true"), ("no buttons", "TABLE=0")):
    L = world()
    L.execute(before + " f7()")
    ok(name + ": it does not start, and the reason is on the screen", L, "CAM==nil and has('not opened') and STARTS==0 and CURSOR==0 and (SHOWN and SHOWN:find('始められません') or has('controls are stopped') and not SHOWN)")
    L.execute("frames(400)")
    ok("  The reason disappears after a while", L, "WIDGETS==0")

L = world()
L.execute("TEXT='Menu' boot() frames(2) GROUND=false f7()")
ok("If the game cannot show Japanese, the reason is in English", L, "SHOWN=='Free camera not started: not on the ground'")
L = world()
L.execute("HAS.PlayerMovement='^nobody$' f7()")
ok("If the movement part is not found by name, it is found by type", L, "flying()")
L = world()
L.execute("FAIL='IsMovingOnGround' for _=1,5 do f7() frames(90) end f7()")
ok("After 3 errors in a row, the screen says that it stops", L, "CAM==nil and SHOWN and SHOWN:find('エラーが続いた')")
for name in ("StopMovementImmediately", "SetForceKeepMeshesVisible", "push", "SetFieldOfView", "widget", "find", "GetChildrenCount", "GetConnectedGamepadType_ForSteam", "replace", "send"):
    L = world()
    L.execute(f"FAIL='{name}' f7() frames(3)")
    ok(f"It starts even if {name}, which it can do without, fails", L, "CAM and VIEW==CAM.id and PAUSED and TABLE==0")

L = world()
L.execute("f7() frames(5) CAMP=true frames(5) CAMP=false frames(200)")
ok("A menu that opens ends it", L, "normal()")
L = world()
L.execute("f7() frames(5) HERO.X=900 frames(10)")
ok("It ends when the hero is moved", L, "normal()")
L = world()
L.execute("f7() frames(5) VIEW='scene' EVENT=true frames(60)")
ok("When a scene of the game begins, its view and its pause are left alone", L, "VIEW=='scene' and CAM==nil and PAUSED and STARTS==0 and CURSOR==0 and TABLE==40")
L.execute("VIEW='pawn' EVENT=false frames(200)")
ok("If all is still stopped after the scene, it is started again", L, "normal() and STARTS==1")
L = world()
L.execute("f7() frames(5) BATTLE=true VIEW='battle' frames(60) s=STARTS BATTLE=false VIEW='pawn' PAUSED=false frames(200)")
ok("When a battle begins it lets go, and does nothing after the battle", L, "s==0 and STARTS==0 and normal()")
L = world()
L.execute("f7() frames(5) LOADED({start='load'}) CAM=nil KEEP=false VIEW='new' PAWN='new' PAUSED=false frames(200)")
ok("Loading ends it, and the new map is left alone", L, "normal() and STARTS==0")
L = world()
L.execute("function chosen() PRESSED{arguments={'makiyayoi.field-free-camera','key',true}} end chosen() frame() frames(10)")
ok("Chosen in the radial menu it starts", L, "CAM~=nil")
L.execute("f7() frames(20) a=CAM==nil f7() chosen() frames(20)")
ok("The key, which the menu tells too, starts it only once", L, "a and CAM~=nil")
L.execute("f7() chosen() frames(60)")
ok("And ends it only once", L, "normal()")
for code, text in (("ko", "한국어"), ("zh-Hans", "简体"), ("zh-Hant", "繁體"), ("en", "日本語")):
    L = world()
    L.execute(f"LANGUAGE='{code}' TEXT='{text}' boot() frames(2) GROUND=false f7()")
    ok(f"In a game in {code} the reason is in English, whatever texts are on the screen", L, "SHOWN=='Free camera not started: not on the ground'")
L = world()
L.execute("LANGUAGE='ja-JP' GROUND=false f7()")
ok("  In a Japanese one it is in Japanese", L, "SHOWN and SHOWN:find('地面に立っているとき')")
L = world()
L.execute("f7() frames(5) f7() n=0 wrong=false while CAM and n<100 do if VIEW~=CAM.id or not PAUSED or not STOP then wrong=true end frame() n=n+1 end")
ok("Ended with a key: the camera stays until the buttons are back, then all goes back in one frame, with the right button help", L, "not wrong and n<=4 and DRAWN==40 and STARTS==1 and normal()")
L = world()
L.execute("f7() frames(5) CAMP=true frames(1) a=DRAWN CAMP=false frames(10)")
ok("Ended at once: the button help is drawn again when the buttons are back", L, "a==0 and normal()")
L = world()
L.execute("set('stop',false) f7() frames(5) DRAWN=0 CAMP=true frame() CAMP=false frames(10)")
ok("  Also when the enemies were not stopped", L, "normal()")
L = world()
L.execute("f7() frames(5) f7() a=CAM~=nil VIEW='scene' EVENT=true frames(20)")
ok("A scene that begins in between is left alone", L, "a and CAM==nil and VIEW=='scene' and TABLE==40 and STARTS==0")
L = world()
L.execute("f7() frames(5) LOST=true f7() frames(200)")
ok("If the buttons do not come back by themselves, it ends all the same", L, "normal() and RELOADS==1")
L = world()
L.execute("f7() frames(5) STUCK=2 f7() frames(600)")
ok("Enemies that do not move again are started again", L, "normal() and STARTS==3")
L = world()
L.execute("f7() frames(5) LOST=true f7() frames(120)")
ok("Buttons that do not come back are read again from the settings", L, "normal() and RELOADS==1")
L = world()
L.execute("f7() frames(8) TABLE=40 boot() frames(200) a=roots('SelfHitTestInvisible') VIS={}")
ok("If the mod is reloaded while it is open (F6), everything goes back", L, "a and normal()")
L = world()
L.execute("f7() frames(5) PLAYER=nil frames(3) CAM=nil KEEP=false VIEW='new' PAWN='new' PAUSED=false PLAYER='player' frames(200)")
ok("Nothing stays when there is no hero to control", L, "normal()")

for title, mode in (("Enemies stopped", ""), ("Enemies not stopped", "set('stop',false) ")):
    # every single call to the game fails once: while opening, flying and closing
    L = world()
    L.execute(mode + "COUNT=0 f7() tell(MOTIONS) KEYS={W=true} JUST={X=true,Tab=true} frames(3) KEYS={} f7() frames(5)")
    total = L.eval("COUNT")
    wrong = []
    for n in range(1, total + 1):
        L = world()
        L.execute(mode + f"COUNT=0 FAIL={n} f7() tell(MOTIONS) KEYS={{W=true}} JUST={{X=true,Tab=true}} frames(3) KEYS={{}} f7() frames(5) FAIL=nil frames(400) if CAM then f7() frames(400) end")
        if not L.eval("normal()"):
            wrong.append((n, list(L.eval("LOG").values())))
    print("OK " if not wrong else "NG ", f"{title}: whichever of the {total} calls to the game fails, everything goes back", wrong[:3] or "")
    bad += len(wrong) > 0

    # and the same function fails every time while the free camera is open
    names = sorted(L.eval("SEEN").keys())
    wrong = []
    for name, steps in [(name, steps) for name in names for steps in (2, 4)]:
        L = world()
        L.execute(mode + f"f7() frames(3) tab({steps}) FAIL='{name}' KEYS={{W=true}} frames(30) tab() frames(30) f7() frames(30) FAIL=nil KEYS={{}} frames(600) if CAM then f7() frames(400) end")
        if not L.eval("normal()"):
            wrong.append((name, L.eval("VIEW"), L.eval("PAUSED"), L.eval("TABLE"), L.eval("CURSOR"), L.eval("KEEP"), L.eval("CAM and CAM.id"), list(L.eval("LOG").values())[-3:]))
    print("OK " if not wrong else "NG ", f"{title}: with any of {len(names)} functions gone for about 2 seconds, everything goes back once it works")
    for w in wrong:
        print("   ", w)
    bad += len(wrong) > 0
print("All fine" if not bad else f"Problems: {bad}")
sys.exit(bool(bad))
