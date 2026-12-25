module CardGestureTest exposing (suite)

import Expect
import Features.CardGesture as CardGesture
import Fuzz exposing (Fuzzer)
import Json.Decode as Decode
import Json.Encode as Encode
import Test exposing (Test, describe, fuzz, fuzz2, test)


{-| assets/js/islands.js がポート cardPointer に送る値。
-}
type alias Pointer =
    { phase : String
    , onCard : Bool
    , pointerType : String
    , pointerId : Int
    , x : Float
    , y : Float
    , time : Float
    , selected : Bool
    , onControl : Bool
    }


encode : Pointer -> Encode.Value
encode p =
    Encode.object
        [ ( "phase", Encode.string p.phase )
        , ( "onCard", Encode.bool p.onCard )
        , ( "pointerType", Encode.string p.pointerType )
        , ( "pointerId", Encode.int p.pointerId )
        , ( "x", Encode.float p.x )
        , ( "y", Encode.float p.y )
        , ( "time", Encode.float p.time )
        , ( "selected", Encode.bool p.selected )
        , ( "onControl", Encode.bool p.onControl )
        ]


{-| 原点・時刻 0 で押し始める。
-}
down : String -> Pointer
down pointerType =
    { phase = "down", onCard = True, pointerType = pointerType, pointerId = 1, x = 0, y = 0, time = 0, selected = False, onControl = False }


{-| 押し始めから (dx, dy) 動かし、dt ミリ秒後に離す。
-}
upAfter : Float -> Float -> Float -> Pointer -> Pointer
upAfter dx dy dt start =
    { start | phase = "up", x = start.x + dx, y = start.y + dy, time = start.time + dt }


{-| 値を順に受けたときの、最後の指示の名前（指示がない・読めないときは Nothing）。
-}
outcome : List Pointer -> Maybe String
outcome pointers =
    pointers
        |> List.foldl
            (\p ( tracker, _ ) ->
                case Decode.decodeValue CardGesture.event (encode p) of
                    Ok ev ->
                        CardGesture.step ev tracker

                    Err _ ->
                        ( tracker, Nothing )
            )
            ( CardGesture.idle, Nothing )
        |> Tuple.second
        |> Maybe.map CardGesture.commandName


{-| 押し始めと離したときの組。
-}
gesture : String -> Float -> Float -> Float -> Maybe String
gesture pointerType dx dy dt =
    let
        start =
            down pointerType
    in
    outcome [ start, upAfter dx dy dt start ]


{-| 指での押し始めと離したときの組。
-}
finger : Float -> Float -> Float -> Maybe String
finger =
    gesture "touch"


{-| どんな動き：横・縦の移動（px）と時間（ミリ秒）。
-}
movement : Fuzzer ( Float, Float, Float )
movement =
    Fuzz.triple (Fuzz.floatRange -400 400) (Fuzz.floatRange -400 400) (Fuzz.floatRange 0 2000)


anyKind : Fuzzer String
anyKind =
    Fuzz.oneOfValues [ "mouse", "touch", "pen", "" ]


