# Adding buttons to the free camera

Your mod can add buttons that work while the free camera is open, and one line of text at the bottom of the screen. The messages go through `send` and `message` of Yayoi MCM, so the two mods do not need to name each other in `needs`. For an example, see `src/motions.lua` of Demon Followers.

The `channel` is always `"makiyayoi.field-free-camera"`.

| Sent by | Message | When |
| --- | --- | --- |
| Free camera | `{ event = "opened" }` | It started |
| Free camera | `{ event = "pressed", to = id of the mod, action = name }` | The key of an added button was pressed |
| Free camera | `{ event = "closed" }` | It ended. Buttons and text are forgotten, so you do not have to remove them |
| Your mod | `{ event = "actions", from = your id, lines = { ... } }` | After `opened`. Sending it again replaces the earlier lines |
| Your mod | `{ event = "text", from = your id, text = "..." }` | When your text changes. An empty text removes it |

```lua
lines = { { text = "Change Motion", keys = { { action = "previous", key = "Z", pad = "Gamepad_LeftShoulder" },
                                             { action = "next", key = "X", pad = "Gamepad_RightShoulder" } } } }
```

- `text` is shown in the list of controls: up to 20 characters, in English. Up to 6 lines for all mods together
- Keys you can use: the letters that the free camera does not use (B C F G H M N O P R T U V X Y Z) and the numbers (`One` and so on)
- Gamepad: `Gamepad_FaceButton_Bottom`, `Gamepad_FaceButton_Left`, `Gamepad_LeftShoulder`, `Gamepad_RightShoulder`, `Gamepad_LeftThumbstick`. A key or a gamepad button alone is enough
- The first mod to ask for a key gets it. Keys that cannot be used are left out, and the log says `cannot have`
- The free camera can end in many ways, such as a battle or loading. Do not rely on `closed` alone: it is also over when the view target no longer has the tag `FieldFreeCamera`
