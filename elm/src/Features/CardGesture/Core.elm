module Features.CardGesture.Core exposing
    ( Command
    , Event
    , Tracker
    , close
    , commandName
    , event
    , idle
    , step
    )

{-| 身分証カードの上のタップとフリックの判定（docs/spec/top.adoc の US-T6・TOP-16、ADR-0013）。副作用のない計算だけを置く。

押し始め（down）と、同じポインターを離したとき（up）の組で、「開く」「裏返す」「なし」を決める。

-}

import Json.Decode as Decode exposing (Decoder)
import Set exposing (Set)


{-| ポインターの種類（PointerEvent.pointerType）。知らない種類は Other にする。
-}
type PointerKind
    = Mouse
    | Touch
    | Pen
    | Other


{-| 位置（clientX・clientY、CSS の px）と時刻（event.timeStamp、ミリ秒）。
-}
type alias Moment =
    { x : Float, y : Float, time : Float }


{-| 押し始め。onControl はリンク・ボタンなどの上で押し始めたか。
-}
type alias Press =
    { id : Int, kind : PointerKind, at : Moment, onControl : Bool }


{-| 離したとき。selected は文字が選ばれているか。
-}
type alias Release =
    { id : Int, at : Moment, selected : Bool }


{-| ポートで受けるポインターの出来事。Elsewhere はカードの外での押し始め、cancel はポインターの番号だけを持つ。
-}
type Event
    = Down Press
    | Elsewhere Int
    | Up Release
    | Cancel Int


{-| 判定しているカードの上の押し始め（なければ Nothing）と、いま押されているポインターの番号（カードの外を含む）。
-}
type Tracker
    = Tracker { pressed : Maybe Press, down : Set Int }


{-| チェックボックスへの指示。
-}
type Command
    = Open
    | Close
    | Flip


idle : Tracker
idle =
    Tracker { pressed = Nothing, down = Set.empty }


close : Command
close =
    Close


{-| ポート cardCommand に送る名前。
-}
commandName : Command -> String
commandName command =
    case command of
        Open ->
            "open"

        Close ->
            "close"

        Flip ->
            "flip"


{-| 出来事を受けて、押しているポインターを進め、指示があれば返す。
ほかのポインター（2 本目の指。カードの外を含む）が押されているあいだの押し始めは判定しない（US-T6）。
判定している押し始めの後にほかのポインターが触れたら、判定をやめる。離したとき・取り消しは、同じ番号の押し始めとだけ組にする。
同じ番号の押し始めが続いたとき（離したのを受け取れなかった）は、後の押し始めで判定する。
-}
step : Event -> Tracker -> ( Tracker, Maybe Command )
step ev (Tracker t) =
    case ev of
        Down press ->
            ( Tracker
                { down = Set.insert press.id t.down
                , pressed =
                    if Set.isEmpty (Set.remove press.id t.down) then
                        Just press

                    else
                        Nothing
                }
            , Nothing
            )

        Elsewhere id ->
            ( Tracker { down = Set.insert id t.down, pressed = Nothing }, Nothing )

        Up release ->
            released release.id t |> Tuple.mapSecond (Maybe.andThen (\press -> judge press release))

        Cancel id ->
            released id t |> Tuple.mapSecond (always Nothing)


{-| 番号 id のポインターを離した。判定していた押し始めなら、それを返して判定をやめる。
-}
released : Int -> { pressed : Maybe Press, down : Set Int } -> ( Tracker, Maybe Press )
released id t =
    let
        down =
            Set.remove id t.down
    in
    case t.pressed of
        Just press ->
            if press.id == id then
                ( Tracker { pressed = Nothing, down = down }, Just press )

            else
                ( Tracker { t | down = down }, Nothing )

        Nothing ->
            ( Tracker { t | down = down }, Nothing )


{-| US-T6 のしきい値。境界の値は含める。
-}
judge : Press -> Release -> Maybe Command
judge press release =
    let
        dx =
            abs (release.at.x - press.at.x)

        dy =
            abs (release.at.y - press.at.y)

        dt =
            release.at.time - press.at.time

        byFinger =
            press.kind == Touch || press.kind == Pen
    in
    if press.onControl || release.selected then
        Nothing

    else if byFinger && dx >= 48 && dx >= 2 * dy && dt <= 400 then
        Just Flip

    else if dx * dx + dy * dy <= 10 * 10 && dt <= 500 then
        Just Open

    else
        Nothing


{-| assets/js/islands.js がポート cardPointer に送る値を読む。
-}
event : Decoder Event
event =
    Decode.field "phase" Decode.string
        |> Decode.andThen
            (\phase ->
                case phase of
                    "down" ->
                        Decode.field "onCard" Decode.bool
                            |> Decode.andThen
                                (\onCard ->
                                    if onCard then
                                        Decode.map4 Press pointerId kind moment (Decode.field "onControl" Decode.bool)
                                            |> Decode.map Down

                                    else
                                        Decode.map Elsewhere pointerId
                                )

                    "up" ->
                        Decode.map3 Release pointerId moment (Decode.field "selected" Decode.bool)
                            |> Decode.map Up

                    "cancel" ->
                        Decode.map Cancel pointerId

                    _ ->
                        Decode.fail ("phase が down・up・cancel のどれでもない：" ++ phase)
            )


pointerId : Decoder Int
pointerId =
    Decode.field "pointerId" Decode.int


kind : Decoder PointerKind
kind =
    Decode.field "pointerType" Decode.string
        |> Decode.map
            (\name ->
                case name of
                    "mouse" ->
                        Mouse

                    "touch" ->
                        Touch

                    "pen" ->
                        Pen

                    _ ->
                        Other
            )


moment : Decoder Moment
moment =
    Decode.map3 Moment
        (Decode.field "x" Decode.float)
        (Decode.field "y" Decode.float)
        (Decode.field "time" Decode.float)
