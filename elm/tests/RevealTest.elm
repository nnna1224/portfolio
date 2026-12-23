module RevealTest exposing (suite)

import Expect
import Features.Reveal as Reveal
import Fuzz exposing (Fuzzer)
import Test exposing (Test, describe, fuzz, test)


ids : List String
ids =
    [ "profile", "works", "work-1", "contact" ]


{-| 測った結果の列（どの要素か、見えたか）。
-}
events : Fuzzer (List ( String, Bool ))
events =
    Fuzz.list (Fuzz.pair (Fuzz.oneOfValues ("unknown" :: ids)) Fuzz.bool)


run : List ( String, Bool ) -> Reveal.State
run =
    List.foldl (\( id, seen ) -> Reveal.measured id seen) (Reveal.init ids)


suite : Test
suite =
    describe "[TOP-12] 画面に入った要素は、最初の 1 回だけ現れ、その後は見えたまま"
        [ test "はじめはすべて見えていない（--in:0）" <|
            \_ ->
                Reveal.init ids
                    |> Reveal.toCss
                    |> Expect.equal "#contact{--in:0}#profile{--in:0}#work-1{--in:0}#works{--in:0}"
        , fuzz events "一度見えた要素は、その後どう測っても見えたまま（戻って隠れない）" <|
            \es ->
                let
                    seenOnce =
                        es |> List.filter Tuple.second |> List.map Tuple.first
                in
                Reveal.unseen (run es)
                    |> List.filter (\id -> List.member id seenOnce)
                    |> Expect.equal []
        , fuzz events "見えていない要素は、一度も見えたと測られていないものだけ" <|
            \es ->
                Reveal.unseen (run es)
                    |> Expect.equal (List.filter (\id -> not (List.member ( id, True ) es)) (List.sort ids))
        , test "知らない id は無視する" <|
            \_ -> Reveal.measured "nope" True (Reveal.init ids) |> Reveal.unseen |> Expect.equal (List.sort ids)
        , test "見えた要素は --in:1" <|
            \_ ->
                Reveal.init [ "a", "b" ]
                    |> Reveal.measured "b" True
                    |> Reveal.toCss
                    |> Expect.equal "#a{--in:0}#b{--in:1}"
        , describe "画面の下端から 64px 上に要素の上端が来たら見えた"
            [ test "下端から 64px 上は見えた" <|
                \_ -> Reveal.entered { top = 836, viewportTop = 0, viewportHeight = 900 } |> Expect.equal True
            , test "それより下は見えていない" <|
                \_ -> Reveal.entered { top = 837, viewportTop = 0, viewportHeight = 900 } |> Expect.equal False
            , test "スクロールした分だけずれる" <|
                \_ -> Reveal.entered { top = 1500, viewportTop = 700, viewportHeight = 900 } |> Expect.equal True
            , test "画面より上の要素も見えた" <|
                \_ -> Reveal.entered { top = 0, viewportTop = 2000, viewportHeight = 900 } |> Expect.equal True
            ]
        ]
