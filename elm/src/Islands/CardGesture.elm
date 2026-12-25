port module Islands.CardGesture exposing (main)

{-| Top の身分証カードの上のタップとフリック（top.adoc の US-T6・TOP-16、ADR-0013）。

assets/js/islands.js がポート cardPointer に送るポインターの値を判定に渡し、
「開く」「閉じる」「裏返す」をポート cardCommand で返す（JS が対応するチェックボックスを押す）。
Esc キーでは「閉じる」を返す。何も描かない。

-}

import Browser
import Browser.Events
import Features.CardGesture as CardGesture exposing (Command, Tracker)
import Html exposing (Html)
import Json.Decode as Decode


{-| カードの上の pointerdown と、pointerup・pointercancel の値。
-}
port cardPointer : (Decode.Value -> msg) -> Sub msg


{-| "open"・"close"・"flip"。
-}
port cardCommand : String -> Cmd msg


type Msg
    = Pointed Decode.Value
    | Escaped


main : Program () Tracker Msg
main =
    Browser.element
        { init = \_ -> ( CardGesture.idle, Cmd.none )
        , update = update
        , subscriptions = \_ -> subscriptions
        , view = view
        }


update : Msg -> Tracker -> ( Tracker, Cmd Msg )
update msg tracker =
    case msg of
        Pointed value ->
            Decode.decodeValue CardGesture.event value
                |> Result.map (\ev -> CardGesture.step ev tracker |> Tuple.mapSecond (Maybe.map send >> Maybe.withDefault Cmd.none))
                |> Result.withDefault ( tracker, Cmd.none )

        Escaped ->
            ( tracker, send CardGesture.close )


send : Command -> Cmd Msg
send =
    CardGesture.commandName >> cardCommand


subscriptions : Sub Msg
subscriptions =
    Sub.batch
        [ cardPointer Pointed
        , Browser.Events.onKeyDown
            (Decode.field "key" Decode.string
                |> Decode.andThen
                    (\key ->
                        if key == "Escape" then
                            Decode.succeed Escaped

                        else
                            Decode.fail key
                    )
            )
        ]


view : Tracker -> Html Msg
view _ =
    Html.text ""
