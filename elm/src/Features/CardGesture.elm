module Features.CardGesture exposing (Command, Event, Tracker, close, commandName, event, idle, step)

{-| 身分証カードの上のタップとフリックの判定の公開 API（ADR-0002・ADR-0013）。中身は Features.CardGesture.Core。
-}

import Features.CardGesture.Core as Core
import Json.Decode exposing (Decoder)


type alias Event =
    Core.Event


type alias Tracker =
    Core.Tracker


type alias Command =
    Core.Command


idle : Tracker
idle =
    Core.idle


close : Command
close =
    Core.close


commandName : Command -> String
commandName =
    Core.commandName


event : Decoder Event
event =
    Core.event


step : Event -> Tracker -> ( Tracker, Maybe Command )
step =
    Core.step
