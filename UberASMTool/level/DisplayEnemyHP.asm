;Insert this as level.

;This ASM code displays the enemy's HP on the HUD of the most recent enemy the player
;have dealt damage to. If total HP mode is active, then it instead will display the
;HP of all active sprites, plus optionally whatever value stored in RAM defined
;as "!Freeram_SpriteHP_TotalHPOfUnloadedSprites".

incsrc "../SharedSubroutineDefs.asm"
incsrc "../StatusBarDefines.asm"
incsrc "../EnemyHPMeterDefines.asm"
incsrc "../GraphicalBarDefines.asm"
incsrc "../NumberDisplayRoutinesDefines.asm"
table "../ascii.txt"

;Status bar display handler macros
	macro WriteFixedDigitsToLayer3(TileLocation, TileLocationProps)
		if !StatusbarFormat == $01
			LDX.b #(!Setting_SpriteHP_MaxDigits-1)
			-
			LDA.b !Scratchram_16bitHexDecOutput+$04-(!Setting_SpriteHP_MaxDigits-1),x
			STA <TileLocation>,x
			
			if !StatusBar_UsingCustomProperties
				LDA.b #!Setting_SpriteHP_NumericalProp
				STA <TileLocationProps>,x
			endif
			
			DEX
			BPL -
		else
			LDX.b #((!Setting_SpriteHP_MaxDigits-1)*2)
			LDY.b #(!Setting_SpriteHP_MaxDigits-1)
			-
			LDA.w !Scratchram_16bitHexDecOutput+$04-(!Setting_SpriteHP_MaxDigits-1)|!dp,y
			STA <TileLocation>,x
			
			if !StatusBar_UsingCustomProperties
				LDA.b #!Setting_SpriteHP_NumericalProp
				STA <TileLocationProps>,x
			endif
			
			DEY
			DEX #2
			BPL -
		endif
	endmacro
	
	macro WriteAlignedDigitsToLayer3()
		if !StatusbarFormat == $01
			JSL !SharedSub_WriteStringDigitsToHUD
		else
			JSL !SharedSub_WriteStringDigitsToHUDFormat2
		endif
	endmacro
	
	macro WriteTileAddress(TileLocation, PropLocation, PropValue)
		LDA.b #<TileLocation>
		STA $00
		LDA.b #<TileLocation>>>8
		STA $01
		LDA.b #<TileLocation>>>16
		STA $02
		if !StatusBar_UsingCustomProperties != 0
			LDA.b #<PropLocation>
			STA $03
			LDA.b #<PropLocation>>>8
			STA $04
			LDA.b #<PropLocation>>>16
			STA $05
			LDA.b #<PropValue>
			STA $06
		endif
	endmacro
	macro GetHealthDigits8Bit(ValueToDisplay)
			LDA !<ValueToDisplay>
			STA $00
			STZ $01
			JSL !SharedSub_SixteenBitHexDecDivision
	endmacro
	
	macro GetHealthDigits16Bit(ValueToDisplayLo, ValueToDisplayHi)
			LDA !<ValueToDisplayLo>
			STA $00
			LDA !<ValueToDisplayHi>
			STA $01
			JSL !SharedSub_SixteenBitHexDecDivision
	endmacro
	
	macro ConvertToRightAligned()
		if !StatusbarFormat == $01
			JSL !SharedSub_ConvertToRightAligned
		else
			JSL !SharedSub_ConvertToRightAlignedFormat2
		endif
	endmacro

	macro HexDisplay(RamToRead, StatusBarAddress)
		LDA <RamToRead>					;\every 16th number increments the 1st digit (divide by 16).
		LSR #$04					;|
		STA <StatusBarAddress>				;/
		LDA <RamToRead>					;\wrap the rightmost digit to $00~$0F (modulo by 16)
		AND #$0F					;|
		STA <StatusBarAddress>+(1*!StatusbarFormat)	;/
	endmacro

;Pick sprite macros
	macro PickSprite(SpriteNumb, LabelToJump)
		CMP.b #<SpriteNumb>
		BEQ <LabelToJump>
	endmacro
	
	macro PickSprite_Long(SpriteNumb, LabelToJump)
		CMP.b #<SpriteNumb>
		BNE ?+
		JMP <LabelToJump>
		?+
	endmacro
	
	macro PickSprite_Range(SpriteNumbMin, SpriteNumbMax, LabelToJump)
		assert <SpriteNumbMin> <= <SpriteNumbMax>, "blacklisted sprite range's minimum is greater than max."
		CMP.b #clamp(<SpriteNumbMin>, $00, $FF)
		BCC ?+
		if <SpriteNumbMax>+1 < $FF
			CMP.b #<SpriteNumbMax>+1
			BCS ?+
		endif
		JMP <LabelToJump>
		?+
	endmacro
;Enemy names macro
	macro CalculateEnemyNamePos(Label_SpriteNameTable)
		;This calculates what address of a name by its index.
		; NameAddr = Index * !Setting_SpriteHP_EnemyNames_CharLength
		; - Index = Index of which name to use, can be a vanilla sprite number/ID, custom sprite number/ID
		;   or sprite state (like how Koopa Kids' RAM $C2 determines which koopa kid).
		; - NameAddr = 24-bit address, that points to the first character of a name (counting spaces).
		;
		;Input:
		; - A (8-bit): Index/ID of something, used for calculating the address from <Label_SpriteNameTable>.
		;Output:
		; - $00-$02: 24-bit address of the selected name
		;
		if !sa1
			LDY #$00		;\Multiply mode
			STY $2250		;/
			STA $2251		;\Whatever is in the accumulator (SpriteID/KoopaKid $C2 ID)...
			STZ $2252		;/
			LDA.b #!Setting_SpriteHP_EnemyNames_CharLength	;\...Times CharLength
			STA $2253										;|
			STZ $2254										;/>Note that the calculation is performed after the last byte of second multiplicand.
			NOP			;\Wait 5 cycles
			BRA $00		;/
			REP #$20
			LDA $2306	;>Multiplication result
		else
			STA $4202
			LDA.b #!Setting_SpriteHP_EnemyNames_CharLength
			STA $4203
			NOP #4		;>Wait 8 cycles (NOP uses 2 cycles)
			REP #$20
			LDA $4216	;>Multiplication result
		endif
		CLC
		ADC.w #<Label_SpriteNameTable>
		STA $00
		SEP #$20
		LDA #<Label_SpriteNameTable>>>16
		STA $02
	endmacro
	macro PickLevel(LevelNumber, Label_BranchTo)
		CMP.w #<LevelNumber>
		BEQ <Label_BranchTo>
	endmacro
	macro PickLevel_Long(LevelNumber, Label_BranchTo)
		CMP.w #<LevelNumber>
		BNE ?+
		JMP <Label_BranchTo>
		?+
	endmacro
	macro WriteEnemyNameToHUD()
		;Input:
		; $00-$02: 24-bit address containing a table listing out enemy names (must be fixed number of characters on each)
		?WriteName:
		LDY.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)
		LDX.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)*!StatusbarFormat
		?.Loop
			LDA [$00],y
			STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
			?..Next
				DEY
				DEX #!StatusbarFormat
				BPL ?.Loop
	endmacro
load:
	;To ASM hackers, when a sprite is placed in a level so that the player entering the level
	;would immediately load the sprite, the codes are executed in this order:
	;(1) Uberasm tool (UAT)'s level load
	;(2) Pixi's sprite init
	;(3) UAT's level init
	;
	;therefore to clear out garbage data and then have the sprite's init code set its HP,
	;this code needs to be executed under "load" and not "init".
	.ClearHPData
		LDA #$FF								;\Default to not display any HP
		STA !Freeram_SpriteHP_MeterState					;/
		if !Setting_SpriteHP_BarAnimation
			LDA.b #!Setting_SpriteHP_GraphicalBar_TotalPieces	;\Default with the animation fill amount being full.
			STA !Freeram_SpriteHP_BarAnimationFill				;/
			if !Setting_SpriteHP_BarChangeDelay != 0
				LDA.b #!Setting_SpriteHP_BarChangeDelay			;\Default with the delay timer being set
				STA !Freeram_SpriteHP_BarAnimationTimer			;/
			endif
		endif
		LDX.b #!sprite_slots-1
		..Loop
			;This defaults HP for 12 or 22 sprite slots to having 0 HP out of 1 HP (failsafe).
			LDA #$00
			STA !Freeram_SpriteHP_CurrentHPLow,x
			if !Setting_SpriteHP_TwoByte
				STA !Freeram_SpriteHP_CurrentHPHi,x
				STA !Freeram_SpriteHP_MaxHPHi,x
			endif
			LDA #$01
			STA !Freeram_SpriteHP_MaxHPLow,x
			...Next
				DEX
				BPL ..Loop
	RTL
	
