module Features.Settings exposing (Settings, decode, encode, motionOn, toCss, toggleMotion)

{-| サイト内の設定の公開 API（ADR-0002）。中身は Features.Settings.Core。
-}

import Features.Settings.Core as Core


type alias Settings =
    Core.Settings


decode : Maybe String -> Settings
decode =
    Core.decode


encode : Settings -> String
encode =
    Core.encode


motionOn : Settings -> Bool
motionOn =
    Core.motionOn


toggleMotion : Settings -> Settings
toggleMotion =
    Core.toggleMotion


toCss : Settings -> String
toCss =
    Core.toCss
