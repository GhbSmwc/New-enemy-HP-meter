;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Default HP values for sprites and custom sprites. These are values that their current and max HP are set when they first spawn
;(before their init code executes). This is being used when "ZeroSpriteTables" (JSL $07F722) is called (hijack at $07F779 with
;a JSL).
;
;Notes:
; - Each entry here is for each sprite ID number (comments explains it).
; - Define "!DefaultHPTableSize" is just a substitute to either use "db" or "dw", which tells asar the number of bytes the
;   value occupies, depending on if "!Setting_SpriteHP_TwoByte" is set to 0 or 1.
; - Any sprite with a max HP of 0 are consitered "blacklisted" and the meter will not display HP for that.
; -- For conditionally blacklisted sprites (where a specific state should not have HP, such as a bob-omb), see
;    "UberASMTool/level/DisplayEnemyHP.asm" under ".CheckForBlacklistedSprites"
; - If !Setting_SpriteHP_TwoByte == 0, then only enter values 0-255, else 0-65535 is allowed. Values at or above 256 or 65536
;   will be modulo'ed by those values. A value without a prefix ("%" = binary, "$" = hex) means decimal.
; - Most of these sprites have their HP be multiplied by !Setting_SpriteHP_ScaleHPAmount to account for total HP mode, along
;   with non-lethal damage also being scaled. It's there to even out the distribution of HP and damage when total HP mode is
;   being used (otherwise enemies with high HP and takes large amounts of damage would hog much of the meter).
; - Enemies using the default interaction routine ($01A83B, labeled as "DefaultInteractR") will often either take no damage, or
;   instantly die (takes damage equal to !SpriteHP_MaxHPAndDamageValue and sets HP to 0).
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;These are default HP table values for vanilla SMW sprites, for sprite numbers $00-$C8.
	;
	;Note to self:
	; - $C8 = 200. That means 0-200 is the valid index for sprites (including unused sprites) exists. Because 0 is included, that
	;   makes 201 vanilla sprites that exists. Some sprites share the same number, such as the Koopa Kid, the other simply reskin
	;   the sprite, such as a wall-following Fuzzy/Sparky (sprite $A5)
	; - Sprites being 1-shot killed will always take max damage (!SpriteHP_MaxHPAndDamageValue) to have 0/Max HP.
	; -- 6 of them are unused.
	; -- Assuming the values in the table are modified to not be 0 or zero values There are 82 sprites that should not have HP
	;    (projectile sprites except bullet bills, platforms, sprite blocks, invincible sprites, etc.). 119 Of them should have HP
	;    (which are generally enemies).
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		.DefaultSMWSprHP
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $00 - Green shell-less Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $01 - Red shell-less Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $02 - Blue shell-less Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $03 - Yellow shell-less Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $04 - Green Koopa (including the shell)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $05 - Red Koopa (including the shell)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $06 - Blue Koopa (including the shell)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $07 - Yellow Koopa (including the shell)
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $08 - Green winged Koopa, flying
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $09 - Green winged Koopa, bouncing
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $0A - Red winged Koopa, vertical
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $0B - Red winged Koopa, horizontal
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $0C - Yellow winged Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $0D - Bob-Omb
			!DefaultHPTableSize 00000                                           ; <- $0E - Keyhole
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $0F - Goomba
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $10 - Winged Goomba
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $11 - Buzzy Beetle
			!DefaultHPTableSize 00000                                           ; <- $12 - Unused
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $13 - Spiny
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $14 - Falling Spiny
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $15 - Fish, horizontal
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $16 - Fish, vertical
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $17 - Fish, flying (spawned by sprite D1)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $18 - Fish, jumping
			!DefaultHPTableSize 00000                                           ; <- $19 - Display text from level message 1
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1A - Classic Piranha Plant
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1B - Bouncing Football
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1C - Bullet Bill
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1D - Hopping flame
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1E - Lakitu
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $1F - Magikoopa
			!DefaultHPTableSize 00000                                           ; <- $20 - Magikoopa's magic
			!DefaultHPTableSize 00000                                           ; <- $21 - Moving coin
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $22 - Green vertical net Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $23 - Red vertical net Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $24 - Green horizontal net Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $25 - Red horizontal net Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $26 - Thwomp
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $27 - Thwimp
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $28 - Big Boo
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $29 - Koopa Kid (note that Ludwig, Morton, Roy, Wendy and Lemmy overrides this.)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $2A - Upside-down Piranha Plant
			!DefaultHPTableSize 00000                                           ; <- $2B - Sumo Brother's lightning
			!DefaultHPTableSize 00000                                           ; <- $2C - Yoshi egg
			!DefaultHPTableSize 00000                                           ; <- $2D - Baby Yoshi
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $2E - Spike Top
			!DefaultHPTableSize 00000                                           ; <- $2F - Portable springboard
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $30 - Dry Bones that throws bones
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $31 - Bony Beetle
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $32 - Dry Bones that stays on ledges
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $33 - Podoboo/vertical fireball
			!DefaultHPTableSize 00000                                           ; <- $34 - Boss fireball
			!DefaultHPTableSize 00000                                           ; <- $35 - Yoshi
			!DefaultHPTableSize 00000                                           ; <- $36 - Unused
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $37 - Boo
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $38 - Eerie (straight)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $39 - Eerie (wave)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $3A - Urchin (fixed distance)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $3B - Urchin (wall detect)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $3C - Urchin (wall follow)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $3D - Rip Van Fish
			!DefaultHPTableSize 00000                                           ; <- $3E - P-switch
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $3F - Para-Goomba
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $40 - Para-Bomb
			!DefaultHPTableSize 00000                                           ; <- $41 - Dolphin (long jump)
			!DefaultHPTableSize 00000                                           ; <- $42 - Dolphin (short jump)
			!DefaultHPTableSize 00000                                           ; <- $43 - Dolphin (vertical)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $44 - Torpedo Ted
			!DefaultHPTableSize 00000                                           ; <- $45 - Directional coins
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $46 - Diggin' Chuck
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $47 - Swimming/jumping fish
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $48 - Diggin' Chuck's rock
			!DefaultHPTableSize 00000                                           ; <- $49 - Growing/shrinking pipe
			!DefaultHPTableSize 00000                                           ; <- $4A - Goal Sphere
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $4B - Pipe-dwelling Lakitu
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $4C - Exploding block
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $4D - Monty Mole (ground-dwelling)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $4E - Monty Mole (ledge-dwelling)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $4F - Jumping Piranha Plant
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $50 - Jumping Piranha Plant (fireballs)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $51 - Ninji
			!DefaultHPTableSize 00000                                           ; <- $52 - Moving Ghost House hole (note: changed to $0185B7 in LM v2.53+)
			!DefaultHPTableSize 00000                                           ; <- $53 - Throwblock
			!DefaultHPTableSize 00000                                           ; <- $54 - Revolving door for climbing net
			!DefaultHPTableSize 00000                                           ; <- $55 - Checkerboard platform (horizontal)
			!DefaultHPTableSize 00000                                           ; <- $56 - Flying rock platform (horizontal)
			!DefaultHPTableSize 00000                                           ; <- $57 - Checkerboard platform (vertical)
			!DefaultHPTableSize 00000                                           ; <- $58 - Flying rock platform (vertical)
			!DefaultHPTableSize 00000                                           ; <- $59 - Turnblock bridge (horz/vert)
			!DefaultHPTableSize 00000                                           ; <- $5A - Turnblock bridge (horz only)
			!DefaultHPTableSize 00000                                           ; <- $5B - Floating brown platform
			!DefaultHPTableSize 00000                                           ; <- $5C - Floating checkerboard platform
			!DefaultHPTableSize 00000                                           ; <- $5D - Small orange floating platform
			!DefaultHPTableSize 00000                                           ; <- $5E - Large orange floating platform
			!DefaultHPTableSize 00000                                           ; <- $5F - Swinging brown platform
			!DefaultHPTableSize 00000                                           ; <- $60 - Flat switch palace switch
			!DefaultHPTableSize 00000                                           ; <- $61 - Skull raft
			!DefaultHPTableSize 00000                                           ; <- $62 - Brown line-guided platform
			!DefaultHPTableSize 00000                                           ; <- $63 - Brown/checkered line-guided platform
			!DefaultHPTableSize 00000                                           ; <- $64 - Line-guided rope mechanism
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $65 - Chainsaw (line-guided)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $66 - Upside-down chainsaw (line-guided)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $67 - Grinder (line-guided)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $68 - Fuzzy (line-guided)
			!DefaultHPTableSize 00000                                           ; <- $69 - Unused
			!DefaultHPTableSize 00000                                           ; <- $6A - Coin game cloud
			!DefaultHPTableSize 00000                                           ; <- $6B - Wall springboard (left wall)
			!DefaultHPTableSize 00000                                           ; <- $6C - Wall springboard (right wall)
			!DefaultHPTableSize 00000                                           ; <- $6D - Invisible solid block
			!DefaultHPTableSize 00002*!Setting_SpriteHP_ScaleHPAmount           ; <- $6E - Dino-Rhino
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $6F - Dino-Torch
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $70 - Pokey (<-Note that this sprite's HP depends on how many segments, including its head, based on if riding yoshi during spawn, thus this will be overridden at init), don't use this for ambush without modifying HP handler for total.
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $71 - Super Koopa (red cape)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $72 - Super Koopa (yellow cape)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $73 - Super Koopa (ground/feather <- note that its HP is overridden if it has a cape feather or not)
			!DefaultHPTableSize 00000                                           ; <- $74 - Mushroom
			!DefaultHPTableSize 00000                                           ; <- $75 - Flower
			!DefaultHPTableSize 00000                                           ; <- $76 - Star
			!DefaultHPTableSize 00000                                           ; <- $77 - Feather
			!DefaultHPTableSize 00000                                           ; <- $78 - 1up mushroom
			!DefaultHPTableSize 00000                                           ; <- $79 - Growing vine
			!DefaultHPTableSize 00000                                           ; <- $7A - Firework
			!DefaultHPTableSize 00000                                           ; <- $7B - Goal tape
			!DefaultHPTableSize 00000                                           ; <- $7C - Peach
			!DefaultHPTableSize 00000                                           ; <- $7D - P-Balloon
			!DefaultHPTableSize 00000                                           ; <- $7E - Flying red coin/wings
			!DefaultHPTableSize 00000                                           ; <- $7F - Flying golden mushroom
			!DefaultHPTableSize 00000                                           ; <- $80 - Key
			!DefaultHPTableSize 00000                                           ; <- $81 - Changing item
			!DefaultHPTableSize 00000                                           ; <- $82 - Bonus game sprite
			!DefaultHPTableSize 00000                                           ; <- $83 - Flying question block (left)
			!DefaultHPTableSize 00000                                           ; <- $84 - Flying question block (back and forth)
			!DefaultHPTableSize 00000                                           ; <- $85 - Unused
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $86 - Wiggler
			!DefaultHPTableSize 00000                                           ; <- $87 - Lakitu's cloud
			!DefaultHPTableSize 00000                                           ; <- $88 - Winged cage
			!DefaultHPTableSize 00000                                           ; <- $89 - Layer 3 Smash
			!DefaultHPTableSize 00000                                           ; <- $8A - Yoshi's House bird
			!DefaultHPTableSize 00000                                           ; <- $8B - Puff of smoke from Yoshi's House
			!DefaultHPTableSize 00000                                           ; <- $8C - Side exit enable
			!DefaultHPTableSize 00000                                           ; <- $8D - Ghost house exit sign and door
			!DefaultHPTableSize 00000                                           ; <- $8E - Invisible "Warp Hole"
			!DefaultHPTableSize 00000                                           ; <- $8F - Scale platforms
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $90 - Large green gas bubble
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $91 - Chargin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $92 - Splittin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $93 - Bouncin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $94 - Whistlin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $95 - Clappin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $96 - Chargin' Chuck (unused)
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $97 - Puntin' Chuck
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $98 - Pitchin' Chuck
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $99 - Volcano Lotus
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $9A - Sumo Brother
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $9B - Hammer Bro.
			!DefaultHPTableSize 00000                                           ; <- $9C - Hammer Bro. platform
			!DefaultHPTableSize 00000                                           ; <- $9D - Bubble
			!DefaultHPTableSize 00000                                           ; <- $9E - Ball 'n' Chain
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $9F - Banzai Bill
			!DefaultHPTableSize 00006*!Setting_SpriteHP_ScaleHPAmount           ; <- $A0 - Bowser
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A1 - Bowser's bowling ball
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A2 - MechaKoopa
			!DefaultHPTableSize 00000                                           ; <- $A3 - Rotating gray platform
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A4 - Floating spike ball
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A5 - Sparky/Fuzzy (wall follow)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A6 - Hothead
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A7 - Iggy's ball
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A8 - Blargg
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $A9 - Reznor
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $AA - Fishbone
			!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Rex_HPAmount    ; <- $AB - Rex
			!DefaultHPTableSize 00000                                           ; <- $AC - Wooden spike (down)
			!DefaultHPTableSize 00000                                           ; <- $AD - Wooden spike (up)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $AE - Fishin' Boo
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $AF - Boo Block
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $B0 - Reflecting stream of Boo Buddies
			!DefaultHPTableSize 00000                                           ; <- $B1 - Creating/eating block
			!DefaultHPTableSize 00000                                           ; <- $B2 - Falling spike
			!DefaultHPTableSize 00000                                           ; <- $B3 - Bowser statue fireball
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $B4 - Grinder (ground)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $B5 - Falling Podoboo (unused)
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $B6 - Reflecting Podoboo
			!DefaultHPTableSize 00000                                           ; <- $B7 - Carrot Top Lift (up-right)
			!DefaultHPTableSize 00000                                           ; <- $B8 - Carrot Top Lift (up-left)
			!DefaultHPTableSize 00000                                           ; <- $B9 - Info Box
			!DefaultHPTableSize 00000                                           ; <- $BA - Timed Lift
			!DefaultHPTableSize 00000                                           ; <- $BB - Moving castle block
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $BC - Bowser statue
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $BD - Sliding Blue Koopa
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $BE - Swooper
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $BF - Mega Mole
			!DefaultHPTableSize 00000                                           ; <- $C0 - Sinking gray platform on lava
			!DefaultHPTableSize 00000                                           ; <- $C1 - Flying gray turnblocks
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $C2 - Blurp
			!DefaultHPTableSize 00001*!Setting_SpriteHP_ScaleHPAmount           ; <- $C3 - Porcu-Puffer
			!DefaultHPTableSize 00000                                           ; <- $C4 - Falling gray platform
			!DefaultHPTableSize 00003                                           ; <- $C5 - Big Boo Boss
			!DefaultHPTableSize 00000                                           ; <- $C6 - Spotlight/disco ball
			!DefaultHPTableSize 00000                                           ; <- $C7 - Invisible mushroom
			!DefaultHPTableSize 00000                                           ; <- $C8 - Light switch
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;These are default HP table values for custom sprites. Here, valid custom sprite numbers are $00-$BF (according to pixi's
	;documentation). Same rules as above.
	;
	;Note that this alone does not support sprites whose starting HP differs based on its extra bits/bytes. Which means you need to
	;edit its init code to set its HP values accordingly rather than just relying on the default values here.
	;
	;If total HP mode is being used, along with the aformentioned conditional HP, the uberasm tool code or the spawning indicator
	;also needs to be modified to deduct how much HP for sprites yet to spawn to properly account for its conditional health.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		if !Setting_SpriteHP_UsingCustomSprites
			.DefaultCustSprHP
				!DefaultHPTableSize 00001                                           ; <- $00 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $01 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $02 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $03 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $04 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $05 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $06 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $07 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $08 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $09 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $0F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $10 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $11 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $12 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $13 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $14 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $15 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $16 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $17 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $18 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $19 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $1F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $20 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $21 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $22 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $23 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $24 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $25 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $26 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $27 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $28 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $29 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $2F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $30 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $31 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $32 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $33 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $34 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $35 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $36 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $37 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $38 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $39 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $3F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $40 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $41 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $42 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $43 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $44 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $45 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $46 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $47 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $48 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $49 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $4F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $50 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $51 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $52 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $53 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $54 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $55 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $56 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $57 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $58 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $59 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $5F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $60 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $61 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $62 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $63 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $64 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $65 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $66 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $67 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $68 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $69 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $6F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $70 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $71 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $72 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $73 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $74 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $75 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $76 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $77 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $78 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $79 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $7F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $80 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $81 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $82 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $83 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $84 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $85 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $86 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $87 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $88 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $89 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $8F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $90 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $91 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $92 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $93 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $94 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $95 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $96 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $97 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $98 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $99 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9A (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9B (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9C (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9D (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9E (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $9F (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A0 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A1 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A2 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A3 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A4 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A5 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A6 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A7 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A8 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $A9 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AA (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AB (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AC (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AD (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AE (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $AF (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B0 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B1 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B2 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B3 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B4 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B5 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B6 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B7 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B8 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $B9 (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BA (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BB (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BC (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BD (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BE (custom sprite name here)
				!DefaultHPTableSize 00001                                           ; <- $BF (custom sprite name here)
		endif