main:
	if !sa1
		%invoke_sa1(.RunSA1)
		RTL
		.RunSA1
	endif
	PHB
	PHK
	PLB
	if !Setting_SpriteHP_DebugMode
		.DebugDisplay
			%HexDisplay(!Freeram_SpriteHP_MeterState, !Setting_SpriteHP_DebugDisplayAddrTile)
			LDA !Freeram_SpriteHP_MeterState
			CMP.b #!sprite_slots*2
			BCS ..NotSpriteSlot
			
			..SpriteSlot
				CMP.b #!sprite_slots
				BCC ...Normal
				...IntroFill
					SEC
					SBC.b #!sprite_slots
				...Normal
					STA $00
					%HexDisplay($00, !Setting_SpriteHP_DebugDisplayAddrTile+(3*!StatusbarFormat))
					BRA ..DebugDone
			..NotSpriteSlot
				LDA #$27
				STA !Setting_SpriteHP_DebugDisplayAddrTile+(3*!StatusbarFormat)
				STA !Setting_SpriteHP_DebugDisplayAddrTile+(4*!StatusbarFormat)
			..DebugDone
	endif
	.HPMeterStateCheck
		JSR ClearHPDisplay
			;^Default to blank tiles (may get overritten afterwards to ensure tiles that should disappear will disappear when number
			; string and bar gets shorter without leftover tiles). With the exception of not setting to blank tiles if
			; !Freeram_SpriteHP_MeterState is set to $FD.
		LDA !Freeram_SpriteHP_MeterState
		if !Setting_SpriteHP_BarAnimation == 0
			;With no bar animation, then only 0 to 11 or 0 to 21 are valid
			CMP.b #!sprite_slots
		else
			;LoROM: Index ranging 0 to 11 and 12 to 23 are valid.
			;SA-1: Index ranging from 0 to 21 and 22 to 43 are valid.
			CMP.b #!sprite_slots*2
		endif
		BCC ..IndividualSpritesHPMode							;>Valid range, continue (failsafe)
		if !Setting_SpriteHP_TotalHPMode
			CMP #(!sprite_slots*2)+2
			BCC ..TotalHPMode
		endif
		JMP .Done
		..IndividualSpritesHPMode
			if !Setting_SpriteHP_BarAnimation
				CMP.b #!sprite_slots					;This gets the equivilant sprite slots
				BCC ...NonIntroFillMode
				...IntroFillMode
					SEC
					SBC.b #!sprite_slots
				...NonIntroFillMode
					STA !Scratchram_SpriteHP_SpriteSlotToDisplay
			else
				STA !Scratchram_SpriteHP_SpriteSlotToDisplay
			endif
			TAX
			LDA !Freeram_SpriteHP_CurrentHPLow,x
			STA !Scratchram_GraphicalBar_FillByteTbl
			LDA !Freeram_SpriteHP_MaxHPLow,x
			STA !Scratchram_GraphicalBar_FillByteTbl+2
			if !Setting_SpriteHP_TwoByte == 0
				LDA #$00
				STA !Scratchram_GraphicalBar_FillByteTbl+1
				STA !Scratchram_GraphicalBar_FillByteTbl+3
			else
				LDA !Freeram_SpriteHP_CurrentHPHi,x
				STA !Scratchram_GraphicalBar_FillByteTbl+1
				LDA !Freeram_SpriteHP_MaxHPHi,x
				STA !Scratchram_GraphicalBar_FillByteTbl+3
			endif
		if !Setting_SpriteHP_TotalHPMode
			BRA .CheckIfSpriteStateValid
			..TotalHPMode
				...GetTotalHPOfLoaded
					if !Setting_SpriteHP_TwoByte == 0
						LDA #$00
						STA !Scratchram_GraphicalBar_FillByteTbl+1              ;>Rid high byte
						if !Setting_SpriteHP_TotalHPMode == 2
							LDA !Freeram_SpriteHP_TotalHPOfUnloadedSprites
						endif
						STA !Scratchram_GraphicalBar_FillByteTbl
					else
						REP #$20
						if !Setting_SpriteHP_TotalHPMode == 2
							LDA !Freeram_SpriteHP_TotalHPOfUnloadedSprites      ;>Start with amount of HP of unloaded sprites before adding HPs of the loaded
						else
							LDA #$0000                                          ;>Start at zero and only count what's loaded
						endif
						STA !Scratchram_GraphicalBar_FillByteTbl
						SEP #$20
					endif
					LDX.b #!sprite_slots-1
					....Loop
						LDA !14C8,x
						CMP #$01					;\This is a failsafe so when a spawning indicator turns into an enemy sprite, its $14C8,x == $01
						BEQ .....ValidSpriteState	;/and on that very same frame, !Freeram_SpriteHP_TotalHPOfUnloadedSprites gets deducted. Without this, this frame would've have a net loss of every enemy with $14C8,x == $01.
						CMP #$07					;\$00: No sprite, $02-$06: Various killed states, count that as 0 HP
						BCC .....Next				;/
						CMP #$0C					;\$07-$0B: Alive state
						BCC .....ValidSpriteState	;/
						BRA .....Next				;>Anything else, count as 0 HP.
						.....ValidSpriteState
						JSR CheckForBlacklistedSpritesTotalHP	;\Blacklisted state = 0 HP
						BCS .....Next							;/
						LDA !Freeram_SpriteHP_CurrentHPLow,x
						CLC
						ADC !Scratchram_GraphicalBar_FillByteTbl
						STA !Scratchram_GraphicalBar_FillByteTbl
						if !Setting_SpriteHP_TwoByte
							LDA !Freeram_SpriteHP_CurrentHPHi,x
							ADC !Scratchram_GraphicalBar_FillByteTbl+1
							STA !Scratchram_GraphicalBar_FillByteTbl+1
						endif
						.....Next
							DEX
							BPL ....Loop
					....SetMaxHP
						if !Setting_SpriteHP_TwoByte
							REP #$20
						endif
						LDA !Freeram_SpriteHP_TotalMaxHP
						STA !Scratchram_GraphicalBar_FillByteTbl+2
						if !Setting_SpriteHP_TwoByte
							SEP #$20
						endif
						if !Setting_SpriteHP_TwoByte == 0
							LDA #$00
							STA !Scratchram_GraphicalBar_FillByteTbl+3
						endif
						JML .DisplayNumerical ;>Skip executing the following code related to the meter being on a specific sprite slot.
		endif
	.CheckIfSpriteStateValid
		..DisplayMeter
			LDX !Scratchram_SpriteHP_SpriteSlotToDisplay
			LDA !14C8,x				;\If sprite exists, allow meter to show, otherwise hide it.
			BNE ...Exists			;/
				;^Note: if a sprite status gets set to #$00, and at the same frame, a new sprite spawns on the same slot
				; that have its status set to #$00, the meter could transfer to the newly spawned sprite. A way to prevent
				; that is anytime $14C8,x gets set to 0, clear the meter by executing "JSL !HideHPMeterIfSpriteDespawns".
			...HideHPMeter
				LDA #$FF				;\Hide HP for non-existing sprites, sprites that have HP in certain cases
				STA !Freeram_SpriteHP_MeterState	;/(like before it was turned into a coin from a fireball, or bob-omb exploding)
				JMP .Done
			...Exists
				JSR CheckForBlacklistedSprites
				BCS ...HideHPMeter				;>If sprite becomes a blacklisted state the meter is on, hide the meter
			...DisplayNormally
	.DisplayNumerical
		;After this point:
		; - !Scratchram_GraphicalBar_FillByteTbl (and !Scratchram_GraphicalBar_FillByteTbl+1) are used as scratch RAM to either
		;   hold the amount of either the HP of a selected sprite, or the total HP across many sprites.
		; - !Scratchram_GraphicalBar_FillByteTbl+2 (and !Scratchram_GraphicalBar_FillByteTbl+3) are used as maximum HP for individual
		;   sprites or total maximum HP across multiple sprites
	
		if !Setting_SpriteHP_DisplayNumerical != 0 ;User allow displaying HP numerically
			;Clear the tiles. To prevent leftover "ghost" tiles that should've
			;disappear when the number of digits decreases (so when "10" becomes "9",
			;won't display "90").
			..IndividualSpriteWriteString
			if or(equal(!Setting_SpriteHP_NumericalTextAlignment, 0), equal(!Setting_SpriteHP_NumericalRightAlignedSingleNumber, 1)) ;Fixed digit location
				if !Setting_SpriteHP_TwoByte == 0
					%GetHealthDigits8Bit("Scratchram_GraphicalBar_FillByteTbl")
				else
					%GetHealthDigits16Bit("Scratchram_GraphicalBar_FillByteTbl", "Scratchram_GraphicalBar_FillByteTbl+1")
				endif
			
				JSL !SharedSub_RemoveLeadingZeroes16Bit
				%WriteFixedDigitsToLayer3(!Setting_SpriteHP_Numerical_StatusBarAddrTile, !Setting_SpriteHP_Numerical_StatusBarAddrProp)
			elseif and(greaterequal(!Setting_SpriteHP_NumericalTextAlignment, 1), lessequal(!Setting_SpriteHP_NumericalTextAlignment, 2)) ;left/right aligned
				if !Setting_SpriteHP_TwoByte == 0
					%GetHealthDigits8Bit("Scratchram_GraphicalBar_FillByteTbl")
				else
					%GetHealthDigits16Bit("Scratchram_GraphicalBar_FillByteTbl", "Scratchram_GraphicalBar_FillByteTbl+1")
				endif
				LDX #$00
				JSL !SharedSub_SuppressLeadingZeros
				if !Setting_SpriteHP_DisplayNumerical == 2 ;>Current/Max display
					LDA #!StatusBarSlashCharacterTileNumb
					STA !Scratchram_CharacterTileTable,x
					INX
					if !Setting_SpriteHP_TwoByte == 0
						%GetHealthDigits8Bit("Scratchram_GraphicalBar_FillByteTbl+2")
					else
						%GetHealthDigits16Bit("Scratchram_GraphicalBar_FillByteTbl+2", "Scratchram_GraphicalBar_FillByteTbl+3")
					endif
					JSL !SharedSub_SuppressLeadingZeros
				endif
				if !Setting_SpriteHP_ExcessDigitProt
					CPX.b #(!Setting_SpriteHP_MaxStringLength+1)
					BCS ..TooMuchChar
				endif
				if !Setting_SpriteHP_NumericalTextAlignment == 1
					%WriteTileAddress(!Setting_SpriteHP_Numerical_StatusBarAddrTile, !Setting_SpriteHP_Numerical_StatusBarAddrProp, !Setting_SpriteHP_NumericalProp)
				elseif !Setting_SpriteHP_NumericalTextAlignment == 2
					%WriteTileAddress(!Setting_SpriteHP_NumericalRightAligned_StatusBarAddrTile, !Setting_SpriteHP_NumericalRightAligned_StatusBarAddrProp, !Setting_SpriteHP_NumericalProp)
				endif
				if !Setting_SpriteHP_NumericalTextAlignment == 2 ;Right-aligned
					%ConvertToRightAligned()
				endif
				%WriteAlignedDigitsToLayer3()
				..TooMuchChar
			endif
		endif
	.DisplayGraphicalBar
		if !Setting_SpriteHP_DisplayGraphicalBar
			..HandleTimerAndPreviousHP
				JSL !SharedSub_SetEnemyHPBarAttributes
				LDX !Scratchram_SpriteHP_SpriteSlotToDisplay
				PHX
				if !Setting_SpriteHP_BarFillRoundDirection == 0
					JSL !SharedSub_CalculateGraphicalBarPercentage
				elseif !Setting_SpriteHP_BarFillRoundDirection == 1
					JSL !SharedSub_CalculateGraphicalBarPercentageRoundDown
				elseif !Setting_SpriteHP_BarFillRoundDirection == 2
					JSL !SharedSub_CalculateGraphicalBarPercentageRoundUp
				endif
				;$00~$01 = percentage, Y = rounding 0 or 100 state
				if !Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull == 1
					JSL !SharedSub_GraphicalBarRoundAwayEmpty
				elseif !Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull == 2
					JSL !SharedSub_GraphicalBarRoundAwayFull
				elseif !Setting_SpriteHP_GraphicalBar_RoundAwayEmptyFull == 3
					JSL !SharedSub_GraphicalBarRoundAwayEmptyFull
				endif
				PLX
				if !Setting_SpriteHP_BarAnimation
					if !Setting_SpriteHP_BarChangeDelay
						LDA !Freeram_SpriteHP_BarAnimationTimer
						BEQ ...TimerEnded
						DEC
						STA !Freeram_SpriteHP_BarAnimationTimer
						...TimerEnded
					endif
					
					LDA $00							;>Fill amount of current HP
					CMP !Freeram_SpriteHP_BarAnimationFill			;>Fill amount of previous HP prior damage/recovery
					BNE +
					JMP ...PreviousAndCurrentHPEqual
					+
					BCS +
					JMP ...FillDown
					+
					...FillUp
						LDA #$FF
						STA $40FFFF
						if and(notequal(!Setting_SpriteHP_FillDelayFrames, 0), less(!Setting_SpriteHP_BarFillUpPerFrame, 2))
							LDA $13
							AND.b #!Setting_SpriteHP_FillDelayFrames
							BNE ....ShowFilllingUp
						endif
						if and(notequal(!Setting_SpriteHP_ShowHealedTransparent, 0), notequal(!Setting_SpriteHP_BarChangeDelay, 0))
							LDA !Freeram_SpriteHP_MeterState
							CMP.b #!sprite_slots
							BCC ....AllowFillUpPause			;>For normal sprites outside intro-fill, show healing animation with a puse
							CMP.b #(!sprite_slots*2)
							BCC ....IncreaseFill				;>No pause delays if IntroFill is active
							BEQ ....AllowFillUpPause			;>For total HP mode outside intro-fill, allow pause
							BRA ....IncreaseFill				;>Increase fill for total HP introfill or any other states
							
							....AllowFillUpPause
								LDA !Freeram_SpriteHP_BarAnimationTimer	;\If pause timer not expired,
								BNE ....ShowFilllingUp					;/don't increase fill (pausing it)
						endif
						....IncreaseFill
							LDA !Freeram_SpriteHP_BarAnimationFill
							if !Setting_SpriteHP_BarFillUpPerFrame >= 2
								CLC
								ADC.b #!Setting_SpriteHP_BarFillUpPerFrame
								BCS .....IncrementPast
								CMP $00
								BCC .....Increment
								
								.....IncrementPast
									LDA $00
									STA !Freeram_SpriteHP_BarAnimationFill
									BRA ....ShowFilllingUp
								.....Increment
									STA !Freeram_SpriteHP_BarAnimationFill
							else
								INC
								STA !Freeram_SpriteHP_BarAnimationFill
							endif
						....ShowFilllingUp
							.....TerminateIntroFillIfAtCurrentHP
								;If introfill fill reaches or exceeds current HP fill amount,
								;end the introfill.
								LDA !Freeram_SpriteHP_MeterState
								CMP.b #!sprite_slots
								BCC ......TerminateDone					;>If normal (0 to !sprite_slots-1), skip
								CMP.b #(!sprite_slots*2)
								BCC ......CheckIfAnimationReached
								BEQ ......TerminateDone
								......CheckIfAnimationReached
									LDA !Freeram_SpriteHP_BarAnimationFill	;\Check if fill animation reach/exceeds current HP fill
									CMP $00									;|
									BCC ......TerminateDone					;/
								
								......Terminate
									LDA !Freeram_SpriteHP_MeterState
									if !Setting_SpriteHP_TotalHPMode
										CMP.b #!sprite_slots*2  ;>Total HP, main mode.
										BEQ ......TerminateDone
										CMP.b #(!sprite_slots*2)+1   ;>Total HP, introfill
										BEQ .......TotalHPTerminate
									endif
									.......RegularSpriteTerminate
										SEC									;\Convert intro fill sprite slot numbers to regular sprite slot numbers
										SBC.b #!sprite_slots				;|
										STA !Freeram_SpriteHP_MeterState	;/
									if !Setting_SpriteHP_TotalHPMode
										JMP ...AnimationDone
											;^Since animation fill and current HP fill the same, rapid flicker is not needed, and this avoids a possible 1-frame heal SFX
										.......TotalHPTerminate
											DEC A								;\Convert to regular total HP mode
											STA !Freeram_SpriteHP_MeterState	;/
											JMP ...AnimationDone
									endif
								......TerminateDone
							if !Setting_SpriteHP_ShowHealedTransparent
								LDA !Freeram_SpriteHP_MeterState
								CMP.b #!sprite_slots
								BCC .....AllowTransperent
								CMP.b #(!sprite_slots*2)
								BCC .....IntroFill
								BEQ .....AllowTransperent
								BRA .....IntroFill
								
								.....AllowTransperent
									LDA $13						;\On odd frames, show current HP fill
									AND.b #%00000001			;|
									BNE .....FillSoundEffect	;/
								.....IntroFill
							endif
							LDA !Freeram_SpriteHP_BarAnimationFill		;\Show animation fill.
							STA $00										;/
							.....FillSoundEffect
								if !Setting_IsBarFillSFXUsed
									LDA $13D4|!addr								;\Don't play SFX when:
									if !Setting_SpriteHP_BarChangeDelay			;| - Game is paused
										ORA !Freeram_SpriteHP_BarAnimationTimer	;| - Fill is paused in a filling animation
									endif										;|
									BNE ......NoSfx								;/
									LDA $13							;\Skip playing SFX on odd frames
									AND.b #%00000001				;|(playing SFX every frame causes SFX to be
									BNE ......NoSfx					;/overwritten if other SFX plays on same channel)
									if !Setting_IsBarSameFillSFXUsed == 0
										;User enters different sound effects for introfill and healing
										LDA !Freeram_SpriteHP_MeterState
										CMP.b #!sprite_slots
										BCC ......SFXHeal			;>Normal mode
										CMP.b #(!sprite_slots*2)
										BCC ......SFXIntroFill		;>Normal mode, Intro-fill
										BEQ ......SFXHeal			;>Total HP mode
										CMP.b #(!sprite_slots*2)+1
										BEQ ......SFXIntroFill		;>Total HP mode, intro fill
										BRA ......NoSfx				;>Failsafe
									endif
									......SFXIntroFill
										if !Setting_SpriteHP_BarIntroFillSFXNumb != 0
											LDA.b #!Setting_SpriteHP_BarIntroFillSFXNumb
											STA !Setting_SpriteHP_BarIntroFillSFXPort
										endif
										if and(equal(!Setting_IsBarSameFillSFXUsed, 0), notequal(!Setting_SpriteHP_BarHealSFXNumb, 0))
											BRA ......NoSfx
											......SFXHeal
												LDA.b #!Setting_SpriteHP_BarHealSFXNumb
												STA !Setting_SpriteHP_BarHealSFXPort
										endif
									......NoSfx
								endif
								JMP ...AnimationDone
					...FillDown
						....TerminateIntroFill
							;This is if you damage the sprite so that the current HP fill amount jumps to below
							;the fill amount during an IntroFill, would immediately terminate the IntroFill.
							;Without this, if the sprite heals, would not show the healing indicator of the bar
							;on the first time.
							LDA !Freeram_SpriteHP_MeterState
							CMP.b #!sprite_slots
							BCC .....AlreadyTerminated
							if !Setting_SpriteHP_TotalHPMode
								CMP.b #!sprite_slots*2
								BCC .....ConvertIntroFillSlotsToRegularSlots		;>Is intro-fill of the sprite slots
								BEQ .....AlreadyTerminated							;>Total HP mode (not the intro-fill version)
								CMP.b #(!sprite_slots*2)+2
								BCC .....ConvertTotalModeIntroFillToJustTotalMode	;>Total HP mode Intro-fill
							endif
							.....ConvertIntroFillSlotsToRegularSlots
								SEC
								SBC.b #!sprite_slots
								BRA .....Write
							.....ConvertTotalModeIntroFillToJustTotalMode
								DEC A
							.....Write
								STA !Freeram_SpriteHP_MeterState
							.....AlreadyTerminated
						if and(notequal(!Setting_SpriteHP_EmptyDelayFrames, 0), less(!Setting_SpriteHP_BarEmptyPerFrame, 2)) ;User opted for decreasing fill by 1 or less per frame.
							LDA $13							;\Decrement every 2^n frames
							AND.b #!Setting_SpriteHP_EmptyDelayFrames		;|
							if !Setting_SpriteHP_BarChangeDelay != 0
								ORA !Setting_SpriteHP_BarEmptyPerFrame		;|>Freeze if timer still active
							endif
							BNE ....TransperentAnimation				;/>If odd frame, display alternating frames of HP.
						else
							if !Setting_SpriteHP_BarChangeDelay != 0
								LDA !Freeram_SpriteHP_BarAnimationTimer
								BNE ....TransperentAnimation
							endif
						endif
						....DecreaseFill
							if !Setting_SpriteHP_BarEmptyPerFrame >= 2
								LDA !Freeram_SpriteHP_BarAnimationFill		;\Decrement fill
								SEC						;|
								SBC.b #!Setting_SpriteHP_BarEmptyPerFrame	;/
								BCC .....Underflow				;>Underflow check
								CMP $00						;\Check if record decrements past the current HP.
								BCS .....Decrement				;/
								
								.....Underflow
									LDA $00						;\Set record to current if it did goes past.
									STA !Freeram_SpriteHP_BarAnimationFill		;/
									BRA ...AnimationDone
								
								.....Decrement
									STA !Freeram_SpriteHP_BarAnimationFill		;>And set the subtracted value to record
									BRA ....TransperentAnimation
							else
								LDA !Freeram_SpriteHP_BarAnimationFill		;\Decrement by 1
								DEC						;|
								STA !Freeram_SpriteHP_BarAnimationFill		;/
							endif
						....TransperentAnimation
							if !Setting_SpriteHP_ShowDamageTransperent != 0
								LDA $13					;\Alternating frames
								AND.b #%00000001			;/
								BNE ...AnimationDone			;>If odd frame, display current HP.
							endif
							LDA !Freeram_SpriteHP_BarAnimationFill		;\Otherwise if even, display previous HP
							STA $00						;/
					...PreviousAndCurrentHPEqual
					...AnimationDone
					
				endif
				JSL !SharedSub_GraphicalBarSplitFill
				STZ $00									;>Set graphics mode to level layer 3
				JSL !SharedSub_ConvertBarFillAmountToTiles
				if !Setting_SpriteHP_BarExtendLeft == 0
					LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrTile
					STA $00
					LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrTile>>8
					STA $01
					LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrTile>>16
					STA $02
				else
					LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrTile
					STA $00
					LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrTile>>8
					STA $01
					LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrTile>>16
					STA $02
				endif
				if !StatusBar_UsingCustomProperties != 0
					if !Setting_SpriteHP_BarExtendLeft == 0
						LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrProp
						STA $03
						LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrProp>>8
						STA $04
						LDA.b #!Setting_SpriteHP_GraphicalBar_StatusBarAddrProp>>16
						STA $05
					else
						LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrProp
						STA $03
						LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrProp>>8
						STA $04
						LDA.b #!Setting_SpriteHP_GraphicalBarExtendLeft_StatusBarAddrProp>>16
						STA $05
						if !StatusbarFormat == $01
							JSL !SharedSub_GraphicalBarExtendLeft
						else
							JSL !SharedSub_GraphicalBarExtendLeftFormat2
						endif
					endif
					if !Setting_SpriteHP_LeftwardsBar == 0
						LDA.b #!Setting_SpriteHP_GraphicalBarProp
					else
						LDA.b #(!Setting_SpriteHP_GraphicalBarProp|(!Setting_SpriteHP_LeftwardsBar<<6))
					endif
					STA $06
				endif
				if !Setting_SpriteHP_LeftwardsBar == 0
					if !StatusbarFormat == $01
						JSL !SharedSub_WriteBarToHUD
					else
						JSL !SharedSub_WriteBarToHUDFormat2
					endif
				else
					if !StatusbarFormat == $01
						JSL !SharedSub_WriteBarToHUDLeftwards
					else
						JSL !SharedSub_WriteBarToHUDLeftwardsFormat2
					endif
				endif
		endif
	.ShowName
		if !Setting_SpriteHP_ShowName
			JSR DisplayEnemyNames
		endif
	.Done
	PLB
	RTL
	ClearHPDisplay:
		LDA !Freeram_SpriteHP_MeterState
		CMP.b #(!sprite_slots*2)+2
		BCC .ClearEveryFrame
		CMP #$FF
		BEQ .ClearEveryFrame
		CMP #$FE
		BEQ .ClearItselfOnlyOnce
		CMP #$FD
		BEQ .AlreadyClearedOnce
		
		.ClearItselfOnlyOnce
			LDA #$FD
			STA !Freeram_SpriteHP_MeterState
		.ClearEveryFrame
		
		.ClearNumerical
			if !Setting_SpriteHP_DisplayNumerical
				LDX.b #(!Setting_SpriteHP_MaxStringLength-1)*!StatusbarFormat	;>2 !Setting_SpriteHP_MaxDigits due to 2 numbers displayed, plus 1 because of the "/" symbol.
				..Loop
					LDA #!StatusBarBlankTile
					if or(less(!Setting_SpriteHP_NumericalTextAlignment, 2), !Setting_SpriteHP_NumericalRightAlignedSingleNumber)
						STA !Setting_SpriteHP_Numerical_StatusBarAddrTile,x
					elseif !Setting_SpriteHP_NumericalTextAlignment == 2
						STA !Setting_SpriteHP_NumericalRightAligned_StatusBarAddrTile-((!Setting_SpriteHP_MaxStringLength-1)*!StatusbarFormat),x
					endif
					if !StatusBar_UsingCustomProperties != 0
						LDA.b #!Setting_SpriteHP_NumericalProp
						if or(less(!Setting_SpriteHP_NumericalTextAlignment, 2), !Setting_SpriteHP_NumericalRightAlignedSingleNumber)
							STA !Setting_SpriteHP_Numerical_StatusBarAddrProp,x
						elseif !Setting_SpriteHP_NumericalTextAlignment == 2
							STA !Setting_SpriteHP_NumericalRightAligned_StatusBarAddrProp-((!Setting_SpriteHP_MaxStringLength-1)*!StatusbarFormat),x
						endif
					endif
					...Next
						DEX #!StatusbarFormat
						BPL ..Loop
			endif
		.ClearGraphicalBar
			if !Setting_SpriteHP_DisplayGraphicalBar
				if !Setting_SpriteHP_GraphicalBar_VariableMiddleLength == 0
					LDX.b #(!Setting_SpriteHP_GraphicalBar_TotalTiles-1)*!StatusbarFormat
				else
					LDX.b #(!Setting_SpriteHP_GraphicalBar_TotalTilesVariableLengthMax-1)*!StatusbarFormat
				endif
				..Loop
					LDA.b #!StatusBarBlankTile
					if !Setting_SpriteHP_LeftwardsBar == 0
						STA !Setting_SpriteHP_GraphicalBar_StatusBarAddrTile,x
					else
						STA !Setting_SpriteHP_GraphicalBarExtendLeftClear_StatusBarAddrTile,x
					endif
					LDA.b #!Setting_SpriteHP_GraphicalBarProp
					if !Setting_SpriteHP_LeftwardsBar == 0
						STA !Setting_SpriteHP_GraphicalBar_StatusBarAddrProp,x
					else
						STA !Setting_SpriteHP_GraphicalBarExtendLeftClear_StatusBarAddrProp,x
					endif
					...Next
						DEX #!StatusbarFormat
						BPL ..Loop
			endif
		.ClearEnemyName
			if !Setting_SpriteHP_ShowName
				LDX.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)*!StatusbarFormat
				..Loop
					LDA.b #!StatusBarBlankTile
					STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
					if !StatusBar_UsingCustomProperties
						LDA.b #!Setting_SpriteHP_EnemyNamesProp
						STA !Setting_SpriteHP_EnemyNames_StatusBarAddrProp,x
					endif
				...Next
					DEX #!StatusbarFormat
					BPL ..Loop
				
			endif
		.AlreadyClearedOnce
		.Done
			RTS
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Check for conditionally-blacklisted sprites.
;
;This subroutine is used to prevent showing HP of sprites that shouldn't use the
;HP system based on its state or it changing to another sprite. This runs every
;frame while the meter is active, and espically so during total HP mode. If it's
;a sprite that is blacklisted reguardless of its state, then don't include it
;here but instead, open "EnemyHPValues/EnemyInitHPs.asm", and a table labeled
;".DefaultSMWSprHP" or ".DefaultCustSprHP", set its default HP value to "00000".
;
;Notes:
;
; - This code runs at the beginning of each frame, not during sprite code
;   processing. For example, reading $14C8,x here, on the frame the player kills
;   the sprite with a spinjump will obtain a value of $04 (killed with spinjump)
;   rather than the value it was before the player kills it.
;
;To add a sprite number here you wish not to show/use the HP system based on its
;state, the syntax is:
; - %PickSprite(SpriteNumber, Label)
; - %PickSprite_Long(SpriteNumber, Label)
;    ;^Use this instead of "PickSprite" if you have
;    ; branch-out-of-bounds issues.
; - %PickSprite_Range(SpriteNumberMin, SpriteNumberMax, Label)
;    ;^Use this if you have consecutive values of blacklisted sprite numbers.
;    ; This is automatically immune to branch-out-of-bounds errors.
;Legend:
; - SpriteNumber is obvious (enter $xx where xx is the hexadecimal value of the
;   sprite number), including the min and max variants.
; - Label is a label that specifies a jump if equal to or in between min and
;   max. Oftentimes you can just branch to "..Blacklisted", or for conditionally
;   blacklisted sprites, add your own label and code for checking the state of
;   the sprite.
;
;Input:
; - X: Sprite slot to check
;Output:
; - Carry:
; -- Clear (0): if it should be allowed to show HP of it.
; -- Set (1): if it should not be allowed to show HP.
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	CheckForBlacklistedSprites:
		LDA !Freeram_SpriteHP_MaxHPLow,x		;\This is a failsafe if some faulty code runs
		if !Setting_SpriteHP_TwoByte			;|that would attempt to set the HP meter to
			ORA !Freeram_SpriteHP_MaxHPHi,x		;|be on an always-blacklisted sprite with 0
		endif									;|max HP (set by HPSystemForSMWSprites.asm),
		BNE .HasValidHP							;|would just hide the meter. Also prevents
		SEC										;|a division by zero when calculating fill
		RTS										;/amount in bar.
		
		.HasValidHP
		
		if !Setting_SpriteHP_UsingCustomSprites
			LDA !7FAB10,x			;\If sprite is custom, allow display
			AND.b #%00001000		;/(can be overridden within sprite code to not display)
			BNE .CustomSprite		;>For custom sprites, you'll need to edit the custom sprite's code.
		endif
		.VanillaSprite
			LDA !9E,x
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Here is the conditionally-blacklisted vanilla sprite numbers.
			;Most sprites that don't get damaged doesn't even call
			;such subroutines, thus they don't need to be listed here,
			;except for total HP mode (see ".CheckForBlacklistedSpritesTotalHP").
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				%PickSprite($0D, ..BobOmb) ;>Bobomb (blacklisted if its an explosion)
				%PickSprite_Range($04, $07, ..KoopasAndEmptyShell) ;>Determine if the koopa shell is empty or not.
				%PickSprite($09, ..WingedBouncingKoopa) ;>Sprite $DF is techinically sprite $09, just in a stunned state
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Keep this here (other than listed is allowed by default)
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					..Allowed
						CLC
						RTS
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
			;Custom handler for conditionally-blacklisted vanilla sprites here.
			;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				..BobOmb
					LDA !1534,x
					BNE ..Blacklisted	;>If its an explosion, it's blacklisted
					CLC
					RTS
				..KoopasAndEmptyShell ;>Blacklist the sprite if its an empty shell.
					LDA !187B,x		;\This code handles displaying the HP meter if the player performs a "portable disco shell" glitch,
					BNE ..Allowed	;/then later the shell is kicked (By player or shell-less blue koopa), and jumps on this supposedly empty shell.
				..WingedBouncingKoopa
					JSR CheckIfShellEmpty
					BCS ..Blacklisted
					CLC
					RTS
				..Blacklisted
					SEC
					RTS
		if !Setting_SpriteHP_UsingCustomSprites
			.CustomSprite
				LDA !7FAB9E,x
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Here is the conditionally-blacklisted for custom sprite numbers
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				
				
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					;Keep this here (other than listed is allowed by default)
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
						..Allowed
							CLC
							RTS
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Custom handler for conditionally blacklisted custom sprites here.
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					..Blacklisted
						SEC
						RTS
		endif
	CheckIfShellEmpty:
		;Since the sprite numbers and custom flags are already checked, we only need $14C8, $1540, $1558, and $187B to identify if it's a empty shell.
		LDA !14C8,x
		CMP #$02
		BEQ .KoopaInside
			;^This is a "maybe" state, since it happens after its $14C8,x set to #$02 ($14C8,x could be any value prior). It is up to the code from the patch to
			;determine should the HP meter to show HP of this sprite.
		CMP #$07
		BEQ .InYoshiMouth
			;^When a koopa inside its shell in yoshi's mouth, its stun timer still runs, and when the timer expire, they get deleted in their shells inside yoshi's mouth.
			; That explains why holding a koopa-in-shell (after stunning it with a quake, bounce block, or cape spin) in yoshi's mouth, that the meter could disappear
			; some time later.
		CMP #$0A
		BEQ .Kicked
			;^When a koopa-in-shell is kicked, timer that expired are ignored. At this point $C2 is the only and reliable way to check if koopa is inside ($C2 != #$00)
		CMP #$0B
		BEQ .Carried
		BRA .KoopaInside
		.InYoshiMouth
		.Carried
		LDA !187B,x			;\Check if disco shell
		BNE .KoopaInside	;/
		;Is in a status that have no koopa inside the stunned shell?
		;Note that I did not check RAM $C2 (result of $1540|$1558) because
		;it hasn't been updated yet (just in case).
			LDA !1540,x
			ORA !1558,x
			BNE .KoopaInside
		BRA .IsEmptyShell
		.Kicked
			LDA !C2,x
			BNE .KoopaInside
		.IsEmptyShell
			;Empty shell (don't allow showing health meter)
			SEC
			RTS
		.KoopaInside
			;Koopa inside (entitle showing health meter)
			CLC
			RTS
if !Setting_SpriteHP_TotalHPMode
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Check for conditionally blacklisted sprites, for total HP mode
	;Same as before.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		CheckForBlacklistedSpritesTotalHP:
			if !Setting_SpriteHP_UsingCustomSprites
				LDA !7FAB10,x			;\If sprite is custom, allow display
				AND.b #%00001000		;/(can be overridden within sprite code to not display)
				BNE .CustomSprite		;>For custom sprites, you'll need to edit the custom sprite's code.
			endif
			.VanillaSprite
				LDA !9E,x
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Here is the blacklist for vanilla sprite numbers.
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					%PickSprite($0D, ..Blacklisted) ;>Bobomb (blacklisted if its an explosion, or as a summoned sprite)
					
					
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					;Keep this here (other than listed is allowed by default)
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
						..Allowed
							CLC
							RTS
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
				;Custom handler for conditionally blacklisted sprites here.
				;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					..Blacklisted
						SEC
						RTS
			if !Setting_SpriteHP_UsingCustomSprites
				.CustomSprite
					LDA !7FAB9E,x
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					;Here is the blacklist for custom sprite numbers
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					
						;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
						;Keep this here (other than listed is allowed by default)
						;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
							..Allowed
								CLC
								RTS
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
					;Custom handler for conditionally blacklisted custom sprites here.
					;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
						..Blacklisted
							SEC
							RTS
			endif
endif
if !Setting_SpriteHP_ShowName
	DisplayEnemyNames:
		;Obtain enemy names to write on the HUD
		;
		;Calculation: NameStartAddr = (SpriteID * !Setting_SpriteHP_EnemyNames_CharLength) + TableAddr
		;
		;NameStartAddr = The starting address of the first character of the enemy's name
		;SpriteID = Sprite number
		;TableAddr = The address of EnemyNamesTableVanilla and/or EnemyNamesTableCustom
		JSL !SharedSub_SpriteHPGetSlotIndex
		LDX !Scratchram_SpriteHP_SpriteSlotToDisplay
		CMP.b #!sprite_slots
		if !Setting_SpriteHP_TotalHPMode
			BCC .IndividualSprites
			.TotalHP
				;Total HP enemy names handler. This displays a custom name based on what specific level number the level is loaded.
				if !Setting_SpriteHP_VanillaSprite_Bosses
					..CheckLevelNumbers
						;Note that this checks on the LEVEL NUMBER to determine a name to use for total HP.
						REP #$20
						LDA $010B|!addr
						;Insert your list of custom names for total HP here.
						;Syntax:
						; - %PickLevel($xxxx, BranchLabelIfMatches)
						;
						;Branch out of bounds? Use this instead:
						; - %PickLevel_Long($xxxx, BranchLabelIfMatches)
							%PickLevel($00D5, ...ReznorLevel) ;\Reznor levels (not sure why SMW had duplicate levels)
							%PickLevel($00DF, ...ReznorLevel) ;|If you relocate, delete, or add a reznor level, this
							%PickLevel($00E2, ...ReznorLevel) ;|list needs to be edited to reflect it.
							%PickLevel($01DE, ...ReznorLevel) ;/
						;Don't touch unless you know what you're doing
						;This is the default name if it's a level not listed
							SEP #$20
							...DefaultTotalHPName
								SEP #$20
								LDX.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)*!StatusbarFormat
								LDY.b #!Setting_SpriteHP_EnemyNames_CharLength-1
								....Loop
									LDA.w EnemyNamesTableVanilla_AmbushName,y ;>LDA $xxxxxx,y does not exists.
									STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
									.....Next
										DEY
										DEX #!StatusbarFormat
										BPL ....Loop
								RTS
							RTS
						;Insert your custom code to write a custom name here.
						;NOTE: A is 16-bit here since it needs to check the 16-bit level numbers.
							...ReznorLevel
								SEP #$20
								LDX.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)*!StatusbarFormat
								LDY.b #!Setting_SpriteHP_EnemyNames_CharLength-1
								....Loop
									LDA.w EnemyNamesTableVanilla_ReznorName,y ;>LDA $xxxxxx,y does not exists.
									STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
									.....Next
										DEY
										DEX #!StatusbarFormat
										BPL ....Loop
								RTS
				endif
		else
			BCS .Done
		endif
		.IndividualSprites
			if !Setting_SpriteHP_UsingCustomSprites
				.CheckIfSpriteIsCustom
					LDA !7FAB10,x
					AND.b #%00001000
					BEQ .VanillaSpriteNames
					
				.CustomSpriteNames
					LDA !7FAB9E,x
						;Custom sprite alt name list here.
						;
						;If you have custom sprites here that have alternative names,
						;much like SMW's sprite $A5 (Surface-guided Sparky/Fuzzy) or
						;the sprite $29 (koopa kids), add:
						;
						;   %PickSprite(SpriteNumber, LabelAltNameHandler)
						;
						;The meanings of words are:
						; - SpriteNumber is the sprite ID ($xx if you want hex numbers).
						; - LabelAltNameHandler is a label to a code placed preferably
						;   under the comment "Alternative enemy names handler" to
						;   handle special conditions (see how it handles Sparky/Fuzzy
						;   and Koopa Kids).
						;And if you have branch-out-of-bounds issues, use this instead:
						;
						;   %PickSprite_Long(SpriteNumber, LabelAltNameHandler)
						
					;Don't remove anything below here unless you know what you're doing
						%CalculateEnemyNamePos(EnemyNamesTableCustom)
						BRA .WriteName
			endif
			.VanillaSpriteNames
				LDA !9E,x
					;Vanilla sprite alt name list here. Same setup as ".CustomSpriteNames".
						if !Setting_SpriteHP_VanillaSprite_Bosses
							%PickSprite($29, .KoopaKids)
						endif
						%PickSprite($A5, .SparkyFuzzy)
					;Don't remove anything below here unless you know what you're doing
						%CalculateEnemyNamePos(EnemyNamesTableVanilla) ;>Get address of a name for $00-$02
		.WriteName
			%WriteEnemyNameToHUD()
		.Done
		RTS
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Alternative enemy names handler
	;Place alternative sprite name handlers here. Must end with an RTS.
	;The name table here must follow the same rules as EnemyNamesTableVanilla/EnemyNamesTableCustom
	;(see comments there).
	;
	;The program enters here with X register being the current sprite slot is on, alternatively
	;you can use !Scratchram_SpriteHP_SpriteSlotToDisplay should you overwrite the X register.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
		.SparkyFuzzy
			LDY.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)
			LDX.b #(!Setting_SpriteHP_EnemyNames_CharLength-1)*!StatusbarFormat
			LDA $192B|!addr ;>This is the Sprite GFX setting from the level header.
			CMP #$01
				;^NOTE: This uses GFX header (purple poison mushroom in LM) to determine should it say "FUZZY" or "SPARKY"
				; it correlates to the leftmost number seen in LM, ranging from $00-$0F at the time of writing this. $01
				; correlates to "castle" graphics, which SP3 will use slot $12, which contains the Sparky graphics. $02
				; correlates to "mushroom" graphics, which SP4 will use slot $05, which contains the Fuzzy graphics. If
				; you need to use "Super GFX Bypass", the sprite may use one or the other incorrectly, and you may need to
				; edit this code so that it doesn't call a Fuzzy a Sparky or vice versa.
			BEQ ..Sparky
			..Fuzzy
				...Loop
					LDA EnemyNamesTableVanilla_FuzzyName,y
					STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
					DEY
					DEX #!StatusbarFormat
					BPL ...Loop
				RTS
			..Sparky
				...Loop
					LDA ..SparkyName,y
					STA !Setting_SpriteHP_EnemyNames_StatusBarAddrTile,x
					DEY
					DEX #!StatusbarFormat
					BPL ...Loop
				RTS
			..SparkyName
				if !Setting_SpriteHP_ShowName == 1
					db "SPARKY        "
				else
					db "        SPARKY"
				endif
		if !Setting_SpriteHP_VanillaSprite_Bosses
			.KoopaKids
				LDA !C2,x
					;^!C2 holds which koopa kid it is:
					; - $00 = Morton
					; - $01 = Roy
					; - $02 = Ludwig
					; - $03 = Iggy
					; - $04 = Larry
					; - $05 = Lemmy
					; - $06 = Wendy
				%CalculateEnemyNamePos(..KoopaKidsNames)
				%WriteEnemyNameToHUD()
				RTS
			..KoopaKidsNames
				if !Setting_SpriteHP_ShowName == 1
					db "MORTON        " ; $00
					db "ROY           " ; $01
					db "LUDWIG        " ; $02
					db "IGGY          " ; $03
					db "LARRY         " ; $04
					db "LEMMY         " ; $05
					db "WENDY         " ; $06
				else
					db "        MORTON" ; $00
					db "           ROY" ; $01
					db "        LUDWIG" ; $02
					db "          IGGY" ; $03
					db "         LARRY" ; $04
					db "         LEMMY" ; $05
					db "         WENDY" ; $06
				endif
		endif
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	;Main enemy names table
	;Rules:
	; - A number set by define "!Setting_SpriteHP_EnemyNames_CharLength" must match the number of bytes
	;   or characters in each entry, else garbage tiles will appear, which can result in entries starting
	;   with the first name having the wrong length and all later names to become dis-aligned and show
	;   invalid characters.
	; -- When not using mixed data types (such as hexidecimal values and strings), and only using just
	;    strings: db "like this     ", you can count the number of characters in between the quotes. If
	;    you're escaping, then you count the escape character and the following character as one
	;    character.
	; - Long name trick: You are not limited to a literal 1 character-per-tile, much like how "TIME"
	;   occupies 3 tiles on the HUD despite having 4 characters. You still however need to make sure the
	;   number of bytes or tiles must match "!Setting_SpriteHP_EnemyNames_CharLength" though. To use
	;   tile numbers rather than letters and numbers, do this instead:
	;
	;   db $xx,$xx,$xx...$xx
	;
	;   where each $xx is a byte, and xx is the tile number to use.
	;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
	EnemyNamesTableVanilla:
		if !Setting_SpriteHP_ShowName == 1
			;Left-aligned (pad the end of the string to match the length if the name is shorter)
			db "GREEN KOOPA   " ; $00 - Green shell-less Koopa
			db "RED KOOPA     " ; $01 - Red shell-less Koopa
			db "BLUE KOOPA    " ; $02 - Blue shell-less Koopa
			db "YELLOW KOOPA  " ; $03 - Yellow shell-less Koopa
			db "GREEN KOOPA   " ; $04 - Green Koopa
			db "RED KOOPA     " ; $05 - Red Koopa
			db "BLUE KOOPA    " ; $06 - Blue Koopa
			db "YELLOW KOOPA  " ; $07 - Yellow Koopa
			db "GREEN KOOPA   " ; $08 - Green winged Koopa, flying
			db "GREEN KOOPA   " ; $09 - Green winged Koopa, bouncing
			db "RED KOOPA     " ; $0A - Red winged Koopa, vertical
			db "RED KOOPA     " ; $0B - Red winged Koopa, horizontal
			db "YELLOW KOOPA  " ; $0C - Yellow winged Koopa
			db "BOB-OMB       " ; $0D - Bob-Omb
			db "--------------" ; $0E - Keyhole
			db "GALOOMBA      " ; $0F - Goomba
			db "GALOOMBA      " ; $10 - Winged Goomba
			db "BUZZY BEETLE  " ; $11 - Buzzy Beetle
			db "--------------" ; $12 - Unused
			db "SPINY         " ; $13 - Spiny
			db "SPINY         " ; $14 - Falling Spiny
			db "FISH          " ; $15 - Fish, horizontal
			db "FISH          " ; $16 - Fish, vertical
			db "FISH          " ; $17 - Fish, flying (spawned by sprite D1)
			db "FISH          " ; $18 - Fish, jumping
			db "--------------" ; $19 - Display text from level message 1
			db "PIRANHA PLANT " ; $1A - Classic Piranha Plant
			db "FOOTBALL      " ; $1B - Bouncing Football
			db "BULLET BILL   " ; $1C - Bullet Bill
			db "HOPPING FLAME " ; $1D - Hopping flame
			db "LAKITU        " ; $1E - Lakitu
			db "MAGIKOOPA     " ; $1F - Magikoopa
			db "MAGIC SPELL   " ; $20 - Magikoopa's magic
			db "--------------" ; $21 - Moving coin
			db "GREEN KOOPA   " ; $22 - Green vertical net Koopa
			db "RED KOOPA     " ; $23 - Red vertical net Koopa
			db "GREEN KOOPA   " ; $24 - Green horizontal net Koopa
			db "RED KOOPA     " ; $25 - Red horizontal net Koopa
			db "THWOMP        " ; $26 - Thwomp
			db "THWIMP        " ; $27 - Thwimp
			db "BIG BOO       " ; $28 - Big Boo
			db "--------------" ; $29 - Koopa Kid (note that there's an override since it's multiple characters in single sprite number)
			db "PIRANHA PLANT " ; $2A - Upside-down Piranha Plant
			db "--------------" ; $2B - Sumo Brother's lightning
			db "--------------" ; $2C - Yoshi egg
			db "--------------" ; $2D - Baby Yoshi
			db "SPIKE TOP     " ; $2E - Spike Top
			db "--------------" ; $2F - Portable springboard
			db "DRY BONES     " ; $30 - Dry Bones that throws bones
			db "BONY BEETLE   " ; $31 - Bony Beetle
			db "DRY BONES     " ; $32 - Dry Bones that stays on ledges
			db "PODOBOO       " ; $33 - Podoboo/vertical fireball
			db "FIREBALL      " ; $34 - Boss fireball
			db "--------------" ; $35 - Yoshi
			db "--------------" ; $36 - Unused
			db "BOO           " ; $37 - Boo
			db "EERIE         " ; $38 - Eerie (straight)
			db "EERIE         " ; $39 - Eerie (wave)
			db "URCHIN        " ; $3A - Urchin (fixed distance)
			db "URCHIN        " ; $3B - Urchin (wall detect)
			db "URCHIN        " ; $3C - Urchin (wall follow)
			db "RIP VAN FISH  " ; $3D - Rip Van Fish
			db "--------------" ; $3E - P-switch
			db "GALOOMBA      " ; $3F - Para-Goomba
			db "BOB-OMB       " ; $40 - Para-Bomb
			db "DOLPHIN       " ; $41 - Dolphin (long jump)
			db "DOLPHIN       " ; $42 - Dolphin (short jump)
			db "DOLPHIN       " ; $43 - Dolphin (vertical)
			db "TORPEDO TED   " ; $44 - Torpedo Ted
			db "--------------" ; $45 - Directional coins
			db "CHUCK         " ; $46 - Diggin' Chuck
			db "FISH          " ; $47 - Swimming/jumping fish
			db "ROCK          " ; $48 - Diggin' Chuck's rock
			db "--------------" ; $49 - Growing/shrinking pipe
			db "--------------" ; $4A - Goal Sphere
			db "LAKTIU        " ; $4B - Pipe-dwelling Lakitu
			db "--------------" ; $4C - Exploding block
			db "MONTY MOLE    " ; $4D - Monty Mole (ground-dwelling)
			db "MONTY MOLE    " ; $4E - Monty Mole (ledge-dwelling)
			db "PIRANHA PLANT " ; $4F - Jumping Piranha Plant
			db "PIRANHA PLANT " ; $50 - Jumping Piranha Plant (fireballs)
			db "NINJI         " ; $51 - Ninji
			db "--------------" ; $52 - Moving Ghost House hole (note: changed to $0185B7 in LM v2.53+)
			db "--------------" ; $53 - Throwblock
			db "--------------" ; $54 - Revolving door for climbing net
			db "--------------" ; $55 - Checkerboard platform (horizontal)
			db "--------------" ; $56 - Flying rock platform (horizontal)
			db "--------------" ; $57 - Checkerboard platform (vertical)
			db "--------------" ; $58 - Flying rock platform (vertical)
			db "--------------" ; $59 - Turnblock bridge (horz/vert)
			db "--------------" ; $5A - Turnblock bridge (horz only)
			db "--------------" ; $5B - Floating brown platform
			db "--------------" ; $5C - Floating checkerboard platform
			db "--------------" ; $5D - Small orange floating platform
			db "--------------" ; $5E - Large orange floating platform
			db "--------------" ; $5F - Swinging brown platform
			db "--------------" ; $60 - Flat switch palace switch
			db "--------------" ; $61 - Skull raft
			db "--------------" ; $62 - Brown line-guided platform
			db "--------------" ; $63 - Brown/checkered line-guided platform
			db "--------------" ; $64 - Line-guided rope mechanism
			db "CHAINSAW      " ; $65 - Chainsaw (line-guided)
			db "CHAINSAW      " ; $66 - Upside-down chainsaw (line-guided)
			db "GRINDER       " ; $67 - Grinder (line-guided)
			.FuzzyName
			db "FUZZY         " ; $68 - Fuzzy (line-guided)
			db "--------------" ; $69 - Unused
			db "--------------" ; $6A - Coin game cloud
			db "--------------" ; $6B - Wall springboard (left wall)
			db "--------------" ; $6C - Wall springboard (right wall)
			db "--------------" ; $6D - Invisible solid block
			db "DINO-RHINO    " ; $6E - Dino-Rhino
			db "DINO-TORCH    " ; $6F - Dino-Torch
			db "POKEY         " ; $70 - Pokey
			db "SUPER KOOPA   " ; $71 - Super Koopa (red cape)
			db "SUPER KOOPA   " ; $72 - Super Koopa (yellow cape)
			db "SUPER KOOPA   " ; $73 - Super Koopa (ground/feather)
			db "--------------" ; $74 - Mushroom
			db "--------------" ; $75 - Flower
			db "--------------" ; $76 - Star
			db "--------------" ; $77 - Feather
			db "--------------" ; $78 - 1up mushroom
			db "--------------" ; $79 - Growing vine
			db "--------------" ; $7A - Firework
			db "--------------" ; $7B - Goal tape
			db "--------------" ; $7C - Peach
			db "--------------" ; $7D - P-Balloon
			db "--------------" ; $7E - Flying red coin
			db "--------------" ; $7F - Flying golden mushroom
			db "--------------" ; $80 - Key
			db "--------------" ; $81 - Changing item
			db "--------------" ; $82 - Bonus game sprite
			db "--------------" ; $83 - Flying question block (left)
			db "--------------" ; $84 - Flying question block (back and forth)
			db "--------------" ; $85 - Unused
			db "WIGGLER       " ; $86 - Wiggler
			db "--------------" ; $87 - Lakitu's cloud
			db "--------------" ; $88 - Winged cage
			db "--------------" ; $89 - Layer 3 Smash
			db "--------------" ; $8A - Yoshi's House bird
			db "--------------" ; $8B - Puff of smoke from Yoshi's House
			db "--------------" ; $8C - Side exit enable
			db "--------------" ; $8D - Ghost house exit sign and door
			db "--------------" ; $8E - Invisible "Warp Hole"
			db "--------------" ; $8F - Scale platforms
			db "GAS BUBBLE    " ; $90 - Large green gas bubble
			db "CHUCK         " ; $91 - Chargin' Chuck
			db "CHUCK         " ; $92 - Splittin' Chuck
			db "CHUCK         " ; $93 - Bouncin' Chuck
			db "CHUCK         " ; $94 - Whistlin' Chuck
			db "CHUCK         " ; $95 - Clappin' Chuck
			db "CHUCK         " ; $96 - Chargin' Chuck (unused)
			db "CHUCK         " ; $97 - Puntin' Chuck
			db "CHUCK         " ; $98 - Pitchin' Chuck
			db "VOLCANO LOTUS " ; $99 - Volcano Lotus
			db "SUMO BROTHER  " ; $9A - Sumo Brother
			db "A.F.H.B       " ; $9B - Hammer Bro.
			db "--------------" ; $9C - Hammer Bro. platform
			db "--------------" ; $9D - Bubble
			db "BALL'n'CHAIN  " ; $9E - Ball 'n' Chain
			db "BANZAI BILL   " ; $9F - Banzai Bill
			db "--------------" ; $A0 - Bowser
			db "BOWLING BALL  " ; $A1 - Bowser's bowling ball
			db "MECHAKOOPA    " ; $A2 - MechaKoopa
			db "--------------" ; $A3 - Rotating gray platform
			db "SPIKE BALL    " ; $A4 - Floating spike ball
			db "--------------" ; $A5 - Sparky/Fuzzy (wall follow) (overide much like koopa kid (sprite $29))
			db "HOTHEAD       " ; $A6 - Hothead
			db "BALL          " ; $A7 - Iggy's ball
			db "BLARGG        " ; $A8 - Blargg
			.ReznorName ;>This is just a label for handling displaying Reznor's name with total HP
		if !Setting_SpriteHP_TotalHPMode == 0
			db "REZNOR        " ; $A9 - Reznor
		else
			db "REZNORS       " ; $A9 - Reznor
		endif
			db "FISHBONE      " ; $AA - Fishbone
			db "REX           " ; $AB - Rex
			db "WOODEN SPIKE  " ; $AC - Wooden spike (down)
			db "WOODEN SPIKE  " ; $AD - Wooden spike (up)
			db "FISHIN' BOO   " ; $AE - Fishin' Boo
			db "BOO BLOCK     " ; $AF - Boo Block
			db "BOO           " ; $B0 - Reflecting stream of Boo Buddies
			db "--------------" ; $B1 - Creating/eating block
			db "FALLING SPIKE " ; $B2 - Falling spike
			db "FIREBALL      " ; $B3 - Bowser statue fireball
			db "GRINDER       " ; $B4 - Grinder (ground)
			db "PODOBOO       " ; $B5 - Falling Podoboo (unused)
			db "PODOBOO       " ; $B6 - Reflecting Podoboo
			db "--------------" ; $B7 - Carrot Top Lift (up-right)
			db "--------------" ; $B8 - Carrot Top Lift (up-left)
			db "--------------" ; $B9 - Info Box
			db "--------------" ; $BA - Timed Lift
			db "--------------" ; $BB - Moving castle block
			db "BOWSER STATUE " ; $BC - Bowser statue
			db "BLUE KOOPA    " ; $BD - Sliding Blue Koopa
			db "SWOOPER       " ; $BE - Swooper
			db "MEGA MOLE     " ; $BF - Mega Mole
			db "--------------" ; $C0 - Sinking gray platform on lava
			db "--------------" ; $C1 - Flying gray turnblocks
			db "BLURP         " ; $C2 - Blurp
			db "PORCU-PUFFER  " ; $C3 - Porcu-Puffer
			db "--------------" ; $C4 - Falling gray platform
			db "BIG BOO       " ; $C5 - Big Boo Boss
