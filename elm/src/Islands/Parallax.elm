port module Islands.Parallax exposing (main)

{-| Top の身分証カードの傾き（top.adoc の TOP-09・TOP-10、ADR-0010）。

カーソルの位置か端末の傾きから、Top（.top）の CSS の変数 --tilt-x・--tilt-y（-1〜1）を書き出す。
どれだけ動かすかは CSS が決める。カーソルが身分証の上にあるあいだは値を変えない（読む・押すのを邪魔しない）。

-}

import Browser
import Browser.Events
import Features.Parallax as Parallax exposing (Offset, Orientation)
import Html exposing (Html)
import Json.Decode as Decode


{-| 端末の傾き。assets/js/islands.js が deviceorientation を渡す（Elm では受け取れないため）。
-}
port deviceOrientation : (Orientation -> msg) -> Sub msg


type alias Model =
    { offset : Offset
    , baseline : Maybe Orientation
    }


type Msg
    = PointerMoved Bool Parallax.Pointer
    | Tilted Orientation


main : Program () Model Msg
main =
    Browser.element
        { init = \_ -> ( { offset = Parallax.center, baseline = Nothing }, Cmd.none )
        , update = update
        , subscriptions = subscriptions
        , view = view
        }


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        PointerMoved overCard pointer ->
            if overCard then
                ( model, Cmd.none )

            else
                ( { model | offset = Parallax.fromPointer pointer }, Cmd.none )

        Tilted now ->
            let
                baseline =
                    Parallax.trackBaseline model.baseline now
            in
            ( { model | offset = Parallax.fromTilt baseline now, baseline = Just baseline }, Cmd.none )


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.batch
        [ Browser.Events.onMouseMove
            (Decode.map2 PointerMoved
                (Decode.field "target" (Parallax.within "idcard"))
                (Decode.map4 (\x y w h -> { x = x, y = y, width = w, height = h })
                    (Decode.field "clientX" Decode.float)
                    (Decode.field "clientY" Decode.float)
                    (Decode.at [ "view", "innerWidth" ] Decode.float)
                    (Decode.at [ "view", "innerHeight" ] Decode.float)
                )
            )
        , deviceOrientation Tilted
        ]


view : Model -> Html Msg
view model =
    Html.node "style" [] [ Html.text (Parallax.toCss ".top" model.offset) ]
