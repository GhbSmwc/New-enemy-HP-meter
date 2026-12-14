	incsrc "StatusBarDefines.asm"
;Freeram settings
	;NOTE:
	; - If boolean operators are involved on how much bytes used, the boolean operator will output either 0 for false
	;   or 1 for true. For example:
	;    12 * (1 && 1) would be ( "&&" is an AND boolean operator):
	;    12 * 1
	;    = 12
	
	
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;    !sprite_slots = Number of sprite slots: 12 for LoROM, 22 for SA-1
	;
	;[BytesUsed = 1                                                                                                       ;>1 Byte for HP meter state
	; + (!sprite_slots*2)                                                                                                 ;>!sprite_slots Bytes used for low bytes of current and max HP.
	; + ((!sprite_slots*2) * !Setting_SpriteHP_TwoByte)                                                                   ;>!sprite_slots Bytes used for the high bytes of current and max HP, if !Setting_SpriteHP_TwoByte == 1
	; + (!Setting_SpriteHP_DisplayGraphicalBar * !Setting_SpriteHP_BarAnimation)                                          ;>Byte used as a secondary fill amount for animation.
	; + ((!Setting_SpriteHP_DisplayGraphicalBar * !Setting_SpriteHP_BarAnimation)*(!Setting_SpriteHP_BarAnimation != 0))] ;>Byte used as a timer of how long the secondary fill amount pauses before following current HP fill.
	; + ((1 + !Setting_SpriteHP_TwoByte) * (!Setting_SpriteHP_TotalHPMode == 2))                                          ;>1-2 bytes used for how much HP of sprites yet to spawn (HP of unloaded sprites), for total mode.
	; + ((1 + !Setting_SpriteHP_TwoByte) * (!Setting_SpriteHP_TotalHPMode != 0))                                          ;>1-2 bytes used to track the max HP of total sprites, for total mode.
	;
	;A series of HP data stored in memory, in this order (placed contiguously, if any of these disabled (0 bytes),
	;following data occupies after the last used address without gaps in between):
	;
	; - Define: !Freeram_SpriteHP_MeterState
	; -- BytesUsed: 1
	; -- Description: State of the HP meter display, mainly acting as a sprite slot selector. The values here are:
	; --- When ranging from 0 to (!sprite_slots-1), will display HP. Each value here corresponds to a sprite slot index.
	; --- When ranging from !sprite_slots to (!sprite_slots*2)-1, is the same as above, but for "IntroFill" mode (when
	;     bosses appears, meter appears initially empty and fills up). Only used if !Setting_SpriteHP_BarAnimation == 1.
	; --- (!sprite_slots*2) is total HP mode.
	; --- (!sprite_slots*2)+1 is same as above but for introfill.
	; --- When equal to $FF, will not display the meter, which occurs when the enemy despawns or dies. Note that this
	;     will write blank tiles every frame.
	; --- When equal to $FE, will be "disabled", it will clear the tiles only this current frame, then sets itself to
	;     $FD. Make sure you don't set this to $FE every frame though.
	; --- When equal to $FD, will also be "disabled", this will not write anything on the spot the HP meter occupies
	;     (stops writing tiles here every frame, including blank tiles).
	;
	;  Disable mode is useful if you need a HUD element on that spot where the HP meter is placed on (when $FD). This
	;  also prevents IntroFill and enemy damage from displaying the HP meter.
	;
	; - Define: !Freeram_SpriteHP_CurrentHPLow
	; -- BytesUsed: !sprite_slots
	; -- Description: Sprite's current HP, low byte
	;
	; - Define: !Freeram_SpriteHP_MaxHPLow
	; -- BytesUsed: !sprite_slots
	; -- Description: Sprite's max HP, low byte
	;
	; - Define: !Freeram_SpriteHP_CurrentHPHi
	; -- BytesUsed: [BytesUsed = !sprite_slots * !Setting_SpriteHP_TwoByte]
	; -- Description: Sprite's current HP, high byte
	;
	; - Define: !Freeram_SpriteHP_MaxHPHi
	; -- BytesUsed: [BytesUsed = !sprite_slots * !Setting_SpriteHP_TwoByte]
	; -- Sprite's max HP, high byte
	;
	; - Define: !Freeram_SpriteHP_BarAnimationFill
	; -- BytesUsed: [BytesUsed = (!Setting_SpriteHP_DisplayGraphicalBar && !Setting_SpriteHP_BarAnimation)]
	; -- Description: A secondary fill amount of the bar, apart from the sprite's current HP's fill amount. This is to
	;    briefly show previous HP fill amount prior to taking damage or healing before gradually increases or decreases
	;    to the sprite's current HP fill amount. This is also used for IntroFill animation, it being the amount of fill
	;    as it fills up.
	;
	; - Define: !Freeram_SpriteHP_BarAnimationTimer
	; -- BytesUsed: [BytesUsed = (!Setting_SpriteHP_DisplayGraphicalBar && !Setting_SpriteHP_BarAnimation && (!Setting_SpriteHP_BarChangeDelay != 0))]
	; -- Description: Delay timer (decreases itself once per frame) before !Freeram_SpriteHP_BarAnimationFill increases
	;    or decreases to the sprite's current HP fill amount. This is ignored if "IntroFill" mode is active.
	;
	; - Define: !Freeram_SpriteHP_TotalHPOfUnloadedSprites
	; -- BytesUsed: [BytesUsed = (1 + !Setting_SpriteHP_TwoByte) * (!Setting_SpriteHP_TotalHPMode == 2)]
	; -- Description: The amount of HP of sprites not currently loaded (can be used as an ambush system where total HP includes enemies that aren't
	;    loaded until later after a certain number of them are defeated). This ASM will add the HPs of the currently loaded sprite slots, then add by
	;    this value, and the final result is the total current HP.
	;
	; - Define: !Freeram_SpriteHP_TotalMaxHP
	; -- BytesUsed: [BytesUsed = (1 + !Setting_SpriteHP_TwoByte) * (!Setting_SpriteHP_TotalHPMode != 0)]
	; -- Description: The amount of max HP of sprites when HP meter is in "total mode".
	;
	; Summary:
	; - LoROM number of bytes used: 25 to 55.
	; - SA-1 ROM number of bytes used: 45 to 95.
	;
	;If you want to know display the RAM usage of this, have !Setting_SpriteHP_DebugMode set to 1
	;and insert via uberasm tool. The console window will show the list of itemized used RAM, in "Address Tracker" format:
	;https://www.smwcentral.net/?p=section&a=details&id=39887.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		if !sa1 == 0
			!Freeram_SpriteHP_SpriteHPData = $7FACC4
		else
			!Freeram_SpriteHP_SpriteHPData = $418AFF
		endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Scratch RAM settings (very likely you don't need to change these)
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Scratchram_SpriteHP_SpriteSlotToDisplay = $188D|!addr
			;[1 byte]: This holds the current sprite slot used by various codes to determine what sprite slot the HP meter is showing.
			;This RAM address size must not be 3 bytes long (so $xx and $xxxx are okay, but $xxxxxx are not, it's being used in LDX
			;which lacks an absolute-long address for).
			;
			;Note that "HPSystemForSMWSprites.asm" also uses this, which hijacks various code in SMW, avoid using currently-reserved
			;scratch RAM such as $8A else glitches may occur.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Qusai-freeram for miscellaneous things (flags to prevent re-triggers)
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;[BytesUsed = !Setting_SpriteHP_BarAnimation && UsingWendyOrLemmy]. This RAM is only used when vanilla smw boss Wendy or Lemmy koopa
		;are running. For some reason, SMW either deletes those sprites temporarily ($14C8,x == $00), or just clear all the dummy sprites
		;including an unused one $1FD6. Therefore using sprite tables to determine if the introfill animation have already been played,
		;doesn't work and will replay the animation every time Wendy/Lemmy retreat in their pipes.
		;By default, this will use the last block in the level map16 data (bottom-right corner). Very unlikely you would need to use the
		;entire level dimension for a 1-screen boss room. It checks if this value != $25, then play the intro effect, then sets it to $00.
		;This also means you should not place any other block there.
			if !sa1 == 0
				!Ram_WendyLemmyIntroFlag		= $7EFFFF
			else
				!Ram_WendyLemmyIntroFlag		= $40FFFF
			endif
		;[BytesUsed = !sprite_slots * (!Setting_SpriteHP_DisplayHPOfSMWSprites && !Setting_SpriteHP_VanillaSprite_Chuck && (!Ram_SpriteTable_CharginChuck_InstaKillHaveDisplayedHP == 0))].
		;This RAM is used on a code that runs every frame for Chucks to switch the HP meter to them when they instantly die (cape spins,
		;kicked shells, bounce blocks, etc.). It is used to check if the meter have already been switch to them to make it only perform once.
		;I wouldn't want to add a hijack to every instance of $14C8 getting set to any of their death values. This should only be any unused
		;sprite table by the Chucks (and therefore must be cleared
		;when they load).
			!Ram_SpriteTable_CharginChuck_InstaKillHaveDisplayedHP = !1626
		;[BytesUsed = !sprite_slots * (!Setting_SpriteHP_DisplayHPOfSMWSprites && !Setting_SpriteHP_VanillaSprite_Rex)].
		;Same as above but for Rex.
			!Ram_SpriteTable_Rex_InstaKillHaveDisplayedHP = !1626
;Settings
	;HUD settings
		;Notes:
		;About XY tile positions:
		;Position are in units of tiles, not pixels. XY must be integers with X ranging from 0-31.
		;X increases when going rightwards, and Y increases when going downwards.
		;Y ranges depending on status bar type you using:
		; - For vanilla SMW: Y can only be 2-3. And...
		; -- When Y=2, X ranges 2-29.
		; -- When Y=3, X ranges 3-29.
		; - Super super status bar patch, Y ranges 0-4.
		; - For Minimalist status bar patches:
		; -- Top or Bottom: Y is always 0 as there is only a single row
		; -- For double, then Y is either 0 for top or 1 for bottom.
		; - For SMB3 status bar, Y is 0-3.
		;
		;XY positions are calculated to an address in StatusBarDefines.asm
		
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Number display settings
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_DisplayNumerical = 0
					;^Display HP numerically?
					; - 0 = Don't display numbers
					; - 1 = Display only current HP
					; - 2 = Display Current/Max
				!Setting_SpriteHP_NumericalTextAlignment = 2
					;^Alignment of the digits display:
					; - 0 = Digits at fixed location (may have leading spaces)
					; - 1 = Left-Aligned
					; - 2 = Right-aligned (if used with !Setting_SpriteHP_DisplayNumerical == 1, will treat this as using
					;   fixed location since layer 3 single-number alignment is redundant).
				!Setting_SpriteHP_ExcessDigitProt = 1
					;^Maximum character write failsafe. If there are longer strings than expected, the number display routine will simply
					; not display the number.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Position of the numerical HP display, will occupy this position and tiles to the right
			;when set to. Used when one of these are true:
			; - !Setting_SpriteHP_NumericalTextAlignment == 1 (left-aligned).
			; - !Setting_SpriteHP_DisplayNumerical == 1 AND !Setting_SpriteHP_NumericalTextAlignment == 2 (showing only current HP
			;   and is right-aligned).
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_NumericalPos_x = 21
				!Setting_SpriteHP_NumericalPos_y = 4
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Position for right-aligned, used when !Setting_SpriteHP_NumericalTextAlignment == 2 AND
			;!Setting_SpriteHP_DisplayNumerical == 2 (right-aligned and showing both current and max HP). This occupies tiles at
			;this position, and to the left.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_NumericalPosRightAligned_x = 31
				!Setting_SpriteHP_NumericalPosRightAligned_y = 4
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Tile properties for numbers
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_Numerical_PropPage	= 0	;>Valid values: 0-3
				!Setting_SpriteHP_Numerical_PropPalette	= 6	;>Valid values: 0-7
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Graphical bar settings
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_SpriteHP_DisplayGraphicalBar = 1
				;^Display a bar representing percentage as fill?
				; - 0 = don't show the bar
				; - 1 = display the bar
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;XY position of the bar
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Extend (as in the whole bar, on tiles it occupies) which direction from a given XY positon?
				;NOTE: Not to be confused with !Setting_SpriteHP_LeftwardsBar, which deals with the FILL DIRECTION.
				; - 0 = Rightwards
				; - 1 = Leftwards (Note that along with !Setting_SpriteHP_GraphicalBar_VariableMiddleLength != 0,
				;       subroutine "WriteBarToHUDLeftwards" and the Format2 varient will be used).
					!Setting_SpriteHP_BarExtendLeft = 1
				;This uses this position and tiles to the right, used when !Setting_SpriteHP_BarExtendLeft == 0 OR !Setting_SpriteHP_GraphicalBar_VariableMiddleLength == 0
					!Setting_SpriteHP_GraphicalBarPos_x = 23
					!Setting_SpriteHP_GraphicalBarPos_y = 1
				;Same as above but if !Setting_SpriteHP_BarExtendLeft == 1 AND !Setting_SpriteHP_GraphicalBar_VariableMiddleLength == 1
				;and that this is the XY pos of the RIGHTMOST tile, not the leftmost, and occupies tiles to the left from here.
					!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x = 31
					!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y = 1
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;These below affect how much fill capacity the bar has. This value is equal to LeftPieces + (MiddlePieces * MiddleLength) + RightPieces.
			;For more information, see info about graphical bar linked from "Documentations of other ASM resources" in the readme. Setting them to 0
			;will exclude the type of tile on the bar. 1-255 are valid and will include that tile on the HUD. 256+, don't use those values.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Number of pieces on each tile
					!Setting_SpriteHP_GraphicalBar_LeftPieces                  = 3             ;\These are the amount of fill capacity of each part of the bar.
					!Setting_SpriteHP_GraphicalBar_MiddlePieces                = 8             ;|
					!Setting_SpriteHP_GraphicalBar_RightPieces                 = 3             ;/
					
				!Setting_SpriteHP_GraphicalBar_VariableMiddleLength = 2
					;^Variable-middle-length bar based on max HP?
					; - 0 = No
					; - 1 = Yes, based on max HP.
					; - 2 = Yes, based on sprite number or total HP mode.
					; Notes:
					; - See "SharedSubroutines/Subroutines.asm", under "SetEnemyHPBarAttributes:" to customize
					;   length of the bar on certain conditions.
					; - The tiles reserved for the bar is assumed to always be the maximum length of the bar
					;   of the whole game. If the bar is shorter, the space where the bar can extend to
					;   remains used. Example (ASCII) with a middle-max-length of 9:
					; 
					; -- [=========] <-This is the bar at it's maximum length
					; -- **[=======] <-This is the bar at its shortest length with !Setting_SpriteHP_BarExtendLeft == 1. The "*" means a blank tile is written every frame.
					; -- [=======]** <-Same as above but !Setting_SpriteHP_BarExtendLeft == 0
					; 
					;    This is so that the meter can disappear properly. See following define to ensure that.
					
				!Setting_SpriteHP_GraphicalBar_VariableMiddleLengthMax = 9
					;^Value entered here must be the middle length of the bar when it is the longest
					; in your entire game. Only used when
					; !Setting_SpriteHP_GraphicalBar_VariableMiddleLength != 0. For example, with
					; possible lengths being 7, 8 or 9, then 9 should be entered here. This is
					; needed to know how many 8x8 tiles to clear when the meter disappears.
					
				!Setting_SpriteHP_GraphicalBarMiddleLength           = 7
					;^Fixed length of bar (number of middle tiles). Only used if !Setting_SpriteHP_GraphicalBar_VariableMiddleLength == 0.
					; Full screen width is 32 tiles.
					
			!Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull	= 3
				;^Round away from 0% and/or 100% when fill is close to such values:
				; - 0 = Allow bar to display 0% when HP is very close to zero and 100% when close to max.
				; - 1 = Display 1 piece filled when low on HP and only 0 if HP is 0.
				; - 2 = Display MaxPieces-1 when nearly full.
				; - 3 = Display 1 piece or MaxPieces-1 if close to 0 or MaxPieces.
				
			!Setting_SpriteHP_BarFillRoundDirection = 0
				;^Rounding to nearest integer fill amount of the bar:
				; - 0 = Round to nearest
				; - 1 = Round down (floor, bar may display 0 fill amount when close to when !Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull isn't 1 or 3).
				; - 2 = Round up (ceiling, bar may display full when close to when !Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull isn't 2 or 3).
				
			!Setting_SpriteHP_LeftwardsBar                       = 1
				;^Fill direction. 0 = Left-to-right, 1 = Right-to-left. Note that the given XY position will occupy that position and N tiles towards
				; the right regardless of leftwards or not.
				
			;Tile properties (X-flip for leftwards bar is already handled.)
				!Setting_SpriteHP_Bar_PropPage                      = 0  ;>Use only values 0-3
				!Setting_SpriteHP_Bar_PropPalette                   = 6  ;>Use only values 0-7
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Bar animation stuff
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_BarAnimation			= 1
					;^Show animation of the bar:
					; - 0 = HP bar instantly updates when the enemy heals or take damage
					;   (!Freeram_SpriteHP_BarRecord and introfill is no longer used).
					; - 1 = Shows animation (gradual change, rapid-flicker, transparent
					;   effect to display previous and current HP fill amounts to indicate
					;   damage and healing).

				!Setting_SpriteHP_FillDelayFrames				= $00
					;^Speed that the bar fills up. Only use these values:
					; $00,$01,$03,$07$,$0F,$1F,$3F or $7F. Lower values = faster

				!Setting_SpriteHP_BarFillUpPerFrame			= 0
					;^How many pieces in the bar filled per frame. This overrides
					; !Setting_SpriteHP_FillDelayFrames when 2+. Higher = faster filling animation.

				!Setting_SpriteHP_EmptyDelayFrames				= $01
					;^Speed that the bar drains after damage. Only use these values:
					; $00,$01,$03,$07$,$0F,$1F,$3F or $7F. Lower values = faster

				!Setting_SpriteHP_BarEmptyPerFrame		= 2
					;^How many pieces in the bar drained per frame. This overrides
					; !Setting_SpriteHP_EmptyDelayFrames when 2+. Higher = faster draining
					; animation.

				!Setting_SpriteHP_BarChangeDelay				= 30
					;^How many frames the record effect (transparent effect) hangs
					; before shrinking down to current HP, up to 255 is allowed.
					; Also applies to healing animation, where the meter shows
					; a transparent part before filling that area up when enabled.
					; Set to 0 to disable (will also disable !Freeram_SpriteHP_BarAnimationTimer
					; from being used). Remember, the game runs 60 FPS. This also applies
					; to healing should !Setting_SpriteHP_ShowHealedTransparent be enabled.

				!Setting_SpriteHP_ShowHealedTransparent		= 1
					;^Show HP change effect when healing:
					; - 0 = show opaque sliding upwards animation.
					; - 1 = show amount healed as transparent segment.
					; Note that reguardless of this setting, there's an optional sound effect
					; for filling (for healing and intro-fill).

				!Setting_SpriteHP_ShowDamageTransperent		= 1
					;^- 0 = show no transparent (if !Setting_SpriteHP_BarAnimation is
					; -     enabled, would perform a sliding down animation as opaque)
					; - 1 = show transparent.
					; This applies when the sprite takes damage.
				;Sound effect when the bar fills up (boss intro and when enemy heals).
				;See https://www.smwcentral.net/?p=viewthread&t=6665
					!Setting_SpriteHP_FillingSFXNumb		= $23		;>Sound number (set to 0 to disable SFX)
					!Setting_SpriteHP_FillingSFXPort		= $1DFC|!addr	;>Use $1DF9, $1DFA, or $1DFC, followed by "|!addr" if you're using SA-1
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Enemy name Settings
		;
		;Notes:
		; - To edit names, see "UberASMTool/level/DisplayEnemyHP.asm" under "Main enemy names table" and
		;   "Alternative enemy names handler".
		;   Make sure the number of characters between the quotes, or if using hex values, are equal on
		;   each name entry.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_SpriteHP_ShowName = 2
				;^Show enemy names:
				; - 0 = no
				; - 1 = yes (left-aligned)
				; - 2 = yes (right-aligned)
			;XY position of the LEFTMOST tile of the string (occupies this tile and
			;!Setting_SpriteHP_EnemyNames_CharLength-1 tiles after). Unlike aligned number display, or bar-extend-left,
			;this always extends to the right.
				!Setting_SpriteHP_EnemyNames_x = 18
				!Setting_SpriteHP_EnemyNames_y = 0
			!Setting_SpriteHP_EnemyNames_CharLength = 14
				;^Number of tiles/characters the names occupy. Each name must have this amount of characters exactly, too
				; long or too short can result in garbage tiles, causing the sprite with the incorrect length an all names
				; after it within the table to have garbage/wrong text. Applies to main sprites, custom sprites, and
				; special handlers under "Alternative enemy names handler".
			;Tile properties for enemy names.
				!Setting_SpriteHP_EnemyNames_PropPage    = 0 ;>Valid values are 0-3.
				!Setting_SpriteHP_EnemyNames_PropPalette = 6 ;>Valid values are 0-7.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Patching settings
	;
	;These are configurations for the patch "HPSystemForSMWSprites.asm".
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_RemoveOrApplyPatch		= 1
			;^Option to install or remove the patch.
			; 0 = Remove patch, 1 = Install.
			; NOTES:
			; - If you make hex edits at certain addresses, and you have patch this with this option set to
			;   0, it will revert your hex edits in the process of restoring the game. This is because of the
			;   restore function assumes you haven't hex edited at those addresses. The hijack locations are
			;   found in "HPSystemForSMWSprites.asm", where org $xxxxxx indicates where to place data on (as well
			;   as the macro calling "HijacksForFallingOffScrn").
			; - Modifications note (when set to 1):
			; -- The sprite table clearing routine (often runs when sprite spawns) so that it spawns with an
			;    appropriate HP by default.
			; - Will at least apply a HP jankfix (stomps and fireballs contribute to 1 damage to the boss, and dies
			;   when reaching a certain value depending on the last attack) for Chucks, Ludwig, Morton, and Roy once
			;   also enabled on said sprites.
			
		!Setting_SpriteHP_Modify5FireballsSystem = 1
			;^Make change on how fireballs work with $190F's bit 3 (%----X---), "takes 5 fireballs to kill":
			; - 0 = Keep vanilla (will treat $1528 ($329A in SA-1) as a damage counter).
			; - 1 = Deal direct damage (will use this patch's HP values directly, and no longer touches $1528)
			;Warning: This will affect all sprites using the 5-fireballs system when set to 1. The good news
			;is that in vanilla SMW, only Chucks use this, and is extremely rare for custom sprites to use this.
			;
			;NOTES:
			; - If you wish to have this set to 1 and are using Chucks in your game, then you need to have
			;   !Setting_SpriteHP_VanillaSprite_Chuck == 1 because otherwise their HP system would be broken
			;   (Having !Setting_SpriteHP_VanillaSprite_Chuck == 0 would revert chuck to use $1528 when being
			;   stomped, but the fireball damage code would not use $1528 but this patch's HP values instead,
			;   resulting in them having 2 separate HP values that they die when either one of them reaches a
			;   death value).
			;
			; - If a sprite have its own built-in fireball damage handler, like Ludwig/Morton/Roy, and have
			;   $190F's "takes 5 fireballs to kill" be set, then it is possible the sprite takes both damage
			;   from the fireball's code and its own built-in. Again, I don't recommend this.
			
		!Setting_SpriteHP_UsingCustomSprites = 1
			;^You using custom sprites (pixi)? 0 = No, 1 = Yes. This basically ignores RAM $7FAB10
			; when 0. Warning, having this set to 1 without custom sprite system installed results
			; in $7FAB10 being garbage values on certain emulators, which can cause glitches on
			; those emulators related to the HP meter system to incorrectly think sprites are
			; custom or not.
		!Setting_SpriteHP_PixiDisable255SpritesPerLevel = 0
			;^This is pixi's "!Disable255SpritesPerLevel" setting. The value here must match that, because
			; the patch also modifies the suboffscreen routine.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Apply (proper) HP system on various vanilla SMW sprites: 0 = no, 1 = yes.
		;Use only mentioned values, unless stated otherwise.
		;This also reverts the amount of HP a sprite has.
		;
		;Note that if the following sprites below are disabled (set to 0) and are used in a level with the total HP
		;system being active, may not count their HP correctly. Thus I recommend having these turned on if they are
		;used in a level with total HP running during an ambush system running.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Enemy class settings. NOTE: While these are used by SMW sprites, any custom sprite that uses vanilla SMW's
			;interaction will also be affected by these.
				!Setting_SpriteHP_DisplayHPOfSMWSprites			= 1
					;^Simply *display* the HP of individual smw sprites?
					; - 0 = Will not display HP.
					; - 1 = Will display the HP (requires !Setting_SpriteHP_RemoveOrApplyPatch == 1, and that also applies the jankfix).
					; Note: This does not disable total HP mode.
					
				!Setting_SpriteHP_VanillaSprite_OneShotSprites			= 1
					;^Apply HP for all one-shot enemies. Modifies various vanilla kill routines used by the vast majority
					; of enemies. 0 = No, 1 = Yes.
					;
					; Notes:
					; - This includes enemies that turn into another sprite number when jumped on. Most of these will treat
					;   them as if they have 2 HP with the first jump transforming the sprite and now have 1 HP:
					; -- Dino Rhino (sprite $6E).
					; -- Winged enemies like Koopas and Galoomba (sprites $08-$0C, and $10).
					; -- It does not include parachute enemies (Galoomba and Bob-omb, sprite $3F and $40), because when
					;    they land, it would've shown that they taken damage by themselves (will be treated as having 1 HP).
					; -- A variant of Super Koopa that start running from the ground (sprite $73) that have a flashing cape
					;    (placed at even X position in Lunar Magic).
					; - Other enemies listed below will show the health meter in unique ways:
					; -- Enemies that don't get killed at all by stomps but instead simply change states will show no damage
					;    but will still display the meter: Wiggler ($86), Dry Bones ($30, $32), Bony Beetle ($31).
					; -- When regular Koopas Troopas ($04-$07) seperated from their shells, the HP meter will switch to the
					;    sprite slot of the spawned shell-kess koopa ($00-$03, with the exception that you do not wish
					;    koopas get forced out of shells, see !Setting_SpriteHP_Koopas_ClassicBehavior). This is because the
					;    regular Koopa Troopas and the shell (wheather it's empty or stunned inside their shell with eyes
					;    showing) are the same sprite, just with a different state. When a shell-less koopa is launched out
					;    of the shell, that is a new sprite being spawned, and when they enter a shell, the shell-less koopa
					;    despawns and the shell becomes a koopa troopa.
					; --- That, along with the glitch of immidiately kicking the shell that the shell-less koopa just entered
					;     makes the shell an empty shell is a reason I can't have the meter not be on an empty shell.
					; - If there are enemies/sprites that shouldn't have HP meter display for them when killed, see under the
					;   label "ZeroOutHPOfOneShotSprites" in HPSystemForSMWSprites.asm. This runs once per sprite gets
					;   insta-killed.
					; - For enemies that are switching states or changing sprite number from a thing that should have an HP
					;   meter and currently displayed for, into another thing that should make its HP meter disappear, see
					;   "UberASMTool/level/DisplayEnemyHP.asm" under label ".CheckForBlacklistedSprites" (without the JSR
					;   in front of it). Note that this runs EVERY FRAME while the meter is active.
					;
					;   Alternatively, for custom sprites, you can simply make it hide the meter like so in its sprite code:
					;    ;[...]
					;    ;Assuming X is the current sprite slot processed
					;    JSL !SharedSub_SpriteHPGetSlotIndex
					;    TXA
					;    CMP !Scratchram_SpriteHP_SpriteSlotToDisplay ;>CPX $xxxxxx does not exists, 
					;    BNE .DontHideMeter ;>If meter is on other sprite and not this, don't suppress it.
					;    .HideHPMeter
					;     LDA #$FF
					;     STA !Freeram_SpriteHP_MeterState
					;    .DontHideHPMeter
					; - If you are using custom sprites with their own stun/death handler for one-shots (either within sprite
					;   code or pixi routine), you'll need to modify it if you wished to also make the HP meter switch to that
					;   enemy. This can be done like so:
					;    JSL !SharedSub_SpriteHPDamage
					;   If it's another sprite it interacts with, and uses the Y register for that other sprite, then do this
					;   instead:
					;    PHX
					;    TYX
					;    JSL !SharedSub_SpriteHPDamage
					;    PLX
					; - This does not include Reznor, however it is catagorized as "bosses" instead.
					; - With this set to 1, this also makes the HP meter switch/show when hit by an attack they're immune to:
					; -- Getting hit by fireballs (both via fire Mario/Luigi and yoshi), if $167A bit 1 is clear.
					; -- Capespins
					; -- Spinjumping or jumping while on yoshi, on enemies when they're immune to such attacks and would
					;    simply bounce the player (e.g Spiny, Boo)
					; - This also covers enemies that are normally invincible, thus functioning like a Gordo in KatAM.
					
				!Setting_SpriteHP_VanillaSprite_Bosses			= 1
					;^Same with bosses. It includes:
					; - Big boo boss
					; - Wendy and Lemmy (share most of the same code)
					; - Ludwig, Morton, and Roy (same as above). NOTE: Like the Chuck enemies, they also have fireball/stomp
					;   jank that needs to be fixed for a proper HP system (and to display it).
					; - Iggy and Larry (will have 1 HP and only dies by falling in the lava)
					; - Reznor (each of them). Note that this is catagorized as bosses rather than one-shot sprites. Also
					;   note that if !Setting_SpriteHP_TotalHPMode is nonzero, the meter will calculate the total HP of each
					;   Reznor.

			;Specific sprites to apply.
			;NOTE:
			; - Although these enemies have health, they occasionally still use the 1-shot kill routine on certain deaths,
			;   and when this happens while !Setting_SpriteHP_VanillaSprite_OneShotSprites == 0, may cause a 1-frame late
			;   bar damage animation (such as when the meter is in total HP mode, the bar's damage fill decreases for a frame
			;   (sometimes if set to decrease every N frames)) then a frame later freezes (because such an instant-kill
			;   routine is unmodified, and will have to wait the next frame over to realize the every-frame-hijack-code that
			;   the sprite is now killed).
				!Setting_SpriteHP_VanillaSprite_Chuck		= 1
					;^Apply HP system for all chucks. Will at least fix the jank of stomp and fireball damage.
					
				!Setting_SpriteHP_VanillaSprite_Rex			= 1
					;^This will display HP of Rex:
					; - 0 = No
					; - 1 = Yes (handled via RAM $C2 as vanilla, transfers to HP RAMs used by here,
					;   cannot be over 255 even with !Setting_SpriteHP_TwoByte == 1)
					; - 2 = Yes (uses the new HP RAM directly, which allows more than 255 HP if
					;   !Setting_SpriteHP_TwoByte == 1). $C2 is now a state handler to determine if
					;   the sprite is normal, or half-squished. Note that spin jumps are always
					;   insta-kill.
				
				!Setting_SpriteHP_VanillaSprite_Pokey		= 1
					;^Show HP of Pokey (HP = how many segments, including the head)
					; - 0 = No
					; - 1 = Yes
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Amount of HP SMW sprites has (for non-one-shot sprites, including ones that optionally be insta-killed by a specific
		;attack).
		;
		;NOTE: SMW only have hit counts being an 8-bit unsigned integer stored within various sprite tables (Chucks and any
		;sprites using the 5 fireballs to kill: $1528, Ludwig/Morton/Roy: $1626, Big Boo Boss, Wendy and Lemmy: $1534). This
		;means up to 255 health and damage are allowed, and those do not support 16-bit HP system (even if you set
		;!Setting_SpriteHP_TwoByte == 1). This does not include 1-shot enemies (they'll strictly be 1 HP and dies instantly
		;from any attack). That is, unless stated otherwise.
		;
		;This only applies if !Setting_SpriteHP_RemoveOrApplyPatch == 1 and their respective settings being 1.
		;
		;For other sprites to modify default HP value, see "HPSystemForSMWSprites.asm":
		; - Vanilla SMW: (which are mostly 1-shot), see under ".DefaultSMWSprHP".
		; - Custom sprites (pixi): see under ".DefaultCustSprHP".
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Chucks. Values can be up to 65535 if these conditions are met:
			; - !Setting_SpriteHP_TwoByte == 1
			; - !Setting_SpriteHP_Modify5FireballsSystem == 1
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_VanillaSprite_Chucks_HPAmount		= 15	;>This applies to all chuck variants and all sprites with "Take 5 fireballs to kill" of $190F's bit 3.
				!Setting_SpriteHP_VanillaSprite_Chucks_StompDamage	= 5	;>Amount of HP loss when taking damage from stomp attacks
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Rex. Values can be up to 65535 if these conditions are met:
			; - !Setting_SpriteHP_VanillaSprite_Rex == 2
			; - !Setting_SpriteHP_TwoByte == 1
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_VanillaSprite_Rex_HPAmount		= 2
					;^Amount of HP Rex has (only stomps, other attacks are insta-kill).
					;Note that after the first stomp attack will leave the Rex in his 1/2 height form.
				!Setting_SpriteHP_VanillaSprite_Rex_StompDamage		= 1
					;^The only nonlethal damage in the game.
			
			!Setting_SpriteHP_VanillaSprite_BigBooBoss_HPAmount		= 3	;>Amount of HP Big Boo boss have.
			!Setting_SpriteHP_VanillaSprite_BigBooBoss_ThrownItemDamage	= 1	;>Amount of damage Big Boo boss takes from any thrown sprite.
			
			!Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount	= 3		;\Same as before.
			!Setting_SpriteHP_VanillaSprite_WendyLemmy_StompDamage	= 1		;/
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Following settings are HP and damage values for Ludwig, Morton and Roy.
			;
			;Be careful with having too much health and too little damage from stomp attacks for Roy, if its possible to stomp Roy
			;too many times (from my testing, 7 and higher) before he dies, the pillars of the arena can glitch since Nintendo
			;didn't program a limit on how far the pillars can move. To know if its possible, do the math:
			;NumberOfStomps = ceiling(Health/StompDamage), where ceiling rounds the number up to an integer. A division by zero
			;obviously means you can trigger the walls bugging out without damage.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount	= 12
				!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_StompDamage	= 4
				!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_FireballDamage	= 1
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;For any sprite whose tweaker $190F's bit 3 (%wcdj5sDp, takes 5 fireballs to kill; bit 3) is set.
		;And along with other tweaker settings:
		; - $166E's bit 4 ("Disable fireball killing") to be 0 or false.
		; - $167A's bit 1 ("Invincible to star/cape/fire/bouncing bricks") to be 0 or false.
		;
		;If !Setting_SpriteHP_Modify5FireballsSystem == 1, this will directly subtract the new sprite's HP RAM instead of $1528.
		;This also applies to yoshi fireball (note that this can hit multiple times)
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_SpriteHP_FireballDamageAmount			= 3
				;^Amount of damage sprites receives from fireball damage.
				; With !Setting_SpriteHP_Modify5FireballsSystem == 0
				; this cannot be over 255. However if
				; !Setting_SpriteHP_Modify5FireballsSystem == 1 and
				; !Setting_SpriteHP_TwoByte == 1, then 65535 is the limit instead.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Fixes and additions
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Sound effects. Setting Sound numbers to $00 will not play any sound nor suppress any existing sound effect
			;within a frame on the channel.
			;
			;NOTE: the "|!addr" is needed so that the address ("SoundPort") supports both LoROM and SA-1.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;When the fireball damages enemies with the "take 5 fireballs to kill" bit being set.
				;See: https://www.smwcentral.net/?p=viewthread&t=6665
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					!Setting_SpriteHP_VanillaSprite_5FireballsToKill_SoundNumber	= $28		;>Set to 0 to disable.
					!Setting_SpriteHP_VanillaSprite_5FireballsToKill_SoundPort	= $1DFC|!addr
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Same but when shooting fireballs to Ludwig, Morton, and Roy.
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_Damage_SoundNumber	= $28
					!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_Damage_SoundPort	= $1DFC|!addr
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Sound effect when a thrown sprite hits Pokey (note that it does not count towards the consecutive
				;enemies hit by shell).
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					!Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundNumber = $03 ;>Setting this to 0 will revert a hijack at $02B7DB
					!Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundPort = $1DF9|!addr
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;When enemies sink in lava (only applies to sprites that gradually sinks)
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					!Setting_SpriteHP_VanillaSprite_LavaSink_SoundNumber = $20
					!Setting_SpriteHP_VanillaSprite_LavaSink_SoundPort = $1DFC|!addr
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;When Iggy/Larry gets hit by fireball
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					!Setting_SpriteHP_VanillaSprite_IggyLarry_Push_SoundNumber = $28
					!Setting_SpriteHP_VanillaSprite_IggyLarry_Push_SoundPort = $1DFC|!addr
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Misc
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_SpriteHP_Koopas_ClassicBehavior = 0
				;^Koopas do what when stomped/stunned-in-shells (this is because of a hijack at $01AA14):
				; - 0 = Come out of shells (vanilla).
				; - 1 = Stay in their shells (applies hex edits at $0196C6 and $01AA15).
				; Note that the patch still applies HP transfer code for when koopas enter their shells since it's possible
				; to place shell-less koopas in the level either via LM or sprite spawn.
			!Setting_SpriteHP_ClassicFireball = 0
				;^Enemies simply die and not spawn (actually, transforms into) coin?
				; - 0 = No, keep vanilla (will spawn a coin)
				; - 1 = Yes (will die falling off the screen, allowing HP meter) and not spawn a coin.
			;Classic Fireball Settings
				!Setting_SpriteHP_ClassicFireball_Speed = $10
					;^X speed of a sprite being knocked by fireball. Use only values $00-$7F.
					; Negative speeds automatically handled.
				!Setting_SpriteHP_ClassicFireball_Score = $05
					;^Score awarded, only use these values:
					; - $00 = No score
					; - $01 = 10
					; - $02 = 20
					; - $03 = 40
					; - $04 = 80
					; - $05 = 100
					; - $06 = 200
					; - $07 = 400
					; - $08 = 800
					; - $09 = 1000
					; - $0A = 2000
					; - $0B = 4000
					; - $0C = 8000
					; - $0D = 1-up
			!Setting_SpriteHP_LavaSinkingFix = 1
				;^Apply a bugfix that sprites sinking in lava moving left goes through solid blocks?
				; - 0 = No
				; - 1 = Yes
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Size of the HP and total mode:
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Size of the HP data:
		; - 0 = 8-bit HP (HP up to 255)
		; - 1 = 16-bit (HP up to 65535).
			!Setting_SpriteHP_TwoByte = 1
		;The maximum number of digits to be displayed. Obviously you
		;wouldn't set this above 3 for 8-bit HP and above 5 for 16-bit.
			!Setting_SpriteHP_MaxDigits	= 3
		;Apply a mode where the meter shows total HP across multiple sprites:
		; - 0 = No
		; - 1 = Yes (takes the total HP of all applicable loaded sprites)
		; - 2 = Yes (same as above but also including the value in !Freeram_SpriteHP_TotalHPOfUnloadedSprites)
			!Setting_SpriteHP_TotalHPMode = 2
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Debug settings
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_DebugMode = 0
			;^Display debug info:
			; - 0 = No
			; - 1 = Yes:
			; -- Displays the HP data RAM usage on asar console (Warning: would not work for pixi due to print command
			;    reserved for description, have it set to 0 for pixi if this happens).
			; -- In-game, the HUD shows the meter state and the slot number (hexadecimal):
			; --- SS LL
			;    SS = State number (value of RAM !Freeram_SpriteHP_MeterState), LL = Sprite slot number (if non-slot state,
			;    will show up as "--", otherwise it's values from $00 to either: $0B for LoROM or $15 in SA-1).
		;XY Position (in tiles, same with the numerical and bar XY pos). The leftmost tile of the display.
			!Setting_SpriteHP_Debug_XPos = 0
			!Setting_SpriteHP_Debug_YPos = 0
		;Tile properties settings (use only values stated)
			!Setting_SpriteHP_Debug_PropPage = 0 ;>Valid: 0-3
			!Setting_SpriteHP_Debug_PropPalette = 6 ;>Valid: 0-7
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Don't touch these unless you know what you're doing
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	if !Setting_SpriteHP_DisplayGraphicalBar == 0	;>Override to disable unused animation for the bar if the bar doesn't exist.
		!Setting_SpriteHP_BarAnimation = 0
	endif
	!SpriteHP_MaxHPAndDamageValue = min((10**!Setting_SpriteHP_MaxDigits)-1, (2**(8*(1+!Setting_SpriteHP_TwoByte)))-1)
		;^This obtains the maximum value to display, either 9/99/999/9999 or 255/65535.
	;Check if user enters over-limit values
		!SpriteHP_5FireballsMaxHPAndDamageValue = 255
		if and(notequal(!Setting_SpriteHP_Modify5FireballsSystem, 0), notequal(!Setting_SpriteHP_TwoByte, 0))
			!SpriteHP_5FireballsMaxHPAndDamageValue = 65535
		endif
		!SpriteHP_RexMaxHPAndDamageValue = 255
		if and(equal(!Setting_SpriteHP_VanillaSprite_Rex, 2), notequal(!Setting_SpriteHP_TwoByte, 0))
			!SpriteHP_RexMaxHPAndDamageValue = 65535
		endif
		
		assert !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount <= !SpriteHP_5FireballsMaxHPAndDamageValue, "Chuck's HP is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_Chucks_StompDamage <= !SpriteHP_5FireballsMaxHPAndDamageValue, "Chuck's stomp damage is over the limit."
		assert !Setting_SpriteHP_FireballDamageAmount <= !SpriteHP_5FireballsMaxHPAndDamageValue, "Fireball damage is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_Rex_HPAmount <= !SpriteHP_RexMaxHPAndDamageValue, "Rex's HP is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_Rex_StompDamage <= !SpriteHP_RexMaxHPAndDamageValue, "Rex's stomp damage is over the limit."
		
		assert !Setting_SpriteHP_VanillaSprite_BigBooBoss_HPAmount <= 255, "Big Boo Boss HP over the limit."
		assert !Setting_SpriteHP_VanillaSprite_BigBooBoss_ThrownItemDamage <= 255, "Big Boo Boss thrown item damage is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount <= 255, "Wendy and Lemmy HP is over the limit"
		assert !Setting_SpriteHP_VanillaSprite_WendyLemmy_StompDamage <= 255, "Wendy and Lemmy stomp damage is over the limit."
		
		assert !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount <= 255, "Ludwig/Morton/Roy HP is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_StompDamage <= 255, "Ludwig/Morton/Roy stomp damage is over the limit."
		assert !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_FireballDamage <= 255, "Ludwig/Morton/Roy Fireball damage is over the limit."
		
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Obtain addresses representing HP data
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!CurrentAddressToAssignDefine_SpriteHPData #= !Freeram_SpriteHP_SpriteHPData
			if not(defined("MacroGuard_SpriteHPData"))
				;This tells asar that setting these defines are done, since includeonce fails if two ASMs calls this same define file from different incsrc paths.
					!MacroGuard_SpriteHPData = 1
				;^Labels, structs, functions, and macros, they cannot be redefined. And includeonce fails if there are two involved
				; ASM files incsrcs with a different path to the same ASM file in which that file uses includeonce:
				; https://github.com/RPGHacker/asar/issues/287
				macro MacroAssignDefineOneAfterAnother(Define_Name, Size, Define_Name_Offseter)
					;This macro assigns Define_Name to an address, then offsets (Plus Size)
					;to the first byte after the last byte of Define_Name. This is useful
					;for having multiple defines at contiguous regions by repeatedly calling
					;this macro with different Define_Name.
					!{<Define_Name>} #= !{<Define_Name_Offseter>}
					!{<Define_Name_Offseter>} #= <Size>+!<Define_Name_Offseter>
				endmacro
			endif
			;Pixi does not have "!sprite_slots" but have "!SprSize" ("asm/sa1def.asm") instead at the time of making this.
				if not(defined("sprite_slots"))
					if !sa1 == 0
						!sprite_slots = 12
					else
						!sprite_slots = 22
					endif
				endif
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;The following also needs to have each of them be calling macros once, else they end up being set again to another,
			;different RAM address.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_MeterState, 1, CurrentAddressToAssignDefine_SpriteHPData)
				%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_CurrentHPLow, !sprite_slots, CurrentAddressToAssignDefine_SpriteHPData)
				%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_MaxHPLow, !sprite_slots, CurrentAddressToAssignDefine_SpriteHPData)
				if !Setting_SpriteHP_TwoByte
					%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_CurrentHPHi, !sprite_slots, CurrentAddressToAssignDefine_SpriteHPData)
					%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_MaxHPHi, !sprite_slots, CurrentAddressToAssignDefine_SpriteHPData)
				endif
				if !Setting_SpriteHP_BarAnimation
					%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_BarAnimationFill, 1, CurrentAddressToAssignDefine_SpriteHPData)
					if !Setting_SpriteHP_BarChangeDelay
						%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_BarAnimationTimer, 1, CurrentAddressToAssignDefine_SpriteHPData)
					endif
				endif
				if !Setting_SpriteHP_TotalHPMode
					if !Setting_SpriteHP_TotalHPMode == 2
						%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_TotalHPOfUnloadedSprites, 1+!Setting_SpriteHP_TwoByte, CurrentAddressToAssignDefine_SpriteHPData)
					endif
					%MacroAssignDefineOneAfterAnother(Freeram_SpriteHP_TotalMaxHP, 1+!Setting_SpriteHP_TwoByte, CurrentAddressToAssignDefine_SpriteHPData)
				endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Get status bar addresses
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Detect user trying to make a right-aligned single number (which avoids unnecessarily use suppress leading zeroes)
			!Setting_SpriteHP_NumericalRightAlignedSingleNumber = and(equal(!Setting_SpriteHP_NumericalTextAlignment, 2),equal(!Setting_SpriteHP_DisplayNumerical, 1))
		
		!Setting_SpriteHP_Numerical_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_NumericalPos_x, !Setting_SpriteHP_NumericalPos_y, !RAM_0EF9)
		!Setting_SpriteHP_NumericalRightAligned_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_NumericalPosRightAligned_x, !Setting_SpriteHP_NumericalPosRightAligned_y, !RAM_0EF9)
		!Setting_SpriteHP_GraphicalBar_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_x, !Setting_SpriteHP_GraphicalBarPos_y, !RAM_0EF9)
		!Setting_SpriteHP_EnemyNames_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_EnemyNames_x, !Setting_SpriteHP_EnemyNames_y, !RAM_0EF9)
		!Setting_SpriteHP_DebugDisplayAddrTile = !VanillaStatusBarXYToAddress(!Setting_SpriteHP_Debug_XPos, !Setting_SpriteHP_Debug_YPos, !RAM_0EF9)
		
		if !UsingCustomStatusBar
			!Setting_SpriteHP_Numerical_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_NumericalPos_x, !Setting_SpriteHP_NumericalPos_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_Numerical_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_NumericalPos_x, !Setting_SpriteHP_NumericalPos_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
			
			!Setting_SpriteHP_NumericalRightAligned_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_NumericalPosRightAligned_x, !Setting_SpriteHP_NumericalPosRightAligned_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_NumericalRightAligned_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_NumericalPosRightAligned_x, !Setting_SpriteHP_NumericalPosRightAligned_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
			
			!Setting_SpriteHP_GraphicalBar_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_x, !Setting_SpriteHP_GraphicalBarPos_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_GraphicalBar_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_x, !Setting_SpriteHP_GraphicalBarPos_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
			
			!Setting_SpriteHP_EnemyNames_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_EnemyNames_x, !Setting_SpriteHP_EnemyNames_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_EnemyNames_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_EnemyNames_x, !Setting_SpriteHP_EnemyNames_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
			
			!Setting_SpriteHP_DebugDisplayAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_Debug_XPos, !Setting_SpriteHP_Debug_YPos, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_DebugDisplayAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_Debug_XPos, !Setting_SpriteHP_Debug_YPos, !StatusBarPatchAddr_Prop, !StatusbarFormat)
		endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Get YXPCCCTT data
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_NumericalProp = GetLayer3YXPCCCTT(0, 0, 1, !Setting_SpriteHP_Numerical_PropPalette, !Setting_SpriteHP_Numerical_PropPage)
		!Setting_SpriteHP_GraphicalBarProp = GetLayer3YXPCCCTT(0, 0, 1, !Setting_SpriteHP_Bar_PropPalette, !Setting_SpriteHP_Bar_PropPage)
		!Setting_SpriteHP_EnemyNamesProp = GetLayer3YXPCCCTT(0, 0, 1, !Setting_SpriteHP_EnemyNames_PropPalette, !Setting_SpriteHP_EnemyNames_PropPage)
		!Setting_SpriteHP_DebugProp = GetLayer3YXPCCCTT(0, 0, 1, !Setting_SpriteHP_Debug_PropPalette, !Setting_SpriteHP_Debug_PropPage)
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Graphical bar values
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_GraphicalBar_LeftEndExists #= notequal(!Setting_SpriteHP_GraphicalBar_LeftPieces, 0)
		!Setting_SpriteHP_GraphicalBar_MiddleExists #= !Setting_SpriteHP_GraphicalBarMiddleLength*(notequal(!Setting_SpriteHP_GraphicalBar_MiddlePieces, 0))
		!Setting_SpriteHP_GraphicalBar_RightEndExists #= notequal(!Setting_SpriteHP_GraphicalBar_RightPieces, 0)
		!Setting_SpriteHP_GraphicalBar_TotalTiles #= !Setting_SpriteHP_GraphicalBar_LeftEndExists+!Setting_SpriteHP_GraphicalBar_MiddleExists+!Setting_SpriteHP_GraphicalBar_RightEndExists
		!Setting_SpriteHP_GraphicalBar_TotalPieces #= !Setting_SpriteHP_GraphicalBar_LeftPieces+(!Setting_SpriteHP_GraphicalBarMiddleLength*!Setting_SpriteHP_GraphicalBar_MiddlePieces)+!Setting_SpriteHP_GraphicalBar_RightPieces
		
		!Setting_SpriteHP_GraphicalBar_TotalTilesVariableLengthMax #= !Setting_SpriteHP_GraphicalBar_LeftEndExists+!Setting_SpriteHP_GraphicalBar_VariableMiddleLengthMax+!Setting_SpriteHP_GraphicalBar_RightEndExists
		
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Get leftmost tile of longest bar if extending left
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_GraphicalBarExtendLeftClear_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x-(!Setting_SpriteHP_GraphicalBar_TotalTilesVariableLengthMax-1), !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !RAM_0EF9)
		if !UsingCustomStatusBar
			!Setting_SpriteHP_GraphicalBarExtendLeftClear_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x-(!Setting_SpriteHP_GraphicalBar_TotalTilesVariableLengthMax-1), !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_GraphicalBarExtendLeftClear_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x-(!Setting_SpriteHP_GraphicalBar_TotalTilesVariableLengthMax-1), !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
		endif
		
		!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrTile = VanillaStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x, !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !RAM_0EF9)
		if !UsingCustomStatusBar
			!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrTile = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x, !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !StatusBarPatchAddr_Tile, !StatusbarFormat)
			!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrProp = PatchedStatusBarXYToAddress(!Setting_SpriteHP_GraphicalBarPos_ExtendLeft_x, !Setting_SpriteHP_GraphicalBarPos_ExtendLeft_y, !StatusBarPatchAddr_Prop, !StatusbarFormat)
		endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Maximum string length failsafe
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		!Setting_SpriteHP_MaxStringLength = !Setting_SpriteHP_MaxDigits
		if !Setting_SpriteHP_DisplayNumerical == 2
			!Setting_SpriteHP_MaxStringLength = (!Setting_SpriteHP_MaxDigits*2)+1 ;>2 numbers with N-digit at max, plus a slash character.
		endif
		
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Shared subroutines usage flags
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		if !Setting_SpriteHP_DisplayNumerical != 0
			!SharedSubUseFlag_NumberDisplayRoutines = 1
			if !Setting_SpriteHP_NumericalTextAlignment == 2
				!SharedSubUseFlag_RightAlignedNumbers = 1
			endif
			if or(equal(!Setting_SpriteHP_NumericalTextAlignment, 0), and(equal(!Setting_SpriteHP_DisplayNumerical, 1), equal(!Setting_SpriteHP_NumericalTextAlignment, 2)))
				!SharedSubUseFlag_RemoveLeadingZeroes16Bit = 1
			endif
			if or(equal(!Setting_SpriteHP_NumericalTextAlignment, 1), and(equal(!Setting_SpriteHP_NumericalTextAlignment, 2), equal(!Setting_SpriteHP_DisplayNumerical, 2)))
				!SharedSubUseFlag_SuppressLeadingZeros = 1
				!SharedSubUseFlag_WriteStringDigitsToHUD = 1
			endif
			
		endif
		if !Setting_SpriteHP_DisplayGraphicalBar
			!SharedSubUseFlag_UsingGraphicalBarRoutines = 1
		endif
		if !SharedSubUseFlag_UsingGraphicalBarRoutines
			if !Setting_SpriteHP_BarFillRoundDirection == 0
				!SharedSubUseFlag_GraphicalBarRoundHalfUp = 1
			elseif !Setting_SpriteHP_BarFillRoundDirection == 2
				!SharedSubUseFlag_GraphicalBarRoundUp = 1
			endif
			if and(notequal(!Setting_SpriteHP_GraphicalBar_VariableMiddleLength, 0), !Setting_SpriteHP_BarExtendLeft)
				!SharedSubUseFlag_UsingExtendingLeftBar = 1
			endif
			if !Setting_SpriteHP_LeftwardsBar
				!SharedSubUseFlag_UsingLeftwardsFillBar = 1
			else
				!SharedSubUseFlag_UsingRightwardsFillBar = 1
			endif
			if !Setting_SpriteHP_BarAnimation
				!SharedSubUseFlag_SpriteHPRemoveRecordEffect = 1
			endif
			if and(!Setting_SpriteHP_BarExtendLeft, !Setting_SpriteHP_GraphicalBar_VariableMiddleLength)
				!SharedSubUseFlag_BarExtendLeft = 1
			endif
			if !Setting_SpriteHP_TotalHPMode
				!SharedSubUseFlag_TotalHPModeIntro = 1
			endif
		endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Other
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;To display HP of sprites, a modification is required:
		; - It requires fireball + stomp jank fix.
		; - It needs to take a hit/damage counter and "invert" (via HP = DamageToKill-DamageSoFar) to get HP value.
		; - It requires making sure the moment the player deals stomp damage to bosses, to have the damage apply on that
		;   frame rather than a "delay" that is until the boss switches to the next state after "damage" state.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_ModifySprAndDisplayHPOfSMWSpr = and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_DisplayHPOfSMWSprites)
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Ambush display mode. In case you do not want to display total HP but wanted the ambush system.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			!Setting_ShowTotalHPOfAmbushIfTotalHPEnabled = and(equal(!Setting_SpriteHP_TotalHPMode, 2), !Setting_SpriteHP_VanillaSprite_OneShotSprites)
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Debug display
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		if !Setting_SpriteHP_DebugMode
			print "---------------------------------------------------------------------------------"
			print "\!Freeram_SpriteHP_SpriteHPData's Total bytes used: ", dec(!CurrentAddressToAssignDefine_SpriteHPData-!Freeram_SpriteHP_SpriteHPData)
			print "Range: $", hex(!Freeram_SpriteHP_SpriteHPData), "~$", hex(!CurrentAddressToAssignDefine_SpriteHPData-1)
			print "---------------------------------------------------------------------------------"
			print "\!Freeram_SpriteHP_SpriteHPData (Address Tracker format)"
			print "---------------------------------------------------------------------------------"
			print "$", hex(!Freeram_SpriteHP_MeterState), " 1 HP Meter state (\!Freeram_SpriteHP_MeterState)."
			print "$", hex(!Freeram_SpriteHP_CurrentHPLow), " ", dec(!sprite_slots), " Sprite current HP, low byte (\!Freeram_SpriteHP_CurrentHPLow)."
			print "$", hex(!Freeram_SpriteHP_MaxHPLow), " ", dec(!sprite_slots), " Sprite max HP, low byte (\!Freeram_SpriteHP_MaxHPLow)."
			if !Setting_SpriteHP_TwoByte
				print "$", hex(!Freeram_SpriteHP_CurrentHPHi), " ", dec(!sprite_slots), " Sprite current HP, high byte (\!Freeram_SpriteHP_CurrentHPHi)."
				print "$", hex(!Freeram_SpriteHP_MaxHPHi), " ", dec(!sprite_slots), " Sprite max HP, high byte (\!Freeram_SpriteHP_MaxHPHi)."
			endif
			if !Setting_SpriteHP_BarAnimation
				print "$", hex(!Freeram_SpriteHP_BarAnimationFill), " 1 Sprite graphical bar fill amount for animation (\!Freeram_SpriteHP_BarAnimationFill)."
				if !Setting_SpriteHP_BarChangeDelay
					print "$", hex(!Freeram_SpriteHP_BarAnimationTimer), " 1 Sprite graphical bar fill delay timer (\!Freeram_SpriteHP_BarAnimationTimer)."
				endif
			endif
			if !Setting_SpriteHP_TotalHPMode
				if !Setting_SpriteHP_TotalHPMode == 2
					print "$", hex(!Freeram_SpriteHP_TotalHPOfUnloadedSprites), dec(!sprite_slots), " Total HP of sprites that are unloaded (\!Freeram_SpriteHP_TotalHPOfUnloadedSprites)."
				endif
				print "$", hex(!Freeram_SpriteHP_TotalMaxHP), dec(!sprite_slots), " Total max HP of sprites (\!Freeram_SpriteHP_TotalMaxHP)."
			endif
			print "---------------------------------------------------------------------------------"
		endif
	
	!Setting_SpriteHP_TrueMaximumHPAndDamageValue = min((10**!Setting_SpriteHP_MaxDigits)-1, (2**(8*(1+!Setting_SpriteHP_TwoByte)))-1)
	