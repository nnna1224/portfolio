port module Islands.Settings exposing (main)

{-| サイト内の設定（site.adoc の SITE-13・SITE-14、ADR-0011）。ヘッダーに置く。

「Motion」の切り替えボタンを出し（状態は aria-pressed と、スイッチの塗りと丸の位置で示す）、切ったときは動きを止める CSS を <style> に書く。
設定は端末に保存する（assets/js/islands.js が localStorage を読み書きする。flags の stored と、ポート store）。

-}

import Browser
import Features.Settings as Settings exposing (Settings)
import Html exposing (Html)
import Html.Attributes as Attr
import Html.Events as Events
import Json.Decode as Decode


port store : String -> Cmd msg


type Msg
    = MotionToggled


main : Program Decode.Value Settings Msg
main =
    Browser.element
        { init = \flags -> ( Settings.decode (stored flags), Cmd.none )
        , update = update
        , subscriptions = \_ -> Sub.none
        , view = view
        }


stored : Decode.Value -> Maybe String
stored =
    Decode.decodeValue (Decode.field "stored" (Decode.nullable Decode.string))
        >> Result.toMaybe
        >> Maybe.andThen identity


update : Msg -> Settings -> ( Settings, Cmd Msg )
update msg settings =
    case msg of
        MotionToggled ->
            let
                next =
                    Settings.toggleMotion settings
            in
            ( next, store (Settings.encode next) )


view : Settings -> Html Msg
view settings =
    Html.div [ Attr.class "site-settings" ]
        [ Html.node "style" [] [ Html.text (Settings.toCss settings) ]
        , Html.button
            [ Attr.type_ "button"
            , Attr.class "site-settings-motion"
            , Attr.attribute "aria-pressed"
                (if Settings.motionOn settings then
                    "true"

                 else
                    "false"
                )
            , Events.onClick MotionToggled
            ]
            [ Html.text "Motion" ]
        ]
