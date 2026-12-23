module Features.Parallax exposing (Back, Offset, Orientation, Pointer, backCss, backFlipped, backSettled, backUnseen, center, fromPointer, fromTilt, toCss, trackBaseline, within)

{-| 身分証カードの傾きの公開 API（ADR-0002）。中身は Features.Parallax.Core。
-}

import Features.Parallax.Core as Core
import Json.Decode exposing (Decoder)


type alias Offset =
    Core.Offset


type alias Back =
    Core.Back


backUnseen : Back
backUnseen =
    Core.BackUnseen


backFlipped : Back -> Back
backFlipped =
    Core.backFlipped


backSettled : Back -> Back
backSettled =
    Core.backSettled


backCss : Back -> String
backCss =
    Core.backCss


type alias Pointer =
    Core.Pointer


type alias Orientation =
    Core.Orientation


center : Offset
center =
    Core.center


fromPointer : Pointer -> Offset
fromPointer =
    Core.fromPointer


fromTilt : Orientation -> Orientation -> Offset
fromTilt =
    Core.fromTilt


trackBaseline : Maybe Orientation -> Orientation -> Orientation
trackBaseline =
    Core.trackBaseline


within : String -> Decoder Bool
within =
    Core.within


toCss : String -> Offset -> String
toCss =
    Core.toCss
