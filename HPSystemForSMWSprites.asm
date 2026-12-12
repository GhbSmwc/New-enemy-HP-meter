incsrc "Defines/SA1StuffDefines.asm"
incsrc "Defines/SharedSubroutineDefs.asm"
incsrc "Defines/EnemyHPMeterDefines.asm"
incsrc "Defines/GraphicalBarDefines.asm"

;This patch modifies vanilla SMW sprites to utilizes the HP system. What are modified are:
; - Chargin chucks (all variants) when taking stomp damage
; - Any sprite (vanilla or custom) that have the "takes 5 fireballs to kill" tweaker bit set
; - Big Boo Boss
; - Wendy, Lemmy, Ludwig, Morton, and Roy.
; - Rex.
;For all 1-shot enemies, this is enabled by having both !Setting_SpriteHP_VanillaSprite_OneShotSprites
;and !Setting_SpriteHP_DisplayHPOfSMWSprites set to 1.
;
;Other patches included is:
; - Vertical Spawn/Despawn Fix (version that is accepted 2020-06-24). Only applied if
;   !Setting_SpriteHP_RemoveOrApplyPatch and !Setting_SpriteHP_VanillaSprite_OneShotSprites set to 1.
;   it's part of the many hijacks that fixes a potential bug where if a sprite with its HP displayed
;   gets despawned and a new sprite spawn on the same slot at the same frame causes the HP to
;   transfer to that new sprite.
; - If !Setting_SpriteHP_ClassicFireball == 1, would include Alcaro's Classic Fireball patch (makes
;   sprites killed by fireball to no longer spawn a coin). Note that the version included here does
;   not X-flip the sprite unlike the original that was submitted around 2025-07-21.
;Hex edits included is:
; - If !Setting_SpriteHP_Koopas_ClassicBehavior == 1, applies a modification equivalent to ROM map
;   noting $0196C6/$01AA15.
; - If !Setting_SpriteHP_LavaSinkingFix == 1, applies a modification to prevent a vanilla bug in SMW
;   causing lava-sinking left-moving sprites to pass through walls.
;
;Note that patching the standalone patches and hex edits of above along with this ASM pack is not
;recommended due to hijack conflicts (often will crash or glitch).


;Note to self (at the time of writing this)
; - SA-1 notes:
; -- Assuming default settings, RAM $87 is a backup of the sprite number, $9E,x ($3200,x)
;    defined as "!sprite_num_cache". This is because it needs to remap the addresses used without
;    the code needing to be relocated (an 8-bit address is now 16-bit). See
;    "SA1-Pack-140/more_sprites/more_sprites.asm".
; -- A similar thing with RAM $B4, defined as "!sprite_num_pointer"

	!sprite_num_cache = $87
	!sprite_num_pointer = $B4

;Don't touch unless you know what you're doing
	;Determine size of the HP data for starting HP when spawned
		!DefaultHPTableSize = "db"
		if !Setting_SpriteHP_TwoByte
			!DefaultHPTableSize = "dw"
		endif
	;Part of the needed info for vertical offscreen despawn fix
		!EXLEVEL = 0
		if (((read1($0FF0B4)-'0')*100)+((read1($0FF0B4+2)-'0')*10)+(read1($0FF0B4+3)-'0')) > 253
			!EXLEVEL = 1
		endif
	;Determine if subroutine IsKoopaShellEmpty is used? Defaults to 0, gets set to 1 if used at least
	;once
		!IsSubroutineUsed_IsKoopaShellEmpty = 0


;Macros
	macro RemoveFreespaceCodeFromJMLJSL(Addr)
		;Addr is the address of the instruction byte itself.
		if or(equal(read1(<Addr>), $22), equal(read1(<Addr>), $5C)) ;If instruction is JSL/JML
			autoclean read3(<Addr>+1)
		endif
	endmacro
	macro ConvertDamageAmountToHP(DamageCountSpriteTableRAM, DamageAmountToDie)
		?HitCountToHP:
			if !Setting_SpriteHP_DisplayHPOfSMWSprites
				LDA.b #<DamageAmountToDie>                                      ;>The amount of damage that would kill the sprite
				STA !Freeram_SpriteHP_MaxHPLow,x                                ;>This also means its maximum health is this value.
				SEC                                                             ;\RemainingHP = DamageAmountToDie - DamageCount
				SBC <DamageCountSpriteTableRAM>,x                                  ;/
				BCS ?.NotMoreThanEnoughDamage                                   ;>Failsafe, if DamageCount is greater than DamageAmountToDie, remaining HP cannot go negative, so...
				?.MoreThanEnough
					LDA #$00                                                ;>...Set it to 0.
				?.NotMoreThanEnoughDamage
					STA !Freeram_SpriteHP_CurrentHPLow,x                    ;>otherwise just write the non-negative difference as HP.
					if !Setting_SpriteHP_TwoByte
						LDA #$00                                            ;\Rid high bytes.
						STA !Freeram_SpriteHP_CurrentHPHi,x                 ;|(So far, there is never a sprite that stores a 16-bit damage counter)
						STA !Freeram_SpriteHP_MaxHPHi,x                     ;/
					endif
			endif
	endmacro
	macro DealFixedDamage(DamageAmount)
			if <DamageAmount> != 0
				LDA.b #<DamageAmount>
				STA $00
				if !Setting_SpriteHP_TwoByte
					LDA.b #<DamageAmount>>>8
					STA $01
				endif
			else
				STZ $00
				if !Setting_SpriteHP_TwoByte
					STZ $01
				endif
			endif
			if !Setting_SpriteHP_DisplayHPOfSMWSprites
				JSL !SharedSub_SpriteHPDamage ;>Damage + display HP
			else
				JSL !SharedSub_SpriteHPDamageNoAutoSwitchMeter ;>Damage but don't switch to display its HP (silent damage). Note that this can be used for total HP with proper animations.
			endif
	endmacro
	macro IncreaseDamageCounter(DamageCountSpriteTableRAM, DamageAmount, DamageAmountToDie)
		;This handles much of SMW's damage counter-based HP.
		?Damage:
		%DealFixedDamage(<DamageAmount>)
		LDA <DamageCountSpriteTableRAM>,x
		CLC
		ADC.b #<DamageAmount>			;
		BCS ?.Overflow				;>If exceeding 255...
		CMP.b #<DamageAmountToDie>
		BCC ?.BelowDeathThreshold		;>...Or if exceeding the minimum damage amount to kill, then cap the damage counter
		
		?.Overflow
			LDA.b #<DamageAmountToDie>
		?.BelowDeathThreshold
			STA <DamageCountSpriteTableRAM>,x
	endmacro
	
	macro IntroFill(IntroStateSpriteTableRAM)
		?HandleIntro:
			;This is a code intended to run for sprites that lack an init (code runs for 1-frame when sprite spawns)
			;effectively giving it an init code but solely for bar intro-fill.
			if !Setting_SpriteHP_DisplayHPOfSMWSprites
				if !Setting_SpriteHP_BarAnimation
					LDA <IntroStateSpriteTableRAM>,x
					BNE ?.IntroDone
					INC <IntroStateSpriteTableRAM>,x
					TXA
					CLC
					ADC.b #!sprite_slots
					STA !Freeram_SpriteHP_MeterState
					LDA #$00
					STA !Freeram_SpriteHP_BarAnimationFill
					if !Setting_SpriteHP_BarChangeDelay
						STA !Freeram_SpriteHP_BarAnimationTimer
					endif
					?.IntroDone
				else
					LDA <IntroStateSpriteTableRAM>,x
					BNE ?.IntroDone
					INC <IntroStateSpriteTableRAM>,x
					TXA
					STA !Freeram_SpriteHP_MeterState
					?.IntroDone
				endif
			endif
	endmacro
	macro HijacksForFallingOffScrn(Addr_Hijack, Label_ToFreespace, String_IndexToUse)
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org <Addr_Hijack>
			autoclean JSL <Label_ToFreespace>
			NOP
		else
			%RemoveFreespaceCodeFromJMLJSL(<Addr_Hijack>)
			org <Addr_Hijack>
			LDA.b #$02
			STA !14C8,<String_IndexToUse>
		endif
	endmacro
	macro SubOffScreenHijacks(Addr_Hijack, Label_ToFreespace, Addr_BranchToKillSpr)
		;This macro hijacks a 4-byte area related to sub-offscreen, to execute
		;JSL SharedSub_HideHPMeterIfSpriteDespawns to prevent HP meter transfer
		;bug when a sprite goes off-screen, despawns, new sprite spawns on same
		;slot as the despawned sprite at the same frame.
		;	LDA $14C8,x					;Addr+$00 ;\Hijacked
		;	CMP.b #$08					;Addr+$03 ;/
		;	BCC OffScrKillSprite		;Addr+$05 ;
		;	LDY.w $161A,X				;Addr+$07 ;\This is skipped
		;	CPY.b #$FF					;Addr+$0A ;|
		;	BEQ OffScrKillSprite		;Addr+$0C ;|
		;	LDA.b #$00					;Addr+$0E ;|\Hijacked by pixi on LoROM and !Disable255SpritesPerLevel == 0.
		;	STA.w $1938,Y				;Addr+$10 ;|/
		;OffScrKillSprite:				;-------- ;|
		;	STZ.w $14C8,X				;Addr+$13 ;/
		;ReturnXXXXXX:					;
		;	RTS							;Addr+$13 ;>Will execute this after this hijack code finishes.
		?SubOffScreenXBnkX:
			if !Setting_SpriteHP_RemoveOrApplyPatch
				org <Addr_Hijack>
				autoclean JML <Label_ToFreespace>
			else
				%RemoveFreespaceCodeFromJMLJSL(<Addr_Hijack>)
				org <Addr_Hijack>
				LDA !14C8,x
				CMP #$08
			endif
	endmacro
	macro JSLRTS(JumpTo, RTLOfSameBank)
		;This allows calling subroutines ending with an RTS from a different bank
		;without crashing the game.
		;JumpTo = Address to call subroutine
		;RTLOfSameBank = Address of an RTL in the same bank as the call subroutine.
		PHK				;\Set up a 24-bit return address to make an RTL jump
		PEA.w ?ReturnAddr-1		;/to where "?ReturnAddr"
		PEA.w (<RTLOfSameBank>)-1		;>Set up a 16-bit return address to make RTS jump to an RTL
		JML <JumpTo>
		
		?ReturnAddr:
	endmacro
	
	macro VanillaSubOffScrnFreespaceCode(ToFreespaceCode, JMLAddressToReturn)
		<ToFreespaceCode>:
			JSR SubOffScrnHandleHPMeter
			JML <JMLAddressToReturn>|!bank
	endmacro
	
	macro YoshiSwallowDeleteSprites(HijackAddr)
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org <HijackAddr>
			autoclean JSL YoshiEatsSprite
			NOP
		else
			%RemoveFreespaceCodeFromJMLJSL(<HijackAddr>)
			org <HijackAddr>
			LDA #$00
			STA !14C8,y
		endif
	endmacro
