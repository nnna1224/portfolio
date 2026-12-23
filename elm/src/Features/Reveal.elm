module Features.Reveal exposing (Box, State, entered, init, measured, toCss, unseen)

{-| 画面に入ったときに最初の 1 回だけ現れる、の公開 API（ADR-0002）。中身は Features.Reveal.Core。
-}

import Features.Reveal.Core as Core


type alias State =
    Core.State


type alias Box =
    Core.Box


init : List String -> State
init =
    Core.init


entered : Box -> Bool
entered =
    Core.entered


measured : String -> Bool -> State -> State
measured =
    Core.measured


unseen : State -> List String
unseen =
    Core.unseen


toCss : State -> String
toCss =
    Core.toCss
