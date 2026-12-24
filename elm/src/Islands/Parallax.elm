port module Islands.Parallax exposing (main)

{-| Top の身分証カードの傾きと裏（top.adoc の TOP-09・TOP-10・TOP-13、ADR-0010）。

カーソルの位置か端末の傾きから、Top（.top）の CSS の変数 --tilt-x・--tilt-y（-1〜1）を書き出す。
どれだけ動かすかは CSS が決める。カーソルが身分証の上にあるあいだは値を変えない（読む・押すのを邪魔しない）。
最初に裏返して行が出そろったら、それ以降は裏の行を止まった状態で見せる。

-}

import Browser
import Browser.Events
import Features.Parallax as Parallax exposing (Offset, Orientation)
import Html exposing (Html)
import Json.Decode as Decode
import Process
import Task


{-| 端末の傾き。assets/js/islands.js が deviceorientation を渡す（Elm では受け取れないため）。
-}
port deviceOrientation : (Orientation -> msg) -> Sub msg


type alias Model =
    { offset : Offset
    , baseline : Maybe Orientation
    , back : Parallax.Back
    }


type Msg
    = PointerMoved Bool Parallax.Pointer
    | Tilted Orientation
    | Clicked Bool
    | BackShown


{-| 裏の行と右下の帯が出そろうまでの時間（行は CSS の遅れ 0.4 + 0.45 + 行の数 × 0.05 と動きの長さ 0.6、帯は遅れ 1.1 と長さ 0.8。これに余裕を足す）。
-}
backDuration : Float
backDuration =
    2400


main : Program () Model Msg
main =
    Browser.element
        { init = \_ -> ( { offset = Parallax.center, baseline = Nothing, back = Parallax.backUnseen }, Cmd.none )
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

        Clicked onFlip ->
            let
                back =
                    Parallax.backFlipped model.back
            in
            if onFlip && back /= model.back then
                ( { model | back = back }, Process.sleep backDuration |> Task.perform (\_ -> BackShown) )

            else
                ( model, Cmd.none )

        BackShown ->
            ( { model | back = Parallax.backSettled model.back }, Cmd.none )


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
        , -- 裏返すボタン（ラベル）か、その入力（キーボードの Space）が押された
          Browser.Events.onClick
            (Decode.field "target"
                (Decode.map2 (||) (Parallax.within "idcard-flip") (Parallax.within "idcard-toggle"))
                |> Decode.map Clicked
            )
        ]


view : Model -> Html Msg
view model =
    Html.node "style" [] [ Html.text (Parallax.toCss ".top" model.offset ++ Parallax.backCss model.back) ]