;			db "--------------" ; $C6 - Spotlight/disco ball
;			db "--------------" ; $C7 - Invisible mushroom
;			db "--------------" ; $C8 - Light switch
			.AmbushName
			db "BOWSER MINIONS"
		else
			;Right-aligned (pad the start of the string to match the length if the name is shorter)
			db "   GREEN KOOPA" ; $00 - Green shell-less Koopa
			db "     RED KOOPA" ; $01 - Red shell-less Koopa
			db "    BLUE KOOPA" ; $02 - Blue shell-less Koopa
			db "  YELLOW KOOPA" ; $03 - Yellow shell-less Koopa
			db "   GREEN KOOPA" ; $04 - Green Koopa
			db "     RED KOOPA" ; $05 - Red Koopa
			db "    BLUE KOOPA" ; $06 - Blue Koopa
			db "  YELLOW KOOPA" ; $07 - Yellow Koopa
			db "   GREEN KOOPA" ; $08 - Green winged Koopa, flying
			db "   GREEN KOOPA" ; $09 - Green winged Koopa, bouncing
			db "     RED KOOPA" ; $0A - Red winged Koopa, vertical
			db "     RED KOOPA" ; $0B - Red winged Koopa, horizontal
			db "  YELLOW KOOPA" ; $0C - Yellow winged Koopa
			db "       BOB-OMB" ; $0D - Bob-Omb
			db "--------------" ; $0E - Keyhole
			db "      GALOOMBA" ; $0F - Goomba
			db "      GALOOMBA" ; $10 - Winged Goomba
			db "  BUZZY BEETLE" ; $11 - Buzzy Beetle
			db "--------------" ; $12 - Unused
			db "         SPINY" ; $13 - Spiny
			db "         SPINY" ; $14 - Falling Spiny
			db "          FISH" ; $15 - Fish, horizontal
			db "          FISH" ; $16 - Fish, vertical
			db "          FISH" ; $17 - Fish, flying (spawned by sprite D1)
			db "          FISH" ; $18 - Fish, jumping
			db "--------------" ; $19 - Display text from level message 1
			db " PIRANHA PLANT" ; $1A - Classic Piranha Plant
			db "      FOOTBALL" ; $1B - Bouncing Football
			db "   BULLET BILL" ; $1C - Bullet Bill
			db " HOPPING FLAME" ; $1D - Hopping flame
			db "        LAKITU" ; $1E - Lakitu
			db "     MAGIKOOPA" ; $1F - Magikoopa
			db "   MAGIC SPELL" ; $20 - Magikoopa's magic
			db "--------------" ; $21 - Moving coin
			db "   GREEN KOOPA" ; $22 - Green vertical net Koopa
			db "     RED KOOPA" ; $23 - Red vertical net Koopa
			db "   GREEN KOOPA" ; $24 - Green horizontal net Koopa
			db "     RED KOOPA" ; $25 - Red horizontal net Koopa
			db "        THWOMP" ; $26 - Thwomp
			db "        THWIMP" ; $27 - Thwimp
			db "       BIG BOO" ; $28 - Big Boo
			db "--------------" ; $29 - Koopa Kid (note that there's an override since it's multiple characters in single sprite number)
			db " PIRANHA PLANT" ; $2A - Upside-down Piranha Plant
			db "--------------" ; $2B - Sumo Brother's lightning
			db "--------------" ; $2C - Yoshi egg
			db "--------------" ; $2D - Baby Yoshi
			db "     SPIKE TOP" ; $2E - Spike Top
			db "--------------" ; $2F - Portable springboard
			db "     DRY BONES" ; $30 - Dry Bones that throws bones
			db "   BONY BEETLE" ; $31 - Bony Beetle
			db "     DRY BONES" ; $32 - Dry Bones that stays on ledges
			db "       PODOBOO" ; $33 - Podoboo/vertical fireball
			db "      FIREBALL" ; $34 - Boss fireball
			db "--------------" ; $35 - Yoshi
			db "--------------" ; $36 - Unused
			db "           BOO" ; $37 - Boo
			db "         EERIE" ; $38 - Eerie (straight)
			db "         EERIE" ; $39 - Eerie (wave)
			db "        URCHIN" ; $3A - Urchin (fixed distance)
			db "        URCHIN" ; $3B - Urchin (wall detect)
			db "        URCHIN" ; $3C - Urchin (wall follow)
			db "  RIP VAN FISH" ; $3D - Rip Van Fish
			db "--------------" ; $3E - P-switch
			db "      GALOOMBA" ; $3F - Para-Goomba
			db "       BOB-OMB" ; $40 - Para-Bomb
			db "       DOLPHIN" ; $41 - Dolphin (long jump)
			db "       DOLPHIN" ; $42 - Dolphin (short jump)
			db "       DOLPHIN" ; $43 - Dolphin (vertical)
			db "   TORPEDO TED" ; $44 - Torpedo Ted
			db "--------------" ; $45 - Directional coins
			db "         CHUCK" ; $46 - Diggin' Chuck
			db "          FISH" ; $47 - Swimming/jumping fish
			db "          ROCK" ; $48 - Diggin' Chuck's rock
			db "--------------" ; $49 - Growing/shrinking pipe
			db "--------------" ; $4A - Goal Sphere
			db "        LAKTIU" ; $4B - Pipe-dwelling Lakitu
			db "--------------" ; $4C - Exploding block
			db "    MONTY MOLE" ; $4D - Monty Mole (ground-dwelling)
			db "    MONTY MOLE" ; $4E - Monty Mole (ledge-dwelling)
			db " PIRANHA PLANT" ; $4F - Jumping Piranha Plant
			db " PIRANHA PLANT" ; $50 - Jumping Piranha Plant (fireballs)
			db "         NINJI" ; $51 - Ninji
			db "--------------" ; $52 - Moving Ghost House hole (note: changed to $0185B7 in LM v2.53+)
			db "--------------" ; $53 - Throwblock
			db "--------------" ; $54 - Revolving door for climbing net
			db "--------------" ; $55 - Checkerboard platform (horizontal)
			db "--------------" ; $56 - Flying rock platform (horizontal)
			db "--------------" ; $57 - Checkerboard platform (vertical)
			db "--------------" ; $58 - Flying rock platform (vertical)
			db "--------------" ; $59 - Turnblock bridge (horz/vert)
			db "--------------" ; $5A - Turnblock bridge (horz only)
			db "--------------" ; $5B - Floating brown platform
			db "--------------" ; $5C - Floating checkerboard platform
			db "--------------" ; $5D - Small orange floating platform
			db "--------------" ; $5E - Large orange floating platform
			db "--------------" ; $5F - Swinging brown platform
			db "--------------" ; $60 - Flat switch palace switch
			db "--------------" ; $61 - Skull raft
			db "--------------" ; $62 - Brown line-guided platform
			db "--------------" ; $63 - Brown/checkered line-guided platform
			db "--------------" ; $64 - Line-guided rope mechanism
			db "      CHAINSAW" ; $65 - Chainsaw (line-guided)
			db "      CHAINSAW" ; $66 - Upside-down chainsaw (line-guided)
			db "       GRINDER" ; $67 - Grinder (line-guided)
			.FuzzyName
			db "         FUZZY" ; $68 - Fuzzy (line-guided)
			db "--------------" ; $69 - Unused
			db "--------------" ; $6A - Coin game cloud
			db "--------------" ; $6B - Wall springboard (left wall)
			db "--------------" ; $6C - Wall springboard (right wall)
			db "--------------" ; $6D - Invisible solid block
			db "    DINO-RHINO" ; $6E - Dino-Rhino
			db "    DINO-TORCH" ; $6F - Dino-Torch
			db "         POKEY" ; $70 - Pokey
			db "   SUPER KOOPA" ; $71 - Super Koopa (red cape)
			db "   SUPER KOOPA" ; $72 - Super Koopa (yellow cape)
			db "   SUPER KOOPA" ; $73 - Super Koopa (ground/feather)
			db "--------------" ; $74 - Mushroom
			db "--------------" ; $75 - Flower
			db "--------------" ; $76 - Star
			db "--------------" ; $77 - Feather
			db "--------------" ; $78 - 1up mushroom
			db "--------------" ; $79 - Growing vine
			db "--------------" ; $7A - Firework
			db "--------------" ; $7B - Goal tape
			db "--------------" ; $7C - Peach
			db "--------------" ; $7D - P-Balloon
			db "--------------" ; $7E - Flying red coin
			db "--------------" ; $7F - Flying golden mushroom
			db "--------------" ; $80 - Key
			db "--------------" ; $81 - Changing item
			db "--------------" ; $82 - Bonus game sprite
			db "--------------" ; $83 - Flying question block (left)
			db "--------------" ; $84 - Flying question block (back and forth)
			db "--------------" ; $85 - Unused
			db "       WIGGLER" ; $86 - Wiggler
			db "--------------" ; $87 - Lakitu's cloud
			db "--------------" ; $88 - Winged cage
			db "--------------" ; $89 - Layer 3 Smash
			db "--------------" ; $8A - Yoshi's House bird
			db "--------------" ; $8B - Puff of smoke from Yoshi's House
			db "--------------" ; $8C - Side exit enable
			db "--------------" ; $8D - Ghost house exit sign and door
			db "--------------" ; $8E - Invisible "Warp Hole"
			db "--------------" ; $8F - Scale platforms
			db "    GAS BUBBLE" ; $90 - Large green gas bubble
			db "         CHUCK" ; $91 - Chargin' Chuck
			db "         CHUCK" ; $92 - Splittin' Chuck
			db "         CHUCK" ; $93 - Bouncin' Chuck
			db "         CHUCK" ; $94 - Whistlin' Chuck
			db "         CHUCK" ; $95 - Clappin' Chuck
			db "         CHUCK" ; $96 - Chargin' Chuck (unused)
			db "         CHUCK" ; $97 - Puntin' Chuck
			db "         CHUCK" ; $98 - Pitchin' Chuck
			db " VOLCANO LOTUS" ; $99 - Volcano Lotus
			db "  SUMO BROTHER" ; $9A - Sumo Brother
			db "       A.F.H.B" ; $9B - Hammer Bro.
			db "--------------" ; $9C - Hammer Bro. platform
			db "--------------" ; $9D - Bubble
			db "  BALL'n'CHAIN" ; $9E - Ball 'n' Chain
			db "   BANZAI BILL" ; $9F - Banzai Bill
			db "--------------" ; $A0 - Bowser
			db "  BOWLING BALL" ; $A1 - Bowser's bowling ball
			db "    MECHAKOOPA" ; $A2 - MechaKoopa
			db "--------------" ; $A3 - Rotating gray platform
			db "    SPIKE BALL" ; $A4 - Floating spike ball
			db "--------------" ; $A5 - Sparky/Fuzzy (wall follow) (overide much like koopa kid (sprite $29))
			db "       HOTHEAD" ; $A6 - Hothead
			db "          BALL" ; $A7 - Iggy's ball
			db "        BLARGG" ; $A8 - Blargg
			.ReznorName ;>This is just a label for handling displaying Reznor's name with total HP
		if !Setting_SpriteHP_TotalHPMode == 0
			db "        REZNOR" ; $A9 - Reznor
		else
			db "       REZNORS" ; $A9 - Reznor
		endif
			db "      FISHBONE" ; $AA - Fishbone
			db "           REX" ; $AB - Rex
			db "--------------" ; $AC - Wooden spike (down)
			db "--------------" ; $AD - Wooden spike (up)
			db "   FISHIN' BOO" ; $AE - Fishin' Boo
			db "     BOO BLOCK" ; $AF - Boo Block
			db "           BOO" ; $B0 - Reflecting stream of Boo Buddies
			db "--------------" ; $B1 - Creating/eating block
			db " FALLING SPIKE" ; $B2 - Falling spike
			db "      FIREBALL" ; $B3 - Bowser statue fireball
			db "       GRINDER" ; $B4 - Grinder (ground)
			db "       PODOBOO" ; $B5 - Falling Podoboo (unused)
			db "       PODOBOO" ; $B6 - Reflecting Podoboo
			db "--------------" ; $B7 - Carrot Top Lift (up-right)
			db "--------------" ; $B8 - Carrot Top Lift (up-left)
			db "--------------" ; $B9 - Info Box
			db "--------------" ; $BA - Timed Lift
			db "--------------" ; $BB - Moving castle block
			db " BOWSER STATUE" ; $BC - Bowser statue
			db "    BLUE KOOPA" ; $BD - Sliding Blue Koopa
			db "       SWOOPER" ; $BE - Swooper
			db "     MEGA MOLE" ; $BF - Mega Mole
			db "--------------" ; $C0 - Sinking gray platform on lava
			db "--------------" ; $C1 - Flying gray turnblocks
			db "         BLURP" ; $C2 - Blurp
			db "  PORCU-PUFFER" ; $C3 - Porcu-Puffer
			db "--------------" ; $C4 - Falling gray platform
			db "       BIG BOO" ; $C5 - Big Boo Boss
