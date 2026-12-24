module Islands.Reveal exposing (main)

{-| 画面に入ったときに、最初の 1 回だけ現れる（top.adoc の TOP-12、ADR-0006、ADR-0011）。

flags の ids の要素の位置を、まだ見えていないものだけ 0.15 秒ごとに測り、見えたら CSS の変数 --in を 1 にする。
どう現れるかは CSS が決める（@container style(--in: 1)）。すべて見えたら測るのをやめる。
要素が見つからないときは、隠したままにしないよう、見えたものとして扱う。

-}

import Browser
import Browser.Dom
import Features.Reveal as Reveal
import Html exposing (Html)
import Json.Decode as Decode
import Task
import Time


type Msg
    = Tick
    | Measured String (Result Browser.Dom.Error Browser.Dom.Element)


main : Program Decode.Value Reveal.State Msg
main =
    Browser.element
        { init =
            \flags ->
                let
                    state =
                        Reveal.init (ids flags)
                in
                ( state, measure state )
        , update = update
        , subscriptions = subscriptions
        , view = view
        }


ids : Decode.Value -> List String
ids =
    Decode.decodeValue (Decode.field "ids" (Decode.list Decode.string))
        >> Result.withDefault []


measure : Reveal.State -> Cmd Msg
measure state =
    Reveal.unseen state
        |> List.map (\id -> Browser.Dom.getElement id |> Task.attempt (Measured id))
        |> Cmd.batch


update : Msg -> Reveal.State -> ( Reveal.State, Cmd Msg )
update msg state =
    case msg of
        Tick ->
            ( state, measure state )

        Measured id (Ok el) ->
            ( Reveal.measured id
                (Reveal.entered
                    { top = el.element.y
                    , viewportTop = el.viewport.y
                    , viewportHeight = el.viewport.height
                    }
                )
                state
            , Cmd.none
            )

        Measured id (Err _) ->
            ( Reveal.measured id True state, Cmd.none )


subscriptions : Reveal.State -> Sub Msg
subscriptions state =
    if List.isEmpty (Reveal.unseen state) then
        Sub.none

    else
        Time.every 150 (\_ -> Tick)


view : Reveal.State -> Html Msg
view state =
    Html.node "style" [] [ Html.text (Reveal.toCss state) ]