;Hijacks
	;Chucks
		;Code that runs every frame. Ensures the HP values in the new sprite RAM is in sync (for display).
		;If !Setting_SpriteHP_VanillaSprite_OneShotSprites == 0, then let modified common vanilla death routines handle it instead.
			if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck), equal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
				org $02C1F8
				autoclean JML CharginChuckHitCountToHP		;>Had to be JML instead JSL because you cannot PHA : RTL [...] PLA.
			else
				%RemoveFreespaceCodeFromJMLJSL($02C1F8)
				org $02C1F8
				LDA.W !187B,X					;\Then restore the original, overwritten code.
				PHA						;/
			endif
		;Taking a hit from a stomp attack. This is also part of the Chuck's HP jank fix (note that this runs if the chuck is hit while not stunned).
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
				org $02C7E8
				if !Setting_SpriteHP_Modify5FireballsSystem == 0
					autoclean JSL StompCharginChuck
				else
					autoclean JML StompCharginChuck
				endif
				NOP #2
			else
				%RemoveFreespaceCodeFromJMLJSL($02C7E8)
				org $02C7E8
				INC.W !1528,X
				LDA.W !1528,X
			endif
		;If player jumps on a chuck while stunned, then just switch the HP meter without damage.
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Chuck)
				org $02C7E2
				autoclean JSL ShowHPOnJumpingOnStunnedChucks
			else
				%RemoveFreespaceCodeFromJMLJSL($02C7E2)
				org $02C7E2
				LDA !C2,x
				CMP #$03
			endif
		;Modify hit count to kill to be the minimum amount of damage to kill (stomping)
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
				org $02C7EF
				db !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount		;>Amount of total damage to kill for chucks
			else
				org $02C7EF
				db 3
			endif
		;Failsafe to prevent a potential bug where a chuck dies and a new sprite spawn on the same slot the dying/despawning chuck
		;is on causes the HP meter to be transfered over.
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
				org $02C20C
				autoclean JSL PreventHPDisplayTransferChuck
				nop
			else
				%RemoveFreespaceCodeFromJMLJSL($02C20C)
				org $02C20C
				LDA #$28					;\Restore overwritten code
				STA.W !163E,X					;/
			endif
	;Fireball hitcount hijacks. This modifies the 5 fireballs to kill (when tweaker RAM $190F's bit 3; %0000X000 is set)
	;to use a damage count system. Chucks are the only sprites that have the tweaker bit being used for the 5 fireballs
	;system, bosses that (silently) takes damage from fireballs handles these in their sprite code, unlike how chucks
	;take damage from fireballs. This also part of the Chuck's HP jank fix.
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
			org $02A0FC
			if !Setting_SpriteHP_Modify5FireballsSystem == 0
				autoclean JSL FireballEffect
			else
				autoclean JML FireballEffect
			endif
			NOP #2
		else
			%RemoveFreespaceCodeFromJMLJSL($02A0FC)
			org $02A0FC
			INC.W !1528,X
			LDA.W !1528,X
		endif
		
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
			org $02A103
			db !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ;>This modifies the Fireball hit counter to be the minimum amount of damage to kill
		else
			org $02A103
			db 5
		endif
	;Fireball hits enemy and is immune (fireball dissapates). Makes HP meter displays for enemies that don't take damage from fireballs (fireball merely dissapates on contact with immuned enemies)
		if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org $02A0EE
			autoclean JML ShowHPOnFireImmune
		else
			%RemoveFreespaceCodeFromJMLJSL($02A0EE)
			org $02A0EE
			LDA !166E,x
			AND.b #%00010000
		endif
	;Cape spin hits enemy and is immune. Like above, merely shows HP meter and deals no damage.
	;Note that there are some exemptions:
	; - Sprites with 0/0 HP
	; - Sprites with tweaker $167A's bit 1 (%000000*0) being set (skip interaction with most things).
	;Because of this, a collision check MUST be performed despite having immunity, thus requiring
	;re-arranging the code.
		if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org $0293BE
			autoclean JML ShowHPOnCapeImmune
		else
			%RemoveFreespaceCodeFromJMLJSL($0293BE)
			org $0293BE
			LDA !166E,x
			AND.b #%00100000
		endif
	;Fireball turns enemy into coin. In normal cases, the meter should disappear since it is no longer an enemy.
	;However if any of the following are true:
	; - For total HP mode, we need to make sure that the bar damage animation plays out properly (the damage
	;   shown should not immidiately shrink to current HP).
	; - If Classic fireball (included in this patch) is enabled, the HP meter must show up as it falls down the
	;   screen (without classic fireball, SMW would spawn a coin (actually the enemy *transforms* into a coin),
	;   which is a blacklisted sprite that shouldn't have an HP meter).
	;
	;...would apply the hijack.
		!Setting_SpriteHP_ModifyFireballKill = or(and(and(!Setting_SpriteHP_BarAnimation, !Setting_SpriteHP_BarChangeDelay), !Setting_SpriteHP_TotalHPMode), !Setting_SpriteHP_ClassicFireball)
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_ModifyFireballKill)
			org $02A129
			autoclean JML TotalHPFireballTurnEnemyIntoCoin
		else
			%RemoveFreespaceCodeFromJMLJSL($02A129)
			org $02A129
			LDA #$21
			if !sa1
				STA (!sprite_num_pointer)
			else
				STA $9E,x
			endif
		endif
	;Rex to display HP
		;This code runs every frame, for this reason: when rex gets insta-killed by, fireballs, quake, etc.
		;This is similar to Chucks' $02C1F8 hijack.
			if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex), equal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
				org $03951A
				autoclean JSL RexStateToHP
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($03951A)
				org $03951A
				LDA !14C8,x
				CMP #$08
			endif
		;Handle rex getting stomped
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex)
				org $0395B3
				RexStompHijack:
					if !Setting_SpriteHP_VanillaSprite_Rex == 1
						autoclean JSL StompRex
						CMP.b #!Setting_SpriteHP_VanillaSprite_Rex_HPAmount
						BCC .SmushRex		;>NOTE: I changed from a BNE to a BCC, in case if it accumulated more damage beyond the threshold.
						
						org $0395C1		;Instead of <BranchOpcode> $XX, I can do <BranchOpcode> <Label> followed by org $xxxxxx : Label 
						.SmushRex
					else
						autoclean JML StompRex
					endif
			else
				%RemoveFreespaceCodeFromJMLJSL($0395B3)
				org $0395B3
				RexStompRestore:
					INC !C2,x
					LDA !C2,x
					CMP #$02
					BNE .SmushRex
					
					org $0395C1		;Instead of <BranchOpcode> $XX, I can do <BranchOpcode> <Label> followed by org $xxxxxx : Label 
					.SmushRex
			endif
	;Modify spinjump kills to display HP when spinjump/yoshi stomp killed (Rex, for example, can be non-fatally damaged, or insta-killed)
		;Most sprites (within general mario-interact-sprites routine - JSR $01A83B)
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01A935
				autoclean JSL DeathAnimationSpinJumpKill
				NOP #3
			else
				%RemoveFreespaceCodeFromJMLJSL($01A935)
				org $01A935
				JSR.w $019ACB
				JSL $07FC3B|!bank
			endif
		;Jump/Spinjumping/riding yoshi on enemy to switch HP meter (and no damage/kill)
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01A8D8
				autoclean JSL ShowHPOnJumpOrSpinjump
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($01A8D8)
				org $01A8D8
				LDA #$02
				STA $1DF9|!addr
			endif
		;Rex (runs its own spinjump death code, evident in the disassembly and the fact the player is launched upwards from a spinjump,
		;similar with dry bones and bony beetle).
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex)
				org $0395EC
				autoclean JSL DeathAnimationSpinJumpKillRex
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($0395EC)
				org $0395EC
				LDA #$08
				STA $1DF9|!addr
			endif
	;Modify the way how enemies are killed via flattening animation (shell-less koopas, Dino Torch, etc.).
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org $01A9D3
			autoclean JSL DeathAnimationSmush
			NOP
		else
			%RemoveFreespaceCodeFromJMLJSL($01A9D3)
			org $01A9D3
			LDA #$03
			STA !14C8,x
		endif
	;Show HP meter when enemies merely get stunned when jumped on (Goomba, Bob-omb, Buzzy Beetle, and Mecha Koopa).
	;Again, this is mario-interact-sprites routine. EDIT: This also triggers when kicking carried sprites.
	;This also handles koopas being forced out their shells when stomped.
		if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			org $01AA14
			autoclean JSL StunnedKoopaShowHP
		else
			%RemoveFreespaceCodeFromJMLJSL($01AA14)
			org $01AA14
			if !Setting_SpriteHP_Koopas_ClassicBehavior != 0
				LDA #$FF
			else
				LDA #$02
			endif
			if !sa1 == 0
				LDY $9E,x
			else
				LDY !sprite_num_cache
			endif
		endif
	;Sprites eaten by Yoshi (both baby and adult)
		;Hijack:
		; Addr+0  LDA #$00
		; Addr+2  STA $14C8,y
		%YoshiSwallowDeleteSprites($01A28B) ;>Baby yoshi eats a sprite while his mouth is empty
		%YoshiSwallowDeleteSprites($01F1B5) ;>When adult yoshi swallows a sprite
		%YoshiSwallowDeleteSprites($01F373) ;>Same as above but when yoshi eats a sprite that doesn't stay in its mouth
		%YoshiSwallowDeleteSprites($03C032) ;>Baby yoshi double-eat handler (eating a 2nd sprite while his mouth is full).
	;Optional feature if user wished to have stunned koopas not leave their stunned shells (hit by cape spins, bounce
	;blocks, and quakes, then some times later, pop out of their shells)
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_Koopas_ClassicBehavior)
			org $0196C5
			BNE $04
		else
			org $0196C5
			BNE $1A
		endif
	;Some other misc fixes and additions
		;Fix lava-sinking sprites from phasing through walls leftward
			LavaPassThroughWallsFix:
				if !Setting_SpriteHP_LavaSinkingFix
					org $019A92
					BRA .InteractWithObjects
					
					org $019A96
					.InteractWithObjects
				else
					org $019A92
					BRA .CODE_019A9D
					
					org $019A9D
					.CODE_019A9D
				endif
	;Shell and shell-less koopa HP meter switcher. A normal koopa and an empty shell are the same sprite (but with a different state).
	;A shell-less koopa being seperated from their shell is a seperate sprite spawned in the level. When a shell-less koopa enters an empty shell,
	;the shell-less just get deleted.
		;When koopas exit their shells, switch the HP meter to them and not the koopa/shell (now an empty shell) itself
			if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, equal(!Setting_SpriteHP_Koopas_ClassicBehavior, 0)), notequal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
				org $0196F6
				autoclean JSL TransferHPFromKoopaToShelllessKoopa
				NOP
			else
				if notequal(read3(($0196F6|!bank)+1), ($07F7D2|!bank)) ;>We're hijacking a JSL, thus just checking the opcode byte to know it's hijacked is not possible, we check the address instead.
					%RemoveFreespaceCodeFromJMLJSL($0196F6)
				endif
				org $0196F6
				JSL $07F7D2|!bank
				LDX $15E9|!addr
			endif
		;When shell-less koopas enter their shells, switch the HP meter to the koopa/shell.
		;Note that this hijack will apply ignoring !Setting_SpriteHP_Koopas_ClassicBehavior because a user could place shell-less koopas and empty
		;shells directly in the level and in gameplay, could enter empty shells.
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $018AC9
				autoclean JSL TransferHPFromShelllessKoopaToKoopa
				NOP #2
			else
				%RemoveFreespaceCodeFromJMLJSL($018AC9)
				org $018AC9
				JSR.w $01AC80
				LDY !1594,x
			endif
	;Vertical despawn fixes (again, if something deletes a sprite via zeroing $14C8,x not using JSL !SharedSub_HideHPMeterIfSpriteDespawns
	;can cause HP meter transfer if a new sprite spawns on the same slot as the deleted sprite at the same frame). However, because this
	;is itself techinically a glitch, it simply makes it rely on the suboffscreen (now hijacked) and level boundaries instead, along with
	;JSL !SharedSub_HideHPMeterIfSpriteDespawns being used.
		;Magikoopa
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01BCD3
				autoclean JSL DeleteIfBelowLvl
				RTS
			else
				%RemoveFreespaceCodeFromJMLJSL($01BCD3)
				org $01BCD3
				LDA !D8,x
				SEC
				SBC $1C
			endif
		;Bullet Bill
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				BulletBillVertOffScrnHijack:
					org $019017
					autoclean JSL DeleteIfBelowLvl
					BRA .CODE_019023
					
					org $019023
					.CODE_019023
			else
				%RemoveFreespaceCodeFromJMLJSL($019017)
				org $019017
				LDA !D8,x
				SEC
				SBC $1C
				CMP #$F0
			endif
		;Wall-following sprites (spike tops)
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				WallFollower:
					org $02BDA7
					autoclean JSL DeleteIfBelowLvl
					BRA .CODE_02BDB3
					
					org $02BDB3
					.CODE_02BDB3
			else
				%RemoveFreespaceCodeFromJMLJSL($02BDA7)
				org $02BDA7
				LDA !D8,x
				SEC
				SBC $1C
				CMP #$E0
			endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;When sprites are killed falling down screen (pretty much 99% of the insta-kills, even to enemies with
	;HP like Rex and Chargin' chucks)
	; - kicked/carried sprites hit a 1-shottable enemy
	; - Stomped (e.g. Monty Mole) and falling down the screen
	; - Stunned sprites kicked automatically by player (stunned koopas (except blue) and fish)
	; - Killed via sliding down a slope or via star power
	;
	;The following hijacks a 5-byte area being:
	;  Addr+0  LDA.b #$02
	;  Addr+2  STA $14C8,x (or STA $14C8,y)
	;To be replaced with at that location:
	;  Addr+0  JSL PatchCode
	;  Addr+4  NOP
	;
	;NOTES:
	; - If your custom sprites uses a vanilla death routine and you don't want a health meter
	;   for those sprites, see "ZeroOutHPOfOneShotSprites:" (without quotes and including the colon)
	;   on this ASM file, and find the custom sprite number, and have its HP set to 0.
	; - Reznor is not included here and is handled differently because trying to hijack at $039ACC
	;   results in a full HP meter due to a call to clear and load sprite tables at $039AEE aftwards.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		%HijacksForFallingOffScrn($01A5E3, ShowHPForFallingOffScrnYregister, y) ;>Sprite to sprite collision - Throwned sprites into a normal-status sprite (Sprite B kills A).
		%HijacksForFallingOffScrn($01A66B, ShowHPForFallingOffScrn, x) ;>Sprite to sprite collision - Throwned sprites into a normal-status sprite (Sprite A kills B)
		%HijacksForFallingOffScrn($01A68F, ShowHPForFallingOffScrn, x) ;>Sprite to sprite collision - Carried sprites, both throwned sprites, or Sprite A is a goomba
		%HijacksForFallingOffScrn($01A6AC, ShowHPForFallingOffScrnYregister, y) ;>Misc version of $01A68F
		%HijacksForFallingOffScrn($01A86B, ShowHPForFallingOffScrn, x) ;>Kill routine for star power/sliding
		%HijacksForFallingOffScrn($01A9E9, ShowHPForFallingOffScrn, x) ;>Default death when killed by stomping (no sqush animation)
		%HijacksForFallingOffScrn($01B140, ShowHPForFallingOffScrn, x) ;>Death by touching stunned shell-less koopas (not the blue one) or out-of-water fish
		%HijacksForFallingOffScrn($028168, ShowHPForFallingOffScrnYregister, y) ;>Display HP for sprites blown up by bob-omb explosions
		%HijacksForFallingOffScrn($02945B, ShowHPForFallingOffScrnCapeSpinQuakeNetPunch, x) ;>From quake effects (the ones that would flip koopas), including bounce blocks.
		%HijacksForFallingOffScrn($02C7B3, ShowHPForFallingOffScrn, x) ;>Chargin' chuck's death by star
		%HijacksForFallingOffScrn($02F29D, ShowHPForFallingOffScrn, x) ;>Wiggler death by star
		%HijacksForFallingOffScrn($0395F2, ShowHPForFallingOffScrn, x) ;>Rex's death by star
		%HijacksForFallingOffScrn($02DBFD, ShowHPForFallingOffScrnYregister, y) ;>When Amazing Hammer bro is being hit by a bonked platform
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Hijack the clear-sprite tables routine (when sprite spawns) to default sprites with a
	;certain amount of HP (most of them to have 1/1 HP). This is needed so that sprites not
	;have 0 HP and not be a zombie-like state (makes the HUD actually say the sprite
	;previously have full HP).
	;
	;Note to self:
	; - $07F722-$07F78A (105 bytes): The entire routine that clears sprite tables:
	; -- $07F779-$07F77E (6 bytes): Hijacked by this patch so all other sprites will have default HP.
	; -- $07F77F-$07F784 (6 bytes): Hijacked by "Takes 5 fireballs to kill" Work-around Patch.
	; -- $07F785-$07F78A (5 bytes): Hijacked by Pixi.
	; - This entire routine runs AFTER its sprite numbers ($9E/$7FAB9E) have been set, and before its
	;   init code runs. Thus I can set HP values differently based on sprite number, as well as the
	;   sprite's init to set HP to override this.
	;Other note:
	; - If hijacking within $07F722-$07F78A, make sure you preserve the carry flag via PHP...PLP.
	;   This is because the sprite spawning routine by various ASM tools uses the $07F722 routine
	;   then later checks the carry flag to determine if the sprite is vanilla or custom.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		if !Setting_SpriteHP_RemoveOrApplyPatch
			org $07F779
			autoclean JSL DefaultHPOnSpawn
			NOP #2
		else
			%RemoveFreespaceCodeFromJMLJSL($07F779)
			org $07F779
			STZ.w !160E,x
			STZ.w !1594,x
		endif
	;When sprite changes into another sprite (become a different sprite number) when jumped on
	;e.g. Winged enemies and Dino Rhino.
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01A99B
				autoclean JSL TransformWhenStomped
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($01A99B)
				org $01A99B
				if !sa1 == 0
					STA $9E,x
				else
					STA.b (!sprite_num_pointer)
				endif
				LDA !15F6,x
			endif
		;Super Koopa (sprite $73). One with feather (flashing cape), becomes a shell-less blue koopa when jumped, thus
		;having 2 HP, the other dies instantly (1 HP). RAM $1534 is 0 for no feather (1HP), otherwise 1 (2 HP)
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $018531
				autoclean JSL FeatherSuperKoopaInit
			else
				%RemoveFreespaceCodeFromJMLJSL($018531)
				org $018531
				LDA !E4,x
				AND.b #$10
			endif
		;Parachute enemies. NOTE: Unlike the Dino Rhino and winged enemies, which is treated as a 2HP enemy
		;based on it turning into a dino torch or equivalent varients, Parachute enemies however is treated
		;as 1HP and taking no damage when becomming an equivalent enemy. This is because they automatically
		;turn into the equivalent enemy when touching the ground (if parachute counts as 1 extra HP, they'd
		;appear to take 1 damage when landing).
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01A98E
				autoclean JSL ParachuteEnemies
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($01A98E)
				org $01A98E
				LDA.b #$80
				STA !1540,x
			endif
	;Enemies that don't get killed at all by stomps, but get changes state. The meter will just simply display
	;without damage
		;Wigglers
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $02F26B
				autoclean JSL StompWigglerShowHP
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($02F26B)
				org $02F26B
				LDA #$03
				STA $1DF9|!addr
			endif
		;Dry bones and Bony Beetle. NOTE: Due to an oversight, they process offscreen when they are in their
		;crumbled state, causing the HP meter to continue to display even far offscreen.
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				org $01E5FE
				autoclean JSL StompDryBonesBonyBeetle
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($01E5FE)
				org $01E5FE
				LDA #$FF
				STA !1540,x
			endif
	;Pokey. Notes:
	; - We actually need to check how many segments the Pokey has, because there is a glitch that
	;   if you throw a sprite into the top-most part of Pokey, it will spawn a Pokey Head but not actually remove
	;   that segment.
	; - When the last segment (head) is killed, the meter disappears immidiately because the sprite is programmed
	;   to always spawn a segment when hit, including its head. When viewing frame-by-frame when the last segment
	;   (head) is killed the main pokey sprite disappears ($14C8,x == $00) for 1 frame before spawning a segment
	;   sprite.
			PokeyInitHijack:
				if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Pokey)
					org $018554
					autoclean JML PokeyInitHP
				else
					%RemoveFreespaceCodeFromJMLJSL($018554)
					org $018554
					STA !C2,x
					BRA .FaceMario
					
					org $01857C
					.FaceMario
				endif
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Pokey)
				org $02B80D
				autoclean JSL PokeyLostSegment
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($02B80D)
				org $02B80D
				LDA.w $02B829,y
				STA $0D
			endif
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundNumber)
			org $02B7DB
			autoclean JSL PokeyThrownSprSfx
		else
			%RemoveFreespaceCodeFromJMLJSL($02B7DB)
			org $02B7DB
			LDA.w !D8,y
			SEC
		endif
	;Failsafe measures to prevent a potential glitch where the HP meter transfers if a sprite the meter is on becomes a
	;free slot ($14C8,x == $00), then a newly spawned sprite spawns on the same sprite slot, at the same frame when
	;smushed.
		SmushedHijack:
			if !Setting_SpriteHP_RemoveOrApplyPatch
				org $019AEB
				autoclean JML SpriteSmushedDespawn
			else
				%RemoveFreespaceCodeFromJMLJSL($019AEB)
				org $019AEB
				BNE .ShowSmushedGfx
				STZ !14C8,x
				
				org $019AF1
				.ShowSmushedGfx
			endif
	;Sprite sinking in lava
		if !Setting_SpriteHP_RemoveOrApplyPatch
			org $019330
			autoclean JSL ZeroHPForLava
			NOP
		else
			%RemoveFreespaceCodeFromJMLJSL($019330)
			org $019330
			LDA #$05
			STA !14C8,x
		endif
	;Suboffscreen hijacks (prevent HP meter transfer if a sprite despawns and a new sprite spawns on the same slot
	;on the same frame). Like I said, anytime a $14C8,x is set to 0, you almost always need to run
	;JSL !SharedSub_HideHPMeterIfSpriteDespawns.
		;Because STZ.w $14C8,X happens in less than 4 bytes before RTS, I have to hijack
		;an address before that, which looks ugly. Following disassembly shows what's
		;hijacked:
		;	LDA $14C8,x					;$01AC8E	|\
		;	CMP.b #$08					;$01AC91	||
		;	BCC OffScrKillSprite		;$01AC93	||
		;	LDY.w $161A,X				;$01AC95	||
		;	CPY.b #$FF					;$01AC98	|| Erase the sprite.
		;	BEQ OffScrKillSprite		;$01AC9A	||  If it wasn't killed, set it to respawn.
		;	LDA.b #$00					;$01AC9C	||\Hijacked by pixi on LoROM and !Disable255SpritesPerLevel == 0.
		;	STA.w $1938,Y				;$01AC9E	||/
		;OffScrKillSprite:				;			||
		;	STZ.w $14C8,X				;$01ACA1	|/
		;Return01ACA4:					;			|
		;	RTS							;$01ACA4	|
		;^Note that this subroutine is also used to delete sprites once their falling-off-screen animation ends,
		; when it falls below the level (runs $018127 -> $019AA2 -> $019ADD -> $01AC3E -> $01ACA1).
		%SubOffScreenHijacks($01AC8E, SubOffscreenXBnk1PreventHPMeterTransfer, $01ACA1)
		
		;Similar code as above. I can move the restore code to a subroutine here.
		;	LDA.w $14C8,X				;$02D07A	|\ 
		;	CMP.b #$08					;$02D07D	||
		;	BCC OffScrKillSprBnk2		;$02D07F	||
		;	LDY.w $161A,X				;$02D081	||
		;	CPY.b #$FF					;$02D084	|| Erase the sprite.
		;	BEQ OffScrKillSprBnk2		;$02D086	||  If it wasn't killed, set it to respawn.
		;	LDA.b #$00					;$02D088	||\Hijacked by pixi on LoROM and !Disable255SpritesPerLevel == 0.
		;	STA.w $1938,Y				;$02D08A	||/
		;OffScrKillSprBnk2:				;			||
		;	STZ.w $14C8,X				;$02D08D	|/
		;Return02D090:					;			|
		;	RTS							;$02D090	|
		%SubOffScreenHijacks($02D07A, SubOffscreenXBnk2PreventHPMeterTransfer, $02D08D)
		;Same.
		;	LDA.w $14C8,X				;$03B8AC	|
		;	CMP.b #$08					;$03B8AF	|
		;	BCC OffScrKillSprBnk3		;$03B8B1	|
		;	LDY.w $161A,X				;$03B8B3	|
		;	CPY.b #$FF					;$03B8B6	|
		;	BEQ OffScrKillSprBnk3		;$03B8B8	|
		;	LDA.b #$00					;$03B8BA	|\Hijacked by pixi on LoROM and !Disable255SpritesPerLevel == 0.
		;	STA.w $1938,Y				;$03B8BC	|/
		;OffScrKillSprBnk3:				;			|
		;	STZ.w $14C8,X				;$03B8BF	|
		;Return03B8C2:					;			|
		;	RTS							;$03B8C2	|
		%SubOffScreenHijacks($03B8AC, SubOffscreenXBnk3PreventHPMeterTransfer, $03B8BF)
	;Bosses below (only applies to bosses with a HP system, and not bowser).
	;Codes that run every frame here, such as taking the hit counter and converting it to HP, also runs (optionally) the intro-fill
		;Reznor. Note that when killed, it calls the "InitSpriteTables" subroutine from $039AEE.
		;Thus resulting in the meter jumping to 0 back to 1. I had to hijack at or after $039AF2 to force it to be zero
			ReznorHijack:
				if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
					org $039872
					autoclean JML ReznorIntroFill
				else
					%RemoveFreespaceCodeFromJMLJSL($039872)
					org $039872
					CPX #$07
					BNE .NotBaseSprite
					
					org $03987E
					.NotBaseSprite
				endif
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $0398E1
				autoclean JSL ReznorDefeatedClearHPMeter
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($0398E1)
				org $0398E1
				LDA #$FF
				STA $1493|!addr
			endif
			if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses), !Setting_SpriteHP_TotalHPMode)
				org $039ABB
				autoclean JSL ReznorDeadTotalHPUpdate
				NOP
			else
				%RemoveFreespaceCodeFromJMLJSL($039ABB)
				org $039ABB
				LDA #$03
				STA $1DF9|!addr
			endif
			;Note to self: When a Reznor is killed falling down the screen, they're not actually killed, but just spawn a copy of itself
			;in a falling down the screen state. The original sprite simply just stop drawing its "standing on the platform" sprite.
			;this is so that the platforms themselves don't get erased. This is hijacked at an address after initializing its sprite table
			;to ensure it is spawned with 0HP (else the meter would just fill up).
			if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses), equal(!Setting_SpriteHP_TotalHPMode, 0))
				org $039AF2
				autoclean JSL ReznorDeadTransferHPToDying
			else
				%RemoveFreespaceCodeFromJMLJSL($039AF2)
				org $039AF2
				LDA #$C0
				STA !AA,x
			endif
		;Big boo boss
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $038233				;\When Big boo boss takes damage from
				autoclean JSL DamageBigBooBoss		;|a thrown sprite.
				NOP #1					;|
			else
				%RemoveFreespaceCodeFromJMLJSL($038233)
				org $038233				;|
				LDA #$28				;|
				STA $1DFC|!addr				;/
			endif
			org $03819B										;\Big Boo's hit counter actually increments
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)		;|when switching from "hurt" state, not the instant the
				NOP #3										;|boo gits hit.
			else											;|
				INC.W !1534,X									;|
			endif											;/
		
			org $0381A2										;\Amount of hits to defeat big boo.
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				db !Setting_SpriteHP_VanillaSprite_BigBooBoss_HPAmount
			else
				db 3
			endif
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $0380A2				;\Big boo's "HP" is actually a hit counter
				autoclean JML BigBooBossHitCountToHP	;|that increments (starts at 0) every hit.
			else
				%RemoveFreespaceCodeFromJMLJSL($0380A2)
				org $0380A2				;|This hijacks converts the value to HP,
				CMP #$08				;|and makes it display its health.
				BNE $2E					;/
			endif
		;Lemmy and Wendy
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $03CECB
				autoclean JSL DamageWendyLemmy
				NOP #1
			else
				%RemoveFreespaceCodeFromJMLJSL($03CECB)
				org $03CECB
				LDA #$28
				STA $1DFC|!addr
			endif
		
			org $03CE13
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				NOP #3					;>Remove delay damage (HP value only decreases when going back into pipe after entering)
			else
				INC.W !1534,X
			endif
			
			org $03CE1A
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				db !Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount			;>Wendy/Lemmy's HP.
			else
				db $03
			endif
			
			org $03CED4
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				db !Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount			;>Number of hits (no longer -1) to make sprites vanish
			else
				db $02
			endif
		
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $03CC14
				autoclean JSL WendyLemmyHitCountToHP
				NOP #2
			else
				%RemoveFreespaceCodeFromJMLJSL($03CC14)
				org $03CC14
				JSR.W $03D484
				LDA !14C8,X
			endif
		;Ludwig, Morton, and Roy
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01D3F3
				autoclean JSL FireballDamageLudwigMortonRoy	;>Fireball damage
				NOP #4 ;>This prevents incrementing hit counter past its maximum to prevent displaying negative HP
			else
				%RemoveFreespaceCodeFromJMLJSL($01D3F3)
				org $01D3F3
				LDA #$01
				STA $1DF9|!addr
				INC.W !1626,X
			endif
		
			org $01CFC6
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
				NOP #3						;>Remove delay damage (stomp)
			else
				INC.W !1626,X
			endif
		
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01CFCD
				db !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount			;>Set HP value
		
				org $01D3FF
				db !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount			;>Same as above, but fireball.
			else
				org $01CFCD
				db 3						;>Set HP value
		
				org $01D3FF
				db 12						;>Same as above, but fireball.
			endif
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01CDAB
				autoclean JSL LudwigMortonRoyHitCountToHP	;>Convert HP (for display)
				NOP #2
			else
				%RemoveFreespaceCodeFromJMLJSL($01CDAB)
				org $01CDAB
				STZ.W $13FB|!addr
				LDA.W !1602,X
			endif
			;Fireball and stomp jank fix
				if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
					org $01D3AB
					autoclean JSL StompDamageLudwigMortonRoy	;>Stomp damage.
				else
					%RemoveFreespaceCodeFromJMLJSL($01D3AB)
					org $01D3AB
					LDA #$28
					STA $1DFC|!addr
				endif
		;Iggy and Larry
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01CD56
				autoclean JSL IggyLarryIntroFill
			else
				if notequal(read3(($01CD56|!bank)+1), ($00FCF5|!bank)) ;>We're hijacking a JSL, thus checking the address is the only way to know if it's hijacked
					%RemoveFreespaceCodeFromJMLJSL($01CD56)
				endif
				org $01CD56
				JSL $00FCF5|!bank
			endif
			
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01FB60
				autoclean JSL IggyLarryDeath
				NOP #1
			else
				%RemoveFreespaceCodeFromJMLJSL($01FB60)
				org $01FB60
				LDA #$20
				STA $1DFC|!addr
			endif
			
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01FCCE
				autoclean JSL IggyLarryJumped
				NOP #1
			else
				%RemoveFreespaceCodeFromJMLJSL($01FCCE)
				org $01FCCE
				LDA #$28
				STA $1DFC|!addr
			endif
			
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01FD40
				autoclean JSL IggyLarryHitByFireball
				NOP #1
			else
				%RemoveFreespaceCodeFromJMLJSL($01FD40)
				org $01FD40
				LDA #$01
				STA $1DF9|!addr
			endif
			
			
			if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_Bosses)
				org $01FCBA
				autoclean JML IggyLarryHitByCape
			else
				%RemoveFreespaceCodeFromJMLJSL($01FCBA)
				org $01FCBA
				JSL $03B72B|!bank
			endif