suite : Test
suite =
    describe "Features.CardGesture"
        [ describe "[TOP-16] カードの上の操作を、US-T6 のルールでタップ・フリック・どちらでもないに分ける"
            [ fuzz movement "マウスはどう動かしてもフリック（裏返す）にならない" <|
                \( dx, dy, dt ) -> gesture "mouse" dx dy dt |> Expect.notEqual (Just "flip")
            , fuzz2 anyKind movement "文字が選ばれていれば、どんな動きでもどちらでもない" <|
                \kind ( dx, dy, dt ) ->
                    let
                        start =
                            down kind

                        release =
                            upAfter dx dy dt start
                    in
                    outcome [ start, { release | selected = True } ] |> Expect.equal Nothing
            , fuzz2 anyKind movement "リンク・ボタンの上で押し始めたら、どんな動きでもどちらでもない" <|
                \kind ( dx, dy, dt ) ->
                    let
                        start =
                            down kind
                    in
                    outcome [ { start | onControl = True }, upAfter dx dy dt start ] |> Expect.equal Nothing
            , test "例：指で左へ 80px・縦 10px・0.2 秒 → 裏返す" <|
                \_ -> finger -80 10 200 |> Expect.equal (Just "flip")
            , test "例：右へでも同じ" <|
                \_ -> finger 80 10 200 |> Expect.equal (Just "flip")
            , test "例：ペンでも同じ" <|
                \_ -> gesture "pen" -80 10 200 |> Expect.equal (Just "flip")
            , test "例：指で左へ 80px・縦 60px → どちらでもない（縦のスクロール）" <|
                \_ -> finger -80 60 200 |> Expect.equal Nothing
            , test "例：マウスで左へ 80px → どちらでもない（タップでもない）" <|
                \_ -> gesture "mouse" -80 0 200 |> Expect.equal Nothing
            , test "例：マウスのクリック → 開く" <|
                \_ -> gesture "mouse" 0 0 100 |> Expect.equal (Just "open")
            , test "例：指で 0.8 秒押して離す → どちらでもない（長押し）" <|
                \_ -> finger 0 0 800 |> Expect.equal Nothing
            , test "境界：横 48px は裏返し、47px は裏返さない" <|
                \_ -> [ finger 48 0 200, finger 47 0 200 ] |> Expect.equal [ Just "flip", Nothing ]
            , test "境界：横が縦のちょうど 2 倍は裏返す" <|
                \_ -> [ finger 80 40 200, finger 80 40.5 200 ] |> Expect.equal [ Just "flip", Nothing ]
            , test "境界：フリックは 0.4 秒（400ms）まで、401ms は裏返さない" <|
                \_ -> [ finger 80 0 400, finger 80 0 401 ] |> Expect.equal [ Just "flip", Nothing ]
            , test "境界：動き 10px はタップ、11px はタップでない" <|
                \_ -> [ finger 6 8 100, finger 0 11 100 ] |> Expect.equal [ Just "open", Nothing ]
            , test "境界：タップは 0.5 秒（500ms）まで、501ms はタップでない" <|
                \_ -> [ finger 0 0 500, finger 0 0 501 ] |> Expect.equal [ Just "open", Nothing ]
            , test "例：取り消し（cancel）の後に離す → どちらでもない" <|
                \_ ->
                    let
                        start =
                            down "touch"
                    in
                    outcome [ start, { start | phase = "cancel" }, upAfter -80 0 200 start ]
                        |> Expect.equal Nothing
            , test "例：別のポインター（pointerId が違う）を離す → どちらでもない" <|
                \_ ->
                    let
                        start =
                            down "touch"

                        release =
                            upAfter -80 0 200 start
                    in
                    outcome [ start, { release | pointerId = 2 } ] |> Expect.equal Nothing
            , test "例：2 本目の指が触れてから、2 本目を横に払って離す → どちらでもない" <|
                \_ ->
                    let
                        first =
                            down "touch"

                        second =
                            { first | pointerId = 2, time = 50 }
                    in
                    outcome [ first, second, upAfter -80 0 200 second ] |> Expect.equal Nothing
            , test "例：2 本目の指が触れてから、1 本目を横に払って離す → どちらでもない" <|
                \_ ->
                    let
                        first =
                            down "touch"
                    in
                    outcome [ first, { first | pointerId = 2, time = 50 }, upAfter -80 0 200 first ] |> Expect.equal Nothing
            , test "例：2 本目の指がカードの外に触れてから、カードの上の指を横に払って離す → どちらでもない" <|
                \_ ->
                    let
                        first =
                            down "touch"
                    in
                    outcome [ first, { first | pointerId = 2, time = 50, onCard = False }, upAfter -80 0 200 first ] |> Expect.equal Nothing
            , test "例：カードの外に指が触れたまま、カードの上で押し始めて横に払う → どちらでもない（カードの上の指が 2 本目）" <|
                \_ ->
                    let
                        first =
                            down "touch"
                    in
                    outcome [ { first | pointerId = 2, onCard = False }, first, upAfter -80 0 200 first ] |> Expect.equal Nothing
            , test "例：カードの外に触れた指を離してから、カードの上で横に払う → 裏返す" <|
                \_ ->
                    let
                        first =
                            down "touch"

                        outside =
                            { first | pointerId = 2, onCard = False }
                    in
                    outcome [ outside, upAfter 0 0 100 outside, first, upAfter -80 0 200 first ] |> Expect.equal (Just "flip")
            , test "例：同じポインターの押し始めが続いたら（離したのを受け取れなかった）、後の押し始めで判定する" <|
                \_ ->
                    let
                        first =
                            down "mouse"

                        again =
                            { first | time = 1000 }
                    in
                    outcome [ first, again, upAfter 0 0 100 again ] |> Expect.equal (Just "open")
            , test "例：押し始めずに離す → どちらでもない" <|
                \_ -> outcome [ upAfter 0 0 100 (down "touch") ] |> Expect.equal Nothing
            , test "例：知らない phase は読めない" <|
                \_ ->
                    let
                        start =
                            down "touch"
                    in
                    Decode.decodeValue CardGesture.event (encode { start | phase = "move" }) |> Expect.err
            ]
        ]