;			db "--------------" ; $C6 - Spotlight/disco ball
;			db "--------------" ; $C7 - Invisible mushroom
;			db "--------------" ; $C8 - Light switch
			.AmbushName
			db "BOWSER MINIONS"
		endif
	if !Setting_SpriteHP_UsingCustomSprites
		;Same but for custom sprites. Same rules as above.
		;Protip: If you have no custom sprite inserted
		;at IDs above your last inserted sprite on the
		;list, you can comment them out since they're not
		;used, similarly to SMW's $C6-$C8. I recommend
		;doing that if that's all for your inserted
		; sprites to reduce data fragmentation though.
		EnemyNamesTableCustom:
			db "--------------" ; $00
			db "--------------" ; $01
			db "--------------" ; $02
			db "--------------" ; $03
			db "--------------" ; $04
			db "--------------" ; $05
			db "--------------" ; $06
			db "--------------" ; $07
			db "--------------" ; $08
			db "--------------" ; $09
			db "--------------" ; $0A
			db "--------------" ; $0B
			db "--------------" ; $0C
			db "--------------" ; $0D
			db "--------------" ; $0E
			db "--------------" ; $0F
			db "--------------" ; $10
			db "--------------" ; $11
			db "--------------" ; $12
			db "--------------" ; $13
			db "--------------" ; $14
			db "--------------" ; $15
			db "--------------" ; $16
			db "--------------" ; $17
			db "--------------" ; $18
			db "--------------" ; $19
			db "--------------" ; $1A
			db "--------------" ; $1B
			db "--------------" ; $1C
			db "--------------" ; $1D
			db "--------------" ; $1E
			db "--------------" ; $1F
			db "--------------" ; $20
			db "--------------" ; $21
			db "--------------" ; $22
			db "--------------" ; $23
			db "--------------" ; $24
			db "--------------" ; $25
			db "--------------" ; $26
			db "--------------" ; $27
			db "--------------" ; $28
			db "--------------" ; $29
			db "--------------" ; $2A
			db "--------------" ; $2B
			db "--------------" ; $2C
			db "--------------" ; $2D
			db "--------------" ; $2E
			db "--------------" ; $2F
			db "--------------" ; $30
			db "--------------" ; $31
			db "--------------" ; $32
			db "--------------" ; $33
			db "--------------" ; $34
			db "--------------" ; $35
			db "--------------" ; $36
			db "--------------" ; $37
			db "--------------" ; $38
			db "--------------" ; $39
			db "--------------" ; $3A
			db "--------------" ; $3B
			db "--------------" ; $3C
			db "--------------" ; $3D
			db "--------------" ; $3E
			db "--------------" ; $3F
			db "--------------" ; $40
			db "--------------" ; $41
			db "--------------" ; $42
			db "--------------" ; $43
			db "--------------" ; $44
			db "--------------" ; $45
			db "--------------" ; $46
			db "--------------" ; $47
			db "--------------" ; $48
			db "--------------" ; $49
			db "--------------" ; $4A
			db "--------------" ; $4B
			db "--------------" ; $4C
			db "--------------" ; $4D
			db "--------------" ; $4E
			db "--------------" ; $4F
			db "--------------" ; $50
			db "--------------" ; $51
			db "--------------" ; $52
			db "--------------" ; $53
			db "--------------" ; $54
			db "--------------" ; $55
			db "--------------" ; $56
			db "--------------" ; $57
			db "--------------" ; $58
			db "--------------" ; $59
			db "--------------" ; $5A
			db "--------------" ; $5B
			db "--------------" ; $5C
			db "--------------" ; $5D
			db "--------------" ; $5E
			db "--------------" ; $5F
			db "--------------" ; $60
			db "--------------" ; $61
			db "--------------" ; $62
			db "--------------" ; $63
			db "--------------" ; $64
			db "--------------" ; $65
			db "--------------" ; $66
			db "--------------" ; $67
			db "--------------" ; $68
			db "--------------" ; $69
			db "--------------" ; $6A
			db "--------------" ; $6B
			db "--------------" ; $6C
			db "--------------" ; $6D
			db "--------------" ; $6E
			db "--------------" ; $6F
			db "--------------" ; $70
			db "--------------" ; $71
			db "--------------" ; $72
			db "--------------" ; $73
			db "--------------" ; $74
			db "--------------" ; $75
			db "--------------" ; $76
			db "--------------" ; $77
			db "--------------" ; $78
			db "--------------" ; $79
			db "--------------" ; $7A
			db "--------------" ; $7B
			db "--------------" ; $7C
			db "--------------" ; $7D
			db "--------------" ; $7E
			db "--------------" ; $7F
			db "--------------" ; $80
			db "--------------" ; $81
			db "--------------" ; $82
			db "--------------" ; $83
			db "--------------" ; $84
			db "--------------" ; $85
			db "--------------" ; $86
			db "--------------" ; $87
			db "--------------" ; $88
			db "--------------" ; $89
			db "--------------" ; $8A
			db "--------------" ; $8B
			db "--------------" ; $8C
			db "--------------" ; $8D
			db "--------------" ; $8E
			db "--------------" ; $8F
			db "--------------" ; $90
			db "--------------" ; $91
			db "--------------" ; $92
			db "--------------" ; $93
			db "--------------" ; $94
			db "--------------" ; $95
			db "--------------" ; $96
			db "--------------" ; $97
			db "--------------" ; $98
			db "--------------" ; $99
			db "--------------" ; $9A
			db "--------------" ; $9B
			db "--------------" ; $9C
			db "--------------" ; $9D
			db "--------------" ; $9E
			db "--------------" ; $9F
			db "--------------" ; $A0
			db "--------------" ; $A1
			db "--------------" ; $A2
			db "--------------" ; $A3
			db "--------------" ; $A4
			db "--------------" ; $A5
			db "--------------" ; $A6
			db "--------------" ; $A7
			db "--------------" ; $A8
			db "--------------" ; $A9
			db "--------------" ; $AA
			db "--------------" ; $AB
			db "--------------" ; $AC
			db "--------------" ; $AD
			db "--------------" ; $AE
			db "--------------" ; $AF
			db "--------------" ; $B0
			db "--------------" ; $B1
			db "--------------" ; $B2
			db "--------------" ; $B3
			db "--------------" ; $B4
			db "--------------" ; $B5
			db "--------------" ; $B6
			db "--------------" ; $B7
			db "--------------" ; $B8
			db "--------------" ; $B9
			db "--------------" ; $BA
			db "--------------" ; $BB
			db "--------------" ; $BC
			db "--------------" ; $BD
			db "--------------" ; $BE
			db "--------------" ; $BF
	endif
endif