;Freespace code
	freecode
	;Chuck modifications
		if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck), equal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
			CharginChuckHitCountToHP:	;>JML from $02C1F8 (runs every frame)
				.InstantKillToDisplayHP
					;Note: This code runs to check $14C8 (which may be $08), then various kill methods (sets $14C8 to $02) like cape spin
					;second, and finally, the next frame, UAT's level-main runs, causing the bar animation to decrease for 1 frame (sometimes if
					;decreases by 1 every n frames), then freezes until !Freeram_SpriteHP_BarAnimationTimer == 0 if
					;!Setting_SpriteHP_VanillaSprite_OneShotSprites == 0 when total HP mode is active.
					if !Setting_SpriteHP_DisplayHPOfSMWSprites
						LDA !Ram_SpriteTable_CharginChuck_InstaKillHaveDisplayedHP,x
						BNE ..No							;>If already in dying phase on the next frame, don't set HP display (only do following code one time).
						LDA !14C8,x							;\If sprite status table is set to any of the kill animation, display HP meter.
						CMP #$02							;|
						BEQ ..Yes							;|
						CMP #$05							;|
						BEQ ..Yes							;/
						BRA ..No
						
						..Yes
							INC !Ram_SpriteTable_CharginChuck_InstaKillHaveDisplayedHP,x
							if !Setting_SpriteHP_Modify5FireballsSystem == 0
								%IncreaseDamageCounter(!1528, !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount, !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount)
							else
								%DealFixedDamage(!Setting_SpriteHP_VanillaSprite_Chucks_HPAmount) ;>Make it show that its HP went to 0.
							endif
						..No
					endif
				.DeathCheck
					if !Setting_SpriteHP_Modify5FireballsSystem == 0
						LDA !14C8,x
						CMP #$02
						BCC .Restore		;>Do nothing if $00~$01
						CMP #$07
						BCC .ZeroHP		;>No HP on killed states $02~$06
						CMP #$0C
						BCC .ConvertHitCountToHP	;>Other non-killed/transformed states, allow HP display
						BRA .Restore
						.ZeroHP
							LDA.b #!Setting_SpriteHP_VanillaSprite_Chucks_HPAmount
							STA !1528,x
						.ConvertHitCountToHP
							%ConvertDamageAmountToHP(!1528, !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount)
					endif
				.Restore
					LDA !187B,x
					PHA
					JML $02C1FC|!bank		;>Again, PHA : RTL : PLA crashes the game because RTL pulls stack.
		endif
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
			StompCharginChuck:	;>JSL/JML from $02C7E8
				if !Setting_SpriteHP_Modify5FireballsSystem == 0
					%IncreaseDamageCounter(!1528, !Setting_SpriteHP_VanillaSprite_Chucks_StompDamage, !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount)
					RTL
				else
					%DealFixedDamage(!Setting_SpriteHP_VanillaSprite_Chucks_StompDamage)
					
					LDA !Freeram_SpriteHP_CurrentHPLow,x
					if !Setting_SpriteHP_TwoByte
						ORA !Freeram_SpriteHP_CurrentHPHi,x
					endif
					BEQ .SpriteDead
					.SpriteAlive
						JML $02C7F6|!bank
					.SpriteDead
						JML $02C7F2|!bank
				endif
			if !Setting_ModifySprAndDisplayHPOfSMWSpr
				ShowHPOnJumpingOnStunnedChucks: ;>JSL from $02C7E2
					.Restore
						LDA !C2,x
						CMP #$03
						BEQ ..Stunned
						RTL
						..Stunned
							PHP
							%DealFixedDamage(0)
							PLP
							RTL
			endif
			PreventHPDisplayTransferChuck: ;>JSL from $02C20C
				.Restore
					LDA #$28
					STA !163E,x
				.HideDisplay
					LDA !14C8,x
					BNE ..NotDead
					JSL !SharedSub_HideHPMeterIfSpriteDespawns
					
					..NotDead
				RTL
		endif
	;Modify sprites using "takes 5 fireballs to kill" to adopt to the health system
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Chuck)
			FireballEffect:	;>JSL/JML from $02A0FC
				if !Setting_SpriteHP_Modify5FireballsSystem == 0
					%IncreaseDamageCounter(!1528, !Setting_SpriteHP_FireballDamageAmount, !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount)
				else
					%DealFixedDamage(!Setting_SpriteHP_FireballDamageAmount)
				endif
				if !Setting_SpriteHP_VanillaSprite_5FireballsToKill_SoundNumber != $00
					LDA.b #!Setting_SpriteHP_VanillaSprite_5FireballsToKill_SoundNumber
					STA !Setting_SpriteHP_VanillaSprite_5FireballsToKill_SoundPort
				endif
				if !Setting_SpriteHP_Modify5FireballsSystem == 0
					.Restore
						LDA !1528,x
						RTL
				else
					LDA !Freeram_SpriteHP_CurrentHPLow,x
					if !Setting_SpriteHP_TwoByte
						ORA !Freeram_SpriteHP_CurrentHPHi,x
					endif
					BEQ .SpriteDead
					.SpriteAlive
						JML $02A143|!bank
					.SpriteDead
						JML $02A106|!bank
				endif
		endif
	;Sprites immune to fireballs and cape spins
		if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			ShowHPOnFireImmune: ;>JML from $02A0EE
				.Restore
					LDA !166E,x
					AND.b #%00010000
					BNE ..Immune ;>After potentially erasing the fireball when it hits a sprite ($02A0EA), is enemy immune?
					..NotImmune ;>If not immune, allow standard damage apply (chuck fireball and turn-into-coin already handled via hijacks)
						JML $02A0F5|!bank
					..Immune ;>Otherwise, if it is immune, just show a HP bar without damage to sprite if it has HP system applied.
				.CheckIfEnemyShouldHaveHPDisplay
					LDA !Freeram_SpriteHP_MaxHPLow,x
					if !Setting_SpriteHP_TwoByte
						ORA !Freeram_SpriteHP_MaxHPHi,x
					endif
					BEQ ..NoDisplay
					..Display
						%DealFixedDamage(0)
					..NoDisplay
				.Done
					JML $02A143|!bank
			ShowHPOnCapeImmune: ;>JML from $0293BE
				;Here, the code is re-arranged so that if enemies are "truly" intanagble ($167A's bit 1 set),
				;will not show the meter, but if they are tangable but takes no hit, then merely switch the HP meter.
				;This only applies to sprites that have given a nonzero amount of max HP.
				LDA !Freeram_SpriteHP_MaxHPLow,x
				if !Setting_SpriteHP_TwoByte
					ORA !Freeram_SpriteHP_MaxHPHi,x
				endif
				BNE .RestoreModified
				.RestoreVanilla
					LDA !166E,x
					AND.b #%00100000
					JML $0293C3|!bank
				.RestoreModified
					LDA !15D0,x ;>Yoshi tongued
					ORA !154C,x ;>No contact with player
					ORA !1FE2,x ;>Invulnerability after being hit by quake effect prior
					BNE .NextSlot ;If sprite isn't "cape-tangable", skip
					..SceneryCheck
						LDA !1632,x
						PHY
						LDY $74
						BEQ ...SkipFlipScenery
						...FlipScenery
							EOR #$01
						...SkipFlipScenery
						PLY
						EOR $13F9|!addr
						BNE .NextSlot ;>...this includes not on matching layer
				.CapeHitsDoesNothingDisplayHP
					if !Setting_SpriteHP_VanillaSprite_Bosses
						..CheckForKoopaKids
							if !Setting_SpriteHP_UsingCustomSprites
								LDA !7FAB10,x		;\If sprite custom, ignore
								AND.b #%00001000	;|
								BNE ...No			;/
							endif
							LDA !9E,x			;\If not Koopa kid, allow default interaction
							CMP #$29			;|
							BNE ...No			;/
							LDA !C2,x			;\Determine which koopa kid
							CMP #$03			;|
							BCC ...No			;|
							CMP #$05			;|
							BCS ...LemmyWendy	;/
							...IggyLarry
								BRA .NextSlot	;
									;^If the sprite is Iggy/Larry, ignore (this will be handled in-sprite code by a hijack at $01FCBA)
									; because if allowed, this hitbox would use the position above the visible sprite, since the game
									; uses XY pos relative to screen border and not level.
							...LemmyWendy
								LDA !1528,x		;\Check if its a dummy (most of the sprite table data is just copied from Lemmy/Wendy for the dummy sprite, including its HP)
								CMP #$08		;/If is a dummy, don't show HP for it.
								BEQ .NextSlot
							...No
					endif
					LDA !166E,x			;\Get 3rd tweaker C bit (bit 5)
					AND.b #%00100000	;/
					BEQ .NotImmune ;>not immune to cape spin killing, let flip-sprite effects hijack handle this.
					LDA !167A,x			;\If interactions entirely disabled, skip to next slot.
					AND.b #%00000010	;/
					BNE .NextSlot ;>If interaction with most things disabled, skip ($167A's "i" (bit 1) is Invincible to star/cape/fire/bouncing bricks)
					..ImmuneButStillShowHP
						JSL $03B69F|!bank ;>Get clipping for sprite A
						LDA $0E ;>$0E: 0 for quake sprite, 1 = capespin/net punch
						BEQ .QuakeSprite
						
						...CapeSpinNetPunch
							%JSLRTS($029696|!bank, $028071|!bank) ;Get cape clipping
							JSL $03B72B|!bank ;>Check contact
							BCC .NextSlot ;>If hit nothing, no HP meter switch
							....Display
								%DealFixedDamage(0)
				.NextSlot
					JML $0293F7|!bank
				.QuakeSprite
					JML $0293EB|!bank ;>Obtain hitbox for collision check
				.NotImmune
					JML $0293CE|!bank ;>Run vanilla scenery check
		endif
	;Modify fireball on how enemies get one-shot killed
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_ModifyFireballKill)
			TotalHPFireballTurnEnemyIntoCoin: ;>JSL from $02A129
				if and(and(!Setting_SpriteHP_BarAnimation, !Setting_SpriteHP_BarChangeDelay), !Setting_SpriteHP_TotalHPMode)
					;Total HP mode, with bar animation and with delay.
					LDA !Freeram_SpriteHP_MeterState
					CMP.b #!sprite_slots*2
					BEQ .BarAnimationForTotalHP
					CMP.b #(!sprite_slots*2)+1
					BEQ .BarAnimationForTotalHP
					BRA .Restore
					
					.BarAnimationForTotalHP
						LDA.b #!Setting_SpriteHP_BarChangeDelay
						STA !Freeram_SpriteHP_BarAnimationTimer
				endif
				.Restore
					if !Setting_SpriteHP_ClassicFireball == 0
						LDA #$21
						if !sa1
							STA (!sprite_num_pointer)
						else
							STA $9E,x
						endif
						JML $02A12D|!bank
					else
						..ClassicFireballEffect
							;Yes, unlike Alcaro's classic fireball standalone patch,
							;the code must be rearranged so stuff like this is in the
							;freespace in case the user patches this with
							;!Setting_SpriteHP_ClassicFireball being changed to avoid
							;potential freespace leaks.
							LDA #$02
							STA !14C8,x
							LDY $185E|!addr
							LDA $1747|!addr,y
							BMI ...Left
							
							...Right
								LDA.b #!Setting_SpriteHP_ClassicFireball_Speed
								BRA ...SetSpeed
							...Left
								LDA.b #(!Setting_SpriteHP_ClassicFireball_Speed^$FF)+$01
							...SetSpeed
								STA !B6,x
							...Score
								if !Setting_SpriteHP_ClassicFireball_Score
									LDA.b #!Setting_SpriteHP_ClassicFireball_Score
									JSL $02ACEF|!bank
								endif
							...SwitchMeter
								%DealFixedDamage(!SpriteHP_MaxHPAndDamageValue)
							...Done
								LDA #$D0
								STA !AA,x
								JML $02A143|!bank
					endif
				RTL
		endif
	;Rex modifications
		if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex), equal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
			RexStateToHP: ;>JSL from $03951A
				.InstantKillToDisplayHP
					LDA !Ram_SpriteTable_Rex_InstaKillHaveDisplayedHP,x
					BNE ..No							;>If already in dying phase on the next frame, don't set HP display (only do following code one time).
					LDA !14C8,x							;\If sprite status table is set to any of the kill animation, display HP meter.
					CMP #$08
					BCC ..Yes
					CMP #$09
					BCS ..Yes
					BRA ..No
					
					..Yes
						INC !Ram_SpriteTable_Rex_InstaKillHaveDisplayedHP,x
						if !Setting_SpriteHP_VanillaSprite_Rex == 1
							%IncreaseDamageCounter(!C2, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount)				
						else
							%DealFixedDamage(!Setting_SpriteHP_VanillaSprite_Rex_HPAmount)
						endif
					..No
				.SyncToHP
					if !Setting_SpriteHP_VanillaSprite_Rex == 1
						LDA.b #!Setting_SpriteHP_VanillaSprite_Rex_HPAmount
						STA !Freeram_SpriteHP_MaxHPLow,x
						%ConvertDamageAmountToHP(!C2, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount)
					endif
				.Restore
					LDA !14C8,x
					CMP #$08
					RTL
		endif
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex)
			StompRex: ;>JSL from $0395B3
				if !Setting_SpriteHP_VanillaSprite_Rex == 1
					%IncreaseDamageCounter(!C2, !Setting_SpriteHP_VanillaSprite_Rex_StompDamage, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount)
					.Restore
						;INC !C2,x ;>This already incremented by "IncreaseDamageCounter"
						LDA !C2,x
						RTL
				else
					;When !Setting_SpriteHP_VanillaSprite_Rex == 2 -> Using the HP data directly.
					%DealFixedDamage(!Setting_SpriteHP_VanillaSprite_Rex_StompDamage)
					INC !C2,x	;>Advance the Rex state
					LDA !Freeram_SpriteHP_CurrentHPLow,x
					if !Setting_SpriteHP_TwoByte
						ORA !Freeram_SpriteHP_CurrentHPHi,x
					endif
					BNE .Smushed
					JML $0395BB|!bank
					.Smushed
						JML $0395C1|!bank
				endif
		endif
	;Spinjump kills
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
				!IsSubroutineUsed_IsKoopaShellEmpty = 1
				DeathAnimationSpinJumpKill:	;>JSL from $01A935
					.CheckSprite
						JSR IsKoopaShellEmpty
						BCS .Restore
						JSR ZeroOutHPOfOneShotSprites
					.Restore
						%JSLRTS($019ACB|!bank, $01A7E3|!bank)
						JSL $07FC3B|!bank
						RTL
				ShowHPOnJumpOrSpinjump: ;>JSL from $01A8D8
					.Restore
						LDA #$02
						STA $1DF9|!addr
					.CheckSprite
						JSR IsKoopaShellEmpty
						BCS .Done ;>If player jumps on a kicked shell, don't switch HP meter.
					.ShowHP
						%DealFixedDamage(0)
					.Done
						RTL
			endif
			if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Rex)
				DeathAnimationSpinJumpKillRex: ;>JSL from $0395EC
					%IncreaseDamageCounter(!C2, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount, !Setting_SpriteHP_VanillaSprite_Rex_HPAmount)
					.Restore
						LDA #$08
						STA $1DF9|!addr
						RTL
			endif
	;Enemies getting smushed
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			DeathAnimationSmush:	;>JSL from $01A9D3
				.DisplayOneHP
					JSR ZeroOutHPOfOneShotSprites
				.Restore
					LDA #$03
					STA !14C8,x
				RTL
		endif
	;Showing HP when enemies is currently stunned, gets jumped, and takes no damage.
		if and(!Setting_ModifySprAndDisplayHPOfSMWSpr, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			StunnedKoopaShowHP: ;>JSL from $01AA14
				LDA !14C8,x			;\If enemy is stunned or already dying, don't force HP bar to this enemy.
				CMP #$08			;|
				BNE .Restore			;/
				.Display
					%DealFixedDamage(0)
				.Restore
					;We need the value of Y after this is done.
					if !Setting_SpriteHP_Koopas_ClassicBehavior != 0
						LDA #$FF
					else
						LDA #$02
					endif
					if !sa1 == 0
						LDY $9E,x
					else
						LDY !sprite_num_cache
					endif
					RTL
		endif
	;Sprites eaten by yoshi (called via %YoshiSwallowDeleteSprites(HijackAddr))
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			YoshiEatsSprite: ;>JSL from $01A28B, $01F1B5, $01F373 and $03C032
				.Restore
					LDA #$00
					STA !14C8,y
				.HideMeterPreventTransfer
					PHX
					TYX
					JSL !SharedSub_HideHPMeterIfSpriteDespawns
					PLX
				.HandleTotalModeAnimation
					if and(and(notequal(!Setting_SpriteHP_TotalHPMode, 0), notequal(!Setting_SpriteHP_BarAnimation, 0)), notequal(!Setting_SpriteHP_BarChangeDelay, 0))
						LDA !Freeram_SpriteHP_MeterState
						CMP.b #!sprite_slots*2
						BCC ..No
						CMP.b #(!sprite_slots*2)+2
						BCS ..No
						LDA.b #!Setting_SpriteHP_BarChangeDelay
						STA !Freeram_SpriteHP_BarAnimationTimer
						
						..No
					endif
				RTL
		endif
	;Shell and shell-less koopa HP switcher
		if and(and(!Setting_SpriteHP_RemoveOrApplyPatch, equal(!Setting_SpriteHP_Koopas_ClassicBehavior, 0)), notequal(!Setting_SpriteHP_VanillaSprite_OneShotSprites, 0))
			TransferHPFromKoopaToShelllessKoopa: ;>JSL from $0196F6
				;$15E9 = The index of the in-shell koopa/empty shell. $15E9 is also at this value.
				;X and Y = The index of newly spawned sprite - shell-less koopa
				.Restore
					JSL $07F7D2|!bank
					LDX $15E9|!addr
				.CheckIfMeterIsOnKoopa
					JSL !SharedSub_SpriteHPGetSlotIndex
					TXA
					CMP !Scratchram_SpriteHP_SpriteSlotToDisplay
					BNE .TransferHPValues						;>If HP meter isn't on the enemy that the player just jumped on or is stunned in their shells and unstun themselves, skip meter switch.
				.SwitchMeter
					TYA											;\Switch meter to the shell-less koopa (note that since these enemies have 1HP, we don't need bar animation)
					STA !Freeram_SpriteHP_MeterState			;/
				.TransferHPValues
					;This prevents an issue where if the player jumps on a winged koopa, then jumped on the now-transformed koopa, it wouldn't have its max HP reduced, causing the bar
					;to go from 50% to 100% because it went from 1/2HP to 1/1HP. This is done by transfering HP from the shell to the spawned shell-less koopa and making the shell to have 1/1HP
					;(will bug out if somehow you jump on a green paratroopa (sprite $09) to spawn a green shell-less koopa without transforming into a regular green koopa (sprite $04))
					JSR TransferHPBetweenKoopaAndShell
				.Done
					RTL
		endif
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			TransferHPFromShelllessKoopaToKoopa: ;>JSL from $018AC9
				;X = Index of the shell-less koopa entering an empty shell. $15E9 is also at this value.
				;Y = Index of the shell the koopa is entering
				.CheckIfMeterIsOnShelllessKoopa
					JSL !SharedSub_SpriteHPGetSlotIndex
					LDY !1594,x
					TXA
					CMP !Scratchram_SpriteHP_SpriteSlotToDisplay
					BNE .NoSwitchMeter			;>If the HP meter isn't on the shell-less koopa, skip (just transfer HP values)
				.SwitchMeter
					TYA												;\Switch meter to the shell (which will turn into a regular koopa)
					STA !Freeram_SpriteHP_MeterState				;/
					if and(!SharedSubUseFlag_UsingGraphicalBarRoutines, !SharedSubUseFlag_SpriteHPRemoveRecordEffect)
						JSR .HealthTransfer ;>Transfer HP first so the subroutine SharedSub_SpriteHPRemoveRecordEffect gets the proper HP amount.
						PHY
						JSL !SharedSub_SpriteHPRemoveRecordEffect ;>This prevents an issue where if player guides a 1/2HP shell-less koopa into sprite $DF ($09 stunned).
						PLY
						BRA .Restore
					endif
				.NoSwitchMeter
					JSR .HealthTransfer
				.Restore
					%JSLRTS($01AC80|!bank, $01AD06|!bank)
						;^OffScrEraseSprite, the subroutine called to erase the shell-less koopa without permanently erasing it.
						; Must be called AFTER transfering HP meter display to the koopa/shell sprite (because it is hijacked
						; at $01AC91 to prevent potential HP transfer should a sprite despawns and a new sprite spawns on the
						; same slot at the same frame). If this is called earlier, then the HP meter would disappear instead
						; of switching.
					LDY !1594,x
					RTL
	
				.HealthTransfer
					..CheckIfGreenParatroopaShell
						;This code handles a situation where a 1 HP shell-less koopa enters a koopa shell that
						;ignores special world completion, Lunar magic Sprite $DF (it's actually sprite $09,
						;the Green Bouncing Paratroopa, in its carrable state).
						;
						;Without this, if a koopa enters this shell, his HP will not be "updated" to having 2/2 HP,
						;resulting in having 1/1 HP and showing 0/1 HP (without dying) when removed from its shell.
						if !Setting_SpriteHP_UsingCustomSprites
							if !sa1 == 0
								PHX
								TYX
								LDA !7FAB10,x ;>In LoROM, a 24-bit address representing the sprite extra bit is being used, and opcodes using long-addressing index Y (LDA $xxxxxx,y) does not exist.
								PLX
							else
								LDA !7FAB10,y
							endif
							AND.b #%00001000			;\If it's not the shell that is a green paratroopa, allow HP transfer
							BNE ..TransferHPValues		;|
						endif
						if !sa1
							LDA !9E,y					;|
						else
							LDA $009E,y
						endif
						CMP #$09					;|
						BNE ..TransferHPValues		;/
					..ShellLessBecommingGreenParatroopa ;\Switch the HP display from 1/1 HP to 2/2.
						BRA ..Done
					..TransferHPValues
						JSR TransferHPBetweenKoopaAndShell
					..Done
						RTS
		endif
		if !Setting_SpriteHP_RemoveOrApplyPatch
			TransferHPBetweenKoopaAndShell:
				;Input:
				; - X: Sprite slot that the current sprite to transer HP from (will use $00 to store due to Y-indexed long-addressing not existing).
				; - Y: Sprite slot that the current sprite is interacting with or a newly spawned sprite to transfer HP to.
				LDA !Freeram_SpriteHP_CurrentHPLow,x
				TYX
				STA !Freeram_SpriteHP_CurrentHPLow,x
				LDX $15E9|!addr
				LDA !Freeram_SpriteHP_MaxHPLow,x
				TYX
				STA !Freeram_SpriteHP_MaxHPLow,x
				if !Setting_SpriteHP_TwoByte
					LDX $15E9|!addr
					LDA !Freeram_SpriteHP_CurrentHPHi,x
					TYX
					STA !Freeram_SpriteHP_CurrentHPHi,x
					LDX $15E9|!addr
					LDA !Freeram_SpriteHP_MaxHPHi,x
					TYX
					STA !Freeram_SpriteHP_MaxHPHi,x
				endif
				LDX $15E9|!addr
				RTS
		endif
	;Vertical despawn hijacks
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			DeleteIfBelowLvl: ;JSL from $01BCD3 (magikoopa), $019017 (Bullet Bill), $02BDA7 (Spike Tops)
				LDA $5B
				LSR
				BCC .HorizontalLevel
				.VerticalLevel
					LDA #$E0            ;\ $00 (16 bit) = bottom of vertical level
					STA $00             ;|
					LDA $5F             ;|
					DEC                 ;|
					STA $01             ;/
					BRA .CheckPosition
				.HorizontalLevel
					if !EXLEVEL == 0
						; LM <= 2.53
						LDA #$E0            ;\ $00 (16 bit) = bottom of horizontal level
						STA $00             ;|
						LDA #$01            ;|
						STA $01             ;/
					else
						; LM >= 3.00
						REP #$20            ;\ $00 (16 bit) = bottom of horizontal level
						LDA $13D7|!addr     ;|
						SEC                 ;|
						SBC #$0010          ;|
						STA $00             ;/
						SEP #$20
					endif
				.CheckPosition
					LDA !14D4,x         ;\ Sprite Y position
					XBA                 ;|
					LDA !D8,x           ;/
					REP #$20
					STA $02             ;> $02 (16 bit) = Sprite's Y pos
					CMP $00             ;> Bottom of vertical level
					BPL .Delete         ;> Delete if below the bottom of vertical level (or past the top).
					SEP #$20
				.CheckSprite
					LDA !9E,x
					CMP #$20            ;\ Magikoopa magic
					BEQ ..Magic         ;/
					CMP #$1C            ;\ Bullet Bill (if upwards one goes above vertical level)
					BEQ ..BulletBill    ;/
					;CMP #$xx            ;\ If any more smw sprites are to be found that were bugged.
					;BEQ ..Sprite1       ;|
					;CMP #$xx            ;|
					;BEQ ..Sprite2       ;/
					RTL
	
					..Magic
					..BulletBill
						REP #$20
						LDA $02             ;\ Y pos onscreen
						SEC                 ;|
						SBC $1C             ;/
						CMP #$FF80
						BMI .Delete
						SEP #$20
						RTL
	
				.Delete
					SEP #$20
					STZ !14C8,x         ;> Delete if below level.
					JSL !SharedSub_HideHPMeterIfSpriteDespawns ;>And prevent potential HP meter transfer if a new sprite spawns on this slot at the same frame.
				.NoDelete
					RTL
		endif
	;Enemies falling down the screen
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			!IsSubroutineUsed_IsKoopaShellEmpty = 1
			ShowHPForFallingOffScrn:		;>JSL from various
				.DisplayOneHP
					JSR ZeroOutHPOfOneShotSprites
				.Restore
					LDA #$02
					STA !14C8,x
				RTL
			ShowHPForFallingOffScrnCapeSpinQuakeNetPunch: ;>JSL from $02945B
				JSR IsKoopaShellEmpty
				BCS .Done
				.DisplayOneHPIfNotACarryableSpr
					LDA !1662,x
					AND.b #%10000000
					BNE ..NonCarryable ;>Falls straight down when killed
					LDA !1656,x
					AND.b #%00010000
					BEQ ..NonCarryable ;>Can't be jumped on
					LDA !1656,x
					AND.b #%00100000 ;>Dies when jumped on
					BNE ..NonCarryable
					..Carryable ;Sprite is carryable, when hit by quake/cape spin/net punch, the sprite (such as a shell) doesn't get killed
					
					..HandleSpritesGettingStunnedAndLosingWings
						;Note: This does not check $7FAB10 and $7FAB9E since this is a general code for most sprites that is meant to only
						;check the "act-as" (RAM $9E) for custom sprites. Thus if you have a custom sprite that intententionally uses the
						;vanilla death, it should work (checking $7FAB10 and $7FAB9E could break custom sprite's vanilla behavor).
						LDA !9E,x
						CMP #$10
						BEQ ...Yes
						CMP #$08
						BCC ...No
						CMP.b #$0C+1
						BCS ...No
						...Yes
							%DealFixedDamage(1)	;>Winged enemies to lose their wings when cape-spinned counts as 1 damage
							BRA .Done
						...No
					%DealFixedDamage(0)	;>Display HP (no damage) of flipped but not killed sprites
					BRA .Done
					..NonCarryable
						JSR ZeroOutHPOfOneShotSprites
				.Done
				.Restore
					LDA #$02
					STA !14C8,x
					RTL
			ShowHPForFallingOffScrnYregister:
				.DisplayOneHP
					PHX
					TYX
					JSR ZeroOutHPOfOneShotSprites
					PLX
				.Restore
					LDA #$02
					STA !14C8,y
				RTL
	endif
	;Default HP on spawn
		if !Setting_SpriteHP_RemoveOrApplyPatch
			DefaultHPOnSpawn:	;>JSL from $07F779
				;This code makes the routine that clears the sprite table during a spawn to set their HP values by
				;default.
				;
				;Note that this is also used during an enemy spawn ambush system, each newly spawned enemy
				;must deduct the amount of HP in a RAM defined "!Freeram_SpriteHP_TotalHPOfUnloadedSprites" so it
				;can track how much total HP left properly. Should the meter increases or decreases when they spawn,
				;that means their spawn HP isn't set up correctly. Note that it will break for enemies that spawn
				;with configurable amount of HP (thus editing the ambush system or the spawning indicator is needed).
				;
				;The good news is that when a sprite is spawned, its sprite number ($9E/$7FAB9E) are set before
				;calling $07F722
				.Restore
					STZ.w !160E,x
					STZ.w !1594,x
				.SetDefault1HP
					PHP
					;^Here, we need to preserve the carry flag, as pixi hijacks the sprite table clearing and
					;loading sprite routine, and then later checks the carry flag. After this routine ends,
					;we need to PLP before any RTLs here.
					PHB
					PHK
					PLB
					PHY
					if !Setting_SpriteHP_UsingCustomSprites
						..CheckIfSpriteIsCustom
							LDA !7FAB10,x
							AND.b #%00001000
							BEQ ..SetVanillaSpriteDefaultHP
							
						..SetCustomSpriteDefaultHP
							LDA !7FAB9E,x
							BRA ..SetHP
					endif
					..SetVanillaSpriteDefaultHP
						LDA !9E,x
					..SetHP
						if !Setting_SpriteHP_TwoByte
							REP #$30 ;>We need 16-bit indexing because when doubling, values $80+ will exceed $FF, and sprite numbers goes all the way to $C8 or $BF.
							AND #$00FF
							ASL
						endif
						TAY
						LDA .DefaultSMWSprHP,y
						if !Setting_SpriteHP_TwoByte
							SEP #$30
						endif
						STA !Freeram_SpriteHP_CurrentHPLow,x
						STA !Freeram_SpriteHP_MaxHPLow,x
						if !Setting_SpriteHP_TwoByte
							XBA
							STA !Freeram_SpriteHP_CurrentHPHi,x
							STA !Freeram_SpriteHP_MaxHPHi,x
						endif
				.Done
					PLY
					PLB
					PLP
					RTL
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Default HP values for sprites and custom sprites. These are values that their current and max HP are set when they first spawn
				;(before their init code executes).
				;
				;Notes:
				; - Each number here is for each sprite ID number.
				; - Define "!DefaultHPTableSize" is just a substitute to either use "db" or "dw", which tells asar the number of bytes the
				;   value occupies, depending on if "!Setting_SpriteHP_TwoByte" is set to 0 or 1.
				; - Any sprite with a max HP of 0 are consitered "blacklisted" and the meter will not display HP for that.
				; -- For conditionally blacklisted sprites (where a specific state should not have HP, such as a bob-omb), see
				;    "UberASMTool/level/DisplayEnemyHP.asm" under ".CheckForBlacklistedSprites"
				; - If !Setting_SpriteHP_TwoByte == 0, then only enter values 0-255, else 0-65535 is allowed. Values at or above 256 or 65536
				;   will be modulo'ed by those values. A value without a prefix ("%" = binary, "$" = hex) means decimal.
				;
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					;These are default HP table values for vanilla SMW sprites, for sprite numbers $00-$C8.
					;
					;Note to self:
					; - $C8 = 200. That means 0-200 is the valid index for sprites (including unused sprites) exists. Because 0 is included, that
					;   makes 201 vanilla sprites that exists. Some sprites share the same number, such as the Koopa Kid, the other simply reskin
					;   the sprite, such as a wall-following Fuzzy/Sparky (sprite $A5)
					; -- 6 of them are unused.
					; -- Assuming the values in the table are modified to not be 0 or zero values There are 82 sprites that should not have HP
					;    (projectile sprites except bullet bills, platforms, sprite blocks, invincible sprites, etc.). 119 Of them should have HP
					;    (which are generally enemies).
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
						.DefaultSMWSprHP
							!DefaultHPTableSize 00001 ; <- $00 - Green shell-less Koopa
							!DefaultHPTableSize 00001 ; <- $01 - Red shell-less Koopa
							!DefaultHPTableSize 00001 ; <- $02 - Blue shell-less Koopa
							!DefaultHPTableSize 00001 ; <- $03 - Yellow shell-less Koopa
							!DefaultHPTableSize 00001 ; <- $04 - Green Koopa (including the shell)
							!DefaultHPTableSize 00001 ; <- $05 - Red Koopa (including the shell)
							!DefaultHPTableSize 00001 ; <- $06 - Blue Koopa (including the shell)
							!DefaultHPTableSize 00001 ; <- $07 - Yellow Koopa (including the shell)
							!DefaultHPTableSize 00002 ; <- $08 - Green winged Koopa, flying
							!DefaultHPTableSize 00002 ; <- $09 - Green winged Koopa, bouncing
							!DefaultHPTableSize 00002 ; <- $0A - Red winged Koopa, vertical
							!DefaultHPTableSize 00002 ; <- $0B - Red winged Koopa, horizontal
							!DefaultHPTableSize 00002 ; <- $0C - Yellow winged Koopa
							!DefaultHPTableSize 00001 ; <- $0D - Bob-Omb
							!DefaultHPTableSize 00001 ; <- $0E - Keyhole
							!DefaultHPTableSize 00001 ; <- $0F - Goomba
							!DefaultHPTableSize 00002 ; <- $10 - Winged Goomba
							!DefaultHPTableSize 00001 ; <- $11 - Buzzy Beetle
							!DefaultHPTableSize 00001 ; <- $12 - Unused
							!DefaultHPTableSize 00001 ; <- $13 - Spiny
							!DefaultHPTableSize 00001 ; <- $14 - Falling Spiny
							!DefaultHPTableSize 00001 ; <- $15 - Fish, horizontal
							!DefaultHPTableSize 00001 ; <- $16 - Fish, vertical
							!DefaultHPTableSize 00001 ; <- $17 - Fish, flying (spawned by sprite D1)
							!DefaultHPTableSize 00001 ; <- $18 - Fish, jumping
							!DefaultHPTableSize 00001 ; <- $19 - Display text from level message 1
							!DefaultHPTableSize 00001 ; <- $1A - Classic Piranha Plant
							!DefaultHPTableSize 00001 ; <- $1B - Bouncing Football
							!DefaultHPTableSize 00001 ; <- $1C - Bullet Bill
							!DefaultHPTableSize 00001 ; <- $1D - Hopping flame
							!DefaultHPTableSize 00001 ; <- $1E - Lakitu
							!DefaultHPTableSize 00001 ; <- $1F - Magikoopa
							!DefaultHPTableSize 00000 ; <- $20 - Magikoopa's magic
							!DefaultHPTableSize 00000 ; <- $21 - Moving coin
							!DefaultHPTableSize 00001 ; <- $22 - Green vertical net Koopa
							!DefaultHPTableSize 00001 ; <- $23 - Red vertical net Koopa
							!DefaultHPTableSize 00001 ; <- $24 - Green horizontal net Koopa
							!DefaultHPTableSize 00001 ; <- $25 - Red horizontal net Koopa
							!DefaultHPTableSize 00001 ; <- $26 - Thwomp
							!DefaultHPTableSize 00001 ; <- $27 - Thwimp
							!DefaultHPTableSize 00001 ; <- $28 - Big Boo
							!DefaultHPTableSize 00001 ; <- $29 - Koopa Kid (note that Ludwig, Morton, Roy, Wendy and Lemmy overrides this.)
							!DefaultHPTableSize 00001 ; <- $2A - Upside-down Piranha Plant
							!DefaultHPTableSize 00000 ; <- $2B - Sumo Brother's lightning
							!DefaultHPTableSize 00000 ; <- $2C - Yoshi egg
							!DefaultHPTableSize 00000 ; <- $2D - Baby Yoshi
							!DefaultHPTableSize 00001 ; <- $2E - Spike Top
							!DefaultHPTableSize 00000 ; <- $2F - Portable springboard
							!DefaultHPTableSize 00001 ; <- $30 - Dry Bones that throws bones
							!DefaultHPTableSize 00001 ; <- $31 - Bony Beetle
							!DefaultHPTableSize 00001 ; <- $32 - Dry Bones that stays on ledges
							!DefaultHPTableSize 00001 ; <- $33 - Podoboo/vertical fireball
							!DefaultHPTableSize 00000 ; <- $34 - Boss fireball
							!DefaultHPTableSize 00000 ; <- $35 - Yoshi
							!DefaultHPTableSize 00000 ; <- $36 - Unused
							!DefaultHPTableSize 00001 ; <- $37 - Boo
							!DefaultHPTableSize 00001 ; <- $38 - Eerie (straight)
							!DefaultHPTableSize 00001 ; <- $39 - Eerie (wave)
							!DefaultHPTableSize 00001 ; <- $3A - Urchin (fixed distance)
							!DefaultHPTableSize 00001 ; <- $3B - Urchin (wall detect)
							!DefaultHPTableSize 00001 ; <- $3C - Urchin (wall follow)
							!DefaultHPTableSize 00001 ; <- $3D - Rip Van Fish
							!DefaultHPTableSize 00000 ; <- $3E - P-switch
							!DefaultHPTableSize 00001 ; <- $3F - Para-Goomba
							!DefaultHPTableSize 00001 ; <- $40 - Para-Bomb
							!DefaultHPTableSize 00000 ; <- $41 - Dolphin (long jump)
							!DefaultHPTableSize 00000 ; <- $42 - Dolphin (short jump)
							!DefaultHPTableSize 00000 ; <- $43 - Dolphin (vertical)
							!DefaultHPTableSize 00001 ; <- $44 - Torpedo Ted
							!DefaultHPTableSize 00000 ; <- $45 - Directional coins
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $46 - Diggin' Chuck
							!DefaultHPTableSize 00001 ; <- $47 - Swimming/jumping fish
							!DefaultHPTableSize 00001 ; <- $48 - Diggin' Chuck's rock
							!DefaultHPTableSize 00001 ; <- $49 - Growing/shrinking pipe
							!DefaultHPTableSize 00000 ; <- $4A - Goal Sphere
							!DefaultHPTableSize 00001 ; <- $4B - Pipe-dwelling Lakitu
							!DefaultHPTableSize 00001 ; <- $4C - Exploding block
							!DefaultHPTableSize 00001 ; <- $4D - Monty Mole (ground-dwelling)
							!DefaultHPTableSize 00001 ; <- $4E - Monty Mole (ledge-dwelling)
							!DefaultHPTableSize 00001 ; <- $4F - Jumping Piranha Plant
							!DefaultHPTableSize 00001 ; <- $50 - Jumping Piranha Plant (fireballs)
							!DefaultHPTableSize 00001 ; <- $51 - Ninji
							!DefaultHPTableSize 00000 ; <- $52 - Moving Ghost House hole (note: changed to $0185B7 in LM v2.53+)
							!DefaultHPTableSize 00000 ; <- $53 - Throwblock
							!DefaultHPTableSize 00000 ; <- $54 - Revolving door for climbing net
							!DefaultHPTableSize 00000 ; <- $55 - Checkerboard platform (horizontal)
							!DefaultHPTableSize 00000 ; <- $56 - Flying rock platform (horizontal)
							!DefaultHPTableSize 00000 ; <- $57 - Checkerboard platform (vertical)
							!DefaultHPTableSize 00000 ; <- $58 - Flying rock platform (vertical)
							!DefaultHPTableSize 00000 ; <- $59 - Turnblock bridge (horz/vert)
							!DefaultHPTableSize 00000 ; <- $5A - Turnblock bridge (horz only)
							!DefaultHPTableSize 00000 ; <- $5B - Floating brown platform
							!DefaultHPTableSize 00000 ; <- $5C - Floating checkerboard platform
							!DefaultHPTableSize 00000 ; <- $5D - Small orange floating platform
							!DefaultHPTableSize 00000 ; <- $5E - Large orange floating platform
							!DefaultHPTableSize 00000 ; <- $5F - Swinging brown platform
							!DefaultHPTableSize 00000 ; <- $60 - Flat switch palace switch
							!DefaultHPTableSize 00000 ; <- $61 - Skull raft
							!DefaultHPTableSize 00000 ; <- $62 - Brown line-guided platform
							!DefaultHPTableSize 00000 ; <- $63 - Brown/checkered line-guided platform
							!DefaultHPTableSize 00000 ; <- $64 - Line-guided rope mechanism
							!DefaultHPTableSize 00001 ; <- $65 - Chainsaw (line-guided)
							!DefaultHPTableSize 00001 ; <- $66 - Upside-down chainsaw (line-guided)
							!DefaultHPTableSize 00001 ; <- $67 - Grinder (line-guided)
							!DefaultHPTableSize 00001 ; <- $68 - Fuzzy (line-guided)
							!DefaultHPTableSize 00001 ; <- $69 - Unused
							!DefaultHPTableSize 00000 ; <- $6A - Coin game cloud
							!DefaultHPTableSize 00000 ; <- $6B - Wall springboard (left wall)
							!DefaultHPTableSize 00000 ; <- $6C - Wall springboard (right wall)
							!DefaultHPTableSize 00000 ; <- $6D - Invisible solid block
							!DefaultHPTableSize 00002 ; <- $6E - Dino-Rhino
							!DefaultHPTableSize 00001 ; <- $6F - Dino-Torch
							!DefaultHPTableSize 00001 ; <- $70 - Pokey (<-Note that this sprite's HP depends on how many segments, including its head, based on if riding yoshi during spawn, thus this will be overridden at init), don't use this for ambush.
							!DefaultHPTableSize 00001 ; <- $71 - Super Koopa (red cape)
							!DefaultHPTableSize 00001 ; <- $72 - Super Koopa (yellow cape)
							!DefaultHPTableSize 00001 ; <- $73 - Super Koopa (ground/feather)
							!DefaultHPTableSize 00000 ; <- $74 - Mushroom
							!DefaultHPTableSize 00000 ; <- $75 - Flower
							!DefaultHPTableSize 00000 ; <- $76 - Star
							!DefaultHPTableSize 00000 ; <- $77 - Feather
							!DefaultHPTableSize 00000 ; <- $78 - 1up mushroom
							!DefaultHPTableSize 00000 ; <- $79 - Growing vine
							!DefaultHPTableSize 00000 ; <- $7A - Firework
							!DefaultHPTableSize 00000 ; <- $7B - Goal tape
							!DefaultHPTableSize 00000 ; <- $7C - Peach
							!DefaultHPTableSize 00000 ; <- $7D - P-Balloon
							!DefaultHPTableSize 00000 ; <- $7E - Flying red coin
							!DefaultHPTableSize 00000 ; <- $7F - Flying golden mushroom
							!DefaultHPTableSize 00000 ; <- $80 - Key
							!DefaultHPTableSize 00000 ; <- $81 - Changing item
							!DefaultHPTableSize 00000 ; <- $82 - Bonus game sprite
							!DefaultHPTableSize 00000 ; <- $83 - Flying question block (left)
							!DefaultHPTableSize 00000 ; <- $84 - Flying question block (back and forth)
							!DefaultHPTableSize 00001 ; <- $85 - Unused
							!DefaultHPTableSize 00001 ; <- $86 - Wiggler
							!DefaultHPTableSize 00000 ; <- $87 - Lakitu's cloud
							!DefaultHPTableSize 00000 ; <- $88 - Winged cage
							!DefaultHPTableSize 00000 ; <- $89 - Layer 3 Smash
							!DefaultHPTableSize 00000 ; <- $8A - Yoshi's House bird
							!DefaultHPTableSize 00000 ; <- $8B - Puff of smoke from Yoshi's House
							!DefaultHPTableSize 00000 ; <- $8C - Side exit enable
							!DefaultHPTableSize 00000 ; <- $8D - Ghost house exit sign and door
							!DefaultHPTableSize 00000 ; <- $8E - Invisible "Warp Hole"
							!DefaultHPTableSize 00000 ; <- $8F - Scale platforms
							!DefaultHPTableSize 00001 ; <- $90 - Large green gas bubble
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $91 - Chargin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $92 - Splittin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $93 - Bouncin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $94 - Whistlin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $95 - Clappin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $96 - Chargin' Chuck (unused)
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $97 - Puntin' Chuck
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Chucks_HPAmount ; <- $98 - Pitchin' Chuck
							!DefaultHPTableSize 00001 ; <- $99 - Volcano Lotus
							!DefaultHPTableSize 00001 ; <- $9A - Sumo Brother
							!DefaultHPTableSize 00001 ; <- $9B - Hammer Bro.
							!DefaultHPTableSize 00000 ; <- $9C - Hammer Bro. platform
							!DefaultHPTableSize 00000 ; <- $9D - Bubble
							!DefaultHPTableSize 00000 ; <- $9E - Ball 'n' Chain
							!DefaultHPTableSize 00001 ; <- $9F - Banzai Bill
							!DefaultHPTableSize 00001 ; <- $A0 - Bowser
							!DefaultHPTableSize 00001 ; <- $A1 - Bowser's bowling ball
							!DefaultHPTableSize 00001 ; <- $A2 - MechaKoopa
							!DefaultHPTableSize 00000 ; <- $A3 - Rotating gray platform
							!DefaultHPTableSize 00001 ; <- $A4 - Floating spike ball
							!DefaultHPTableSize 00001 ; <- $A5 - Sparky/Fuzzy (wall follow)
							!DefaultHPTableSize 00001 ; <- $A6 - Hothead
							!DefaultHPTableSize 00001 ; <- $A7 - Iggy's ball
							!DefaultHPTableSize 00001 ; <- $A8 - Blargg
							!DefaultHPTableSize 00001 ; <- $A9 - Reznor
							!DefaultHPTableSize 00001 ; <- $AA - Fishbone
							!DefaultHPTableSize !Setting_SpriteHP_VanillaSprite_Rex_HPAmount ; <- $AB - Rex
							!DefaultHPTableSize 00000 ; <- $AC - Wooden spike (down)
							!DefaultHPTableSize 00000 ; <- $AD - Wooden spike (up)
							!DefaultHPTableSize 00001 ; <- $AE - Fishin' Boo
							!DefaultHPTableSize 00001 ; <- $AF - Boo Block
							!DefaultHPTableSize 00001 ; <- $B0 - Reflecting stream of Boo Buddies
							!DefaultHPTableSize 00000 ; <- $B1 - Creating/eating block
							!DefaultHPTableSize 00001 ; <- $B2 - Falling spike
							!DefaultHPTableSize 00000 ; <- $B3 - Bowser statue fireball
							!DefaultHPTableSize 00001 ; <- $B4 - Grinder (ground)
							!DefaultHPTableSize 00001 ; <- $B5 - Falling Podoboo (unused)
							!DefaultHPTableSize 00001 ; <- $B6 - Reflecting Podoboo
							!DefaultHPTableSize 00000 ; <- $B7 - Carrot Top Lift (up-right)
							!DefaultHPTableSize 00000 ; <- $B8 - Carrot Top Lift (up-left)
							!DefaultHPTableSize 00000 ; <- $B9 - Info Box
							!DefaultHPTableSize 00000 ; <- $BA - Timed Lift
							!DefaultHPTableSize 00000 ; <- $BB - Moving castle block
							!DefaultHPTableSize 00001 ; <- $BC - Bowser statue
							!DefaultHPTableSize 00001 ; <- $BD - Sliding Blue Koopa
							!DefaultHPTableSize 00001 ; <- $BE - Swooper
							!DefaultHPTableSize 00001 ; <- $BF - Mega Mole
							!DefaultHPTableSize 00000 ; <- $C0 - Sinking gray platform on lava
							!DefaultHPTableSize 00000 ; <- $C1 - Flying gray turnblocks
							!DefaultHPTableSize 00001 ; <- $C2 - Blurp
							!DefaultHPTableSize 00001 ; <- $C3 - Porcu-Puffer
							!DefaultHPTableSize 00000 ; <- $C4 - Falling gray platform
							!DefaultHPTableSize 00003 ; <- $C5 - Big Boo Boss
							!DefaultHPTableSize 00000 ; <- $C6 - Spotlight/disco ball
							!DefaultHPTableSize 00000 ; <- $C7 - Invisible mushroom
							!DefaultHPTableSize 00000 ; <- $C8 - Light switch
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
							;                    +$00   +$01   +$02   +$03   +$04   +$05   +$06   +$07   +$08   +$09   +$0A   +$0B   +$0C   +$0E   +$0E   +$0F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $00-$0F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $10-$1F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $20-$2F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $30-$3F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $40-$4F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $50-$5F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $60-$6F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $70-$7F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $80-$8F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $90-$9F
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $A0-$AF
							!DefaultHPTableSize 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001, 00001 ; <- Custom sprite numbers $B0-$BF
						endif
		endif
	;Transform when stomped
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_OneShotSprites)
			TransformWhenStomped: 	;>JSL from $01A99B
				;For Winged Koopas at $08-$0C and a winged Galoomba $10
				;This also executes when Dino Rhino turns into Dino Torch
				.ShowHP
					PHA
					%DealFixedDamage(1)
					PLA
				.Restore
					;Restore has to be done towards end due to A being needed.
					if !sa1 == 0
						STA $9E,x
					else
						STA.b (!sprite_num_pointer)
					endif
					LDA !15F6,x
					RTL
			FeatherSuperKoopaInit: ;>JSL from $018531
				.Default1HP
					LDA #$01
					STA !Freeram_SpriteHP_CurrentHPLow,x
					STA !Freeram_SpriteHP_MaxHPLow,x
					if !Setting_SpriteHP_TwoByte
						LDA #$00
						STA !Freeram_SpriteHP_CurrentHPHi,x
						STA !Freeram_SpriteHP_MaxHPHi,x
					endif
				.Restore
					LDA !E4,x	;\Restore code
					AND.b #$10	;/(Even block X position = Feather, and 2 HP)
				.SetHP
					BNE ..NonFeathered
					
					..Feathered
						PHA
						LDA #$02
						STA !Freeram_SpriteHP_CurrentHPLow,x
						STA !Freeram_SpriteHP_MaxHPLow,x
						PLA
					..NonFeathered
					RTL
			ParachuteEnemies: ;>JSL from $01A98E
				.Restore
					LDA #$80
					STA !1540,x
				.ShowHP
					BRA DealNoDamage
	;Enemies that don't get killed at all by stomps, but get changes state. The meter will just simply display
	;without damage
			StompWigglerShowHP: ;>JSL from $02F26B
				.Restore
					LDA #$03
					STA $1DF9|!addr
				.ShowHP
					BRA DealNoDamage	;>Wiggler takes no damage, but still display HP.
			StompDryBonesBonyBeetle: ;>JSL from $01E5FE
				.Restore
					LDA #$FF
					STA !1540,x
					;They crumble, but it's better to assume no damage, much like Super Paper Mario
			DealNoDamage:
				%DealFixedDamage(0)
					RTL
		endif
	;Pokey
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Pokey)
			PokeyInitHP_YoshiHPTable:
				db $03, $05, $05		;>HP amounts based on riding yoshi. Indexed by $187A.
			PokeyInitHP: ;>JML from $018554
				.Restore ;>Y = Riding yoshi flag (for indexing) - #$00 = No, #$01-#$02 = Yes
					STA !C2,x
				.IndexHPBasedOnRidingYoshi
					PHB ;\We are indexing via Y, which cannot have a base address of 24-bits (LDA $xxxxxx,y does not exists)
					PHK ;|Thus we need to adjust the data bank so it reads the table at the correct address.
					PLB ;/
					LDA PokeyInitHP_YoshiHPTable,y
					STA !Freeram_SpriteHP_CurrentHPLow,x
					STA !Freeram_SpriteHP_MaxHPLow,x
					if !Setting_SpriteHP_TwoByte
						LDA #$00
						STA !Freeram_SpriteHP_CurrentHPHi,x
						STA !Freeram_SpriteHP_MaxHPHi,x
					endif
					PLB ;>Restore data bank.
				.BackToSMW
					JML $01857C|!bank
			PokeyLostSegment: ;>JSL from $02B80D
				PHY
				REP #$20
				LDA $00 ;>Prevent sprite flickering bug
				PHA
				SEP #$20
				%DealFixedDamage(0)
				;We are just calling the subroutine for simply switching the meter (dealing 0 damage
				;would skip the animation like attacking an enemy when immune to). We then adjust the
				;HP based on the value of $C2, which tracks the pokey segments. Like I said, because of
				;a bug that causes pokey to not lose a segment but still spawn a segment sprite when a
				;thrown sprite hits the very top of the sprite, this would've caused a desync between
				;HP (HP decreases) and number of segments remaining (no segment lost).
				if and(!Setting_SpriteHP_BarAnimation, !Setting_SpriteHP_BarChangeDelay)
					LDA.b #!Setting_SpriteHP_BarChangeDelay		;\Freeze damage indicator (this makes the bar animation hangs before decreasing towards current HP fill amount)
					STA !Freeram_SpriteHP_BarAnimationTimer		;/
				endif
				.CountSegmentBits
					LDY #$00
					LDA !C2,x
					..Loop
						LSR
						BCC ...Next
						INY
						...Next
							CMP #$00		;>We compare A, not Y, thus CMP #$00 isn't redundant
							BNE ..Loop
					TYA
					STA !Freeram_SpriteHP_CurrentHPLow,x
				REP #$20
				PLA
				STA $00
				SEP #$20
				PLY
				.Restore
					LDA.w $02B829,y
					STA $0D
					RTL
		endif
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, notequal(!Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundNumber, 0))
			PokeyThrownSprSfx: ;JSL from $02B7DB
				LDA.b #!Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundNumber
				STA !Setting_SpriteHP_VanillaSprite_Pokey_Damage_SoundPort
				.Restore
					LDA.w !D8,y
					SEC
					RTL
		endif
	;Failsafe measures to prevent a potential glitch where the HP meter transfers if a sprite the meter is on becomes a
	;free slot ($14C8,x == $00), then a newly spawned sprite spawns on the same sprite slot, at the same frame when
	;smushed.
		if !Setting_SpriteHP_RemoveOrApplyPatch
			SpriteSmushedDespawn: ;>JML from $019AEB
				BNE .ShowSmushedGfx
				.Erase
					STZ !14C8,x
					JSL !SharedSub_HideHPMeterIfSpriteDespawns ;>Hide the HP meter immidiately.
					JML $019AF0|!bank
				.ShowSmushedGfx
					JML $019AF1|!bank
		endif
	;Sprite sinking in lava
		if !Setting_SpriteHP_RemoveOrApplyPatch
			ZeroHPForLava: ;>JML from $019330
				LDA !14C8,x
				CMP #$05
				BEQ .Done		;>Already sinking in lava? Done (it runs every frame while a sprite is sinking, and I cannot allow running this every frame).
				.ZeroHP ;Zero out the HP only on the first frame $14C8 goes from a non-$05 to a $05.
					if !Setting_SpriteHP_TwoByte == 0
						LDA.b #!SpriteHP_MaxHPAndDamageValue
						STA $00
					else
						REP #$20
						LDA.w #!SpriteHP_MaxHPAndDamageValue
						STA $00
						SEP #$20
					endif
					JSL !SharedSub_SpriteHPDamageNoAutoSwitchMeter ;>Enemies are just PRONE to falling in lava, even without the player's input. If they're suiciding, no need for HP meter display unless already damaged by player.
					if !Setting_SpriteHP_VanillaSprite_LavaSink_SoundNumber
						LDA.b #!Setting_SpriteHP_VanillaSprite_LavaSink_SoundNumber
						STA !Setting_SpriteHP_VanillaSprite_LavaSink_SoundPort
					endif
				.Restore
					LDA #$05
					STA !14C8,x
				.Done
					RTL
		endif
	;SubOffScreen modifications
		%VanillaSubOffScrnFreespaceCode(SubOffscreenXBnk1PreventHPMeterTransfer, $01ACA4) ;>JML from $01AC91
		%VanillaSubOffScrnFreespaceCode(SubOffscreenXBnk2PreventHPMeterTransfer, $02D090) ;>JML from $02D07D
		%VanillaSubOffScrnFreespaceCode(SubOffscreenXBnk3PreventHPMeterTransfer, $03B8C2) ;>JML from $03B8AF
		SubOffScrnHandleHPMeter:
			.HandleTotalHPAnimation
				;Plays the bar animation for total HP when enemies despawn via falling off the level
				if and(and(!Setting_SpriteHP_TotalHPMode, !Setting_SpriteHP_BarAnimation), !Setting_SpriteHP_BarChangeDelay)
					LDA !Freeram_SpriteHP_MeterState
					CMP.b #!sprite_slots*2		;\If meter is on specific sprite slot, skip the meter animation entirely
					BCC ..TotalHPAnimationDone	;|since it shall disappear if on a sprite that got off-screen-erased.
					CMP.b #(!sprite_slots*2)+2	;|
					BCS ..TotalHPAnimationDone	;/
					..TotalHPHandler
						LDA !14C8,x			;\If enemy falling down the screen and despawns, don't re-freeze, or to extend
						CMP #$06			;|the damage indicator pause.
						BCC ...SkipFreeze	;/
						...Freeze
							LDA.b #!Setting_SpriteHP_BarChangeDelay		;\Freeze damage indicator (this makes the bar animation hangs before decreasing towards current HP fill amount)
							STA !Freeram_SpriteHP_BarAnimationTimer		;/
						...SkipFreeze
					..TotalHPAnimationDone
				endif
			.CommonRestore
				LDA !14C8,x
				CMP #$08
				BCC ..OffScrKillSprite
				LDY !161A,x
				CPY #$FF
				BEQ ..OffScrKillSprite
				..DeleteSpriteNotPermanently
					if or(!Setting_SpriteHP_PixiDisable255SpritesPerLevel, equal(!Setting_SpriteHP_UsingCustomSprites, 0))
						LDA.b #$00
						STA !1938,y
					else
						PHX
						TYX
						LDA.b #$00
						STA !7FAF00,x
						PLX
					endif
				..OffScrKillSprite
					STZ !14C8,x
			.HideHPMeterImmidiately
				JSL !SharedSub_HideHPMeterIfSpriteDespawns
				RTS
	;Subroutine used by most of the hijacks here
		ZeroOutHPOfOneShotSprites:
			!IsSubroutineUsed_IsKoopaShellEmpty = 1
			;For sprites that should not have HP (blacklisted), simply check if max HP == 0.
			;This code runs when sprites are instantly-killed via vanilla routines.
			;
			;Note: Make sure that $14C8 is not set to #$02 prior to calling this subroutine.
			LDA !Freeram_SpriteHP_MaxHPLow,x
			if !Setting_SpriteHP_TwoByte
				ORA !Freeram_SpriteHP_MaxHPHi,x
			endif
			BEQ .Done
			JSR IsKoopaShellEmpty
			BCS .Done
			.DisplayHPMeterOfOneShotSprites
				LDA.b #!SpriteHP_MaxHPAndDamageValue		;\Treat as the killing blow deals max damage to the sprite
				STA $00						;|The subroutine does the damage and HP meter switching.
				if !Setting_SpriteHP_TwoByte			;|
					LDA.b #!SpriteHP_MaxHPAndDamageValue>>8	;|
					STA $01					;|
				endif						;|
				if !Setting_SpriteHP_DisplayHPOfSMWSprites
					JSL !SharedSub_SpriteHPDamage			;/
				else
					JSL !SharedSub_SpriteHPDamageNoAutoSwitchMeter
				endif
			.Done
			RTS
	;Bosses
		if and(!Setting_SpriteHP_RemoveOrApplyPatch, !Setting_SpriteHP_VanillaSprite_Bosses)
			ReznorIntroFill: ;>JML from $039872
				.IntroFill
					if !Setting_SpriteHP_TotalHPMode == 0
						JSL !SharedSub_SpriteHPIntroEffect
					else
						JSL !SharedSub_SpritesTotalHPIntroEffect
					endif
				.NoUnloadedSprites
					if !Setting_SpriteHP_TotalHPMode
						LDA #$00
						if !Setting_SpriteHP_TotalHPMode == 2
							STA !Freeram_SpriteHP_TotalHPOfUnloadedSprites ;>There is never additional enemies during a Reznor fight yet to spawn.
						endif
						if !Setting_SpriteHP_TwoByte
							if !Setting_SpriteHP_TotalHPMode == 2
								STA !Freeram_SpriteHP_TotalHPOfUnloadedSprites+1 ;\Rid high bytes
							endif
							STA !Freeram_SpriteHP_TotalMaxHP+1               ;/
						endif
						LDA #$04
						STA !Freeram_SpriteHP_TotalMaxHP
					endif
				.Restore
					CPX #$07
					BNE ..CODE_03987E
					JML $039876|!bank
					..CODE_03987E
						JML $03987E|!bank
			if !Setting_SpriteHP_TotalHPMode
				ReznorDeadTotalHPUpdate: ;>JSL from $039ABB
					PHX
					%DealFixedDamage(!SpriteHP_MaxHPAndDamageValue)
					PLX
					.Restore
						LDA #$03
						STA $1DF9|!addr
						RTL
			endif
			if !Setting_SpriteHP_TotalHPMode == 0
				ReznorDeadTransferHPToDying: ;>JSL from $039AF2
					%DealFixedDamage(!SpriteHP_MaxHPAndDamageValue)
					.Restore
						LDA #$C0
						STA !AA,x
						RTL
			endif
			ReznorDefeatedClearHPMeter: ;>JSL from $0398E1
				LDA #$FF
				STA !Freeram_SpriteHP_MeterState
				.Restore
					LDA #$FF
					STA $1493|!addr
					RTL
			DamageBigBooBoss: ;>JSL from $038233
				%IncreaseDamageCounter(!1534, !Setting_SpriteHP_VanillaSprite_BigBooBoss_ThrownItemDamage, !Setting_SpriteHP_VanillaSprite_BigBooBoss_HPAmount)
				.Restore
					LDA #$28
					STA $1DFC|!addr
					RTL
			BigBooBossHitCountToHP: ;>JML from $0380A2
				%ConvertDamageAmountToHP(!1534, !Setting_SpriteHP_VanillaSprite_BigBooBoss_HPAmount)
				%IntroFill(!1594)
				.Restore
					LDA !14C8,x
					CMP #$08
					BNE ..Return0380D4
					JML $0380A6|!bank
					..Return0380D4
						JML $0380D4|!bank
			DamageWendyLemmy: ;>JSL from $03CECB
				%IncreaseDamageCounter(!1534, !Setting_SpriteHP_VanillaSprite_WendyLemmy_StompDamage, !Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount)
				.Restore
					LDA #$28
					STA $1DFC|!addr
					RTL
			WendyLemmyHitCountToHP: ;>JSL from $03CC14
				%ConvertDamageAmountToHP(!1534, !Setting_SpriteHP_VanillaSprite_WendyLemmy_HPAmount)
				.HandleIntroFill
					if !Setting_SpriteHP_BarAnimation
						LDA !Ram_WendyLemmyIntroFlag
						CMP #$25
						BNE ..NoIntroFill
						LDA #$00
						STA !Ram_WendyLemmyIntroFlag
						TXA
						CLC
						ADC.b #!sprite_slots
						STA !Freeram_SpriteHP_MeterState
						LDA #$00
						STA !Freeram_SpriteHP_BarAnimationFill
						if !Setting_SpriteHP_BarChangeDelay
							STA !Freeram_SpriteHP_BarAnimationTimer
						endif
						..NoIntroFill
					else
						LDA !Ram_WendyLemmyIntroFlag
						CMP #$25
						BNE ..NoIntroFill
						LDA #$00
						STA !Ram_WendyLemmyIntroFlag
						TXA
						STA !Freeram_SpriteHP_MeterState
						
						..NoIntroFill
					endif
				.Restore
					PHK				;\JSL-RTS trick.
					PER $0006
					PEA $827E
					JML $03D484|!bank		;>Graphics routines, had to do the JSL-RTS trick because freespace code may be in different banks.
					LDA !14C8,x
				RTL
			FireballDamageLudwigMortonRoy: ;>JSL from $01D3F3
				;Thankfully, there is no delay damage for fireball damage, since the developers
				;programmed damage that makes the boss "flinch" or "stun" would apply damage AFTER
				;the boss "un-stun" itself.
				%IncreaseDamageCounter(!1626, !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_FireballDamage, !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount)
				if !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_Damage_SoundNumber != $00
					LDA.b #!Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_Damage_SoundNumber	;\SFX
					STA !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_Damage_SoundPort		;/
				endif
				RTL
			LudwigMortonRoyHitCountToHP: ;>JSL from $01CDAB
				%ConvertDamageAmountToHP(!1626, !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount)
				%IntroFill(!1510)
				.Restore
					STZ $13FB|!addr
					LDA !1602,x
					RTL
			StompDamageLudwigMortonRoy: ;>JSL from $01D3AB
				%IncreaseDamageCounter(!1626, !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_StompDamage, !Setting_SpriteHP_VanillaSprite_LudwigMortonRoy_HPAmount)
				.Restore
					LDA #$28
					STA $1DFC|!addr
					RTL
			IggyLarryIntroFill: ;>JSL from $01CD56
				JSL !SharedSub_SpriteHPIntroEffect
				.Restore
					JSL $00FCF5|!bank
					RTL
			IggyLarryDeath: ;>JSL from $01FB60
				%DealFixedDamage(!SpriteHP_MaxHPAndDamageValue)
				.Restore
					LDA #$20
					STA $1DFC|!addr
					RTL
			IggyLarryJumped: ;>JSL from $01FCCE
				%DealFixedDamage(0) ;>Make it so when a boss is bounced on, merely show its HP.
				.Restore
					LDA #$28
					STA $1DFC|!addr
					RTL
			IggyLarryHitByFireball: ;>JSL from $01FD40
				%DealFixedDamage(0) ;>Make it so when a boss is hit by fireball, merely show its HP.
				.Restore
					LDA.b #!Setting_SpriteHP_VanillaSprite_IggyLarry_Push_SoundNumber
					STA !Setting_SpriteHP_VanillaSprite_IggyLarry_Push_SoundPort
					RTL
			IggyLarryHitByCape: ;>JML from $01FCBA
				.Restore
					JSL $03B72B|!bank ;>Check for contact between Boss and Mario...
					BCC ..HandleFireball ;>If not, handle fireball and the newly added cape interaction (but this only handles switching the HP meter)
					JML $01FCC0|!bank ;>Return as normal
					
					..HandleFireball
						%JSLRTS($01FD0A|!bank, $018021|!bank)
				.HandleCape
					;Note to self: Iggy/Larry hitbox clipping info is hitbox B.
					;
					;We need the cape hitbox in A (which is custom-written due to $029696 lacking a vertical displacement)
					;The cape hitbox, unlike to most other sprites, is just a ~48x8 px dimension centered on the player.
					;Also note that the player, fireball, and cape hitboxes must be using XY pos relative to the screen,
					;not their level-absolute XY pos.
					LDA $19				;\Not cape, then return
					CMP #$02			;|
					BNE ..Done			;/
					LDA $140D|!addr		;\Needs a Cape + either a spin jump or a cape spin
					ORA $14A6|!addr		;|
					BEQ ..Done			;/
					LDA $7E				;\X position
					SEC					;|
					SBC #$10			;|
					STA $04				;|
					LDA $7F				;|
					SBC #$00			;|
					STA $0A				;/
					LDA $80				;\Y position
					CLC					;|
					ADC #$10			;|
					STA $05				;|
					LDA $81				;|
					ADC #$00			;|
					STA $0B				;/
					LDA #$30			;\Width
					STA $06				;/
					LDA #$08			;\Height
					STA $07				;/
					JSL $03B72B|!bank	;>Check Contact
					BCC ..Done
					..ShowHP
						%DealFixedDamage(0)
					..Done
						JML $01FD4F|!bank
		endif
	if !IsSubroutineUsed_IsKoopaShellEmpty
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		;Checks if the sprite is an empty shell.
		;Output:
		; - Carry: 0 = no, 1 = yes
		;NOTE: This subroutine should be called before writing to $14C8.
		;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			IsKoopaShellEmpty:
				.CheckIfSpriteCustom
					;Is not a custom sprite?
					if !Setting_SpriteHP_UsingCustomSprites
						LDA !7FAB10,x
						AND.b #%00001000
						BNE .No
					endif
				.CheckVanillaSpriteNumber
					;Is vanilla sprite number $04-$07 and $09?
					LDA !9E,x
					CMP #$09 ;>Sprite $DF (in Lunar Magic) is techinically sprite $09, just in a stunned state
					BEQ ..BouncingParakoopa
					CMP #$04
					BCC .No
					CMP.b #$07+1
					BCS .No
					BRA .CheckStatus
					..BouncingParakoopa
						LDA !14C8,x
						CMP #$09
						BCC .No
						BRA .Yes ;>Green bouncing koopas were NEVER a kicked shell with a koopa inside, that's only sprite $04
				.CheckStatus
					;Is a carryable/kicked/carried/falling-off-screen sprite?
					LDA !14C8,x
					CMP #$02
					BEQ ..FallingOffScrn
					CMP #$08		;\Normal state = not empty shell
					BEQ .No			;/
					CMP #$09
					BCC .No
					CMP.b #$0B+1
					BCS .No
					..FallingOffScrn
				.CheckIfKoopaInside
					;Is in a status that have no koopa inside the stunned shell?
					;Note that I did not check RAM $C2 (result of $1540|$1558) because
					;it hasn't been updated yet.
					LDA !1540,x
					ORA !1558,x
					BNE .No
					LDA !187B,x
					BNE .No
				.Yes
					SEC ;>Is an empty shell
					RTS
				.No
					CLC	;>Not an empty shell
					RTS
	endif