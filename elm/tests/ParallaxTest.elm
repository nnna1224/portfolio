module ParallaxTest exposing (suite)

import Expect
import Features.Parallax as Parallax exposing (Offset)
import Fuzz exposing (Fuzzer)
import Json.Decode as Decode
import Json.Encode as Encode
import Test exposing (Test, describe, fuzz, fuzz2, test)


{-| CSS に書き出す --tilt-x・--tilt-y の値（Offset は不透明なので、出力から読む）。
-}
tilts : Offset -> List (Maybe Float)
tilts o =
    Parallax.toCss "" o
        |> String.slice 1 -1
        |> String.split ";"
        |> List.map (String.split ":" >> List.drop 1 >> List.head >> Maybe.andThen String.toFloat)


inUnit : Offset -> Expect.Expectation
inUnit o =
    tilts o
        |> List.map (Maybe.map (\v -> -1 <= v && v <= 1))
        |> Expect.equal [ Just True, Just True ]


{-| 例の比較用。セレクター .t に --tilt-x・--tilt-y を書いた形。
-}
css : Offset -> String
css =
    Parallax.toCss ".t"


{-| NaN と無限大を含む値。
-}
anyFloat : Fuzzer Float
anyFloat =
    Fuzz.oneOf [ Fuzz.niceFloat, Fuzz.float, Fuzz.constant (0 / 0), Fuzz.constant (1 / 0), Fuzz.constant (-1 / 0) ]


orientation : Fuzzer Parallax.Orientation
orientation =
    Fuzz.map3 (\b g a -> { beta = b, gamma = g, angle = a }) anyFloat anyFloat (Fuzz.oneOfValues [ 0, 90, 180, 270, -90 ])


{-| 祖先をたどれる、DOM の要素に似た JSON。classes は自身から祖先への順。
-}
element : List String -> Encode.Value
element classes =
    case classes of
        [] ->
            Encode.null

        c :: rest ->
            Encode.object [ ( "className", Encode.string c ), ( "parentElement", element rest ) ]


suite : Test
suite =
    describe "Features.Parallax"
        [ describe "[TOP-09] カードの傾きの値は横・縦とも -1〜1 で、画面の中央と基準の傾きで 0"
            [ fuzz2 (Fuzz.pair anyFloat anyFloat) (Fuzz.pair anyFloat anyFloat) "カーソルのずれは -1〜1" <|
                \( x, y ) ( w, h ) ->
                    Parallax.fromPointer { x = x, y = y, width = w, height = h } |> inUnit
            , fuzz2 orientation orientation "傾きのずれは -1〜1" <|
                \baseline now -> Parallax.fromTilt baseline now |> inUnit
            , fuzz (Fuzz.pair (Fuzz.floatRange 1 4000) (Fuzz.floatRange 1 4000)) "画面の中央で 0" <|
                \( w, h ) ->
                    Parallax.fromPointer { x = w / 2, y = h / 2, width = w, height = h }
                        |> Expect.equal Parallax.center
            , fuzz orientation "基準と同じ傾きで 0" <|
                \o ->
                    if isNaN o.beta || isNaN o.gamma || isInfinite o.beta || isInfinite o.gamma then
                        Expect.pass

                    else
                        Parallax.fromTilt o o |> Expect.equal Parallax.center
            , test "例：左上の角で (-1, -1)、右下の角で (1, 1)" <|
                \_ ->
                    ( css (Parallax.fromPointer { x = 0, y = 0, width = 800, height = 600 })
                    , css (Parallax.fromPointer { x = 800, y = 600, width = 800, height = 600 })
                    )
                        |> Expect.equal ( ".t{--tilt-x:-1;--tilt-y:-1}", ".t{--tilt-x:1;--tilt-y:1}" )
            , test "例：縦持ちで右に 10 度傾けると右へ半分、横持ち（90 度）では前に 10 度傾けると右へ半分" <|
                \_ ->
                    ( css (Parallax.fromTilt { beta = 40, gamma = 0, angle = 0 } { beta = 40, gamma = 10, angle = 0 })
                    , css (Parallax.fromTilt { beta = 0, gamma = 0, angle = 90 } { beta = 10, gamma = 0, angle = 90 })
                    )
                        |> Expect.equal ( ".t{--tilt-x:0.5;--tilt-y:0}", ".t{--tilt-x:0.5;--tilt-y:0}" )
            , test "例：最初の傾きを基準にし、その後は少しずつ寄せる" <|
                \_ ->
                    let
                        first =
                            { beta = 40, gamma = 0, angle = 0 }
                    in
                    ( Parallax.trackBaseline Nothing first
                    , Parallax.trackBaseline (Just first) { beta = 50, gamma = 10, angle = 0 } |> .gamma
                    )
                        |> Expect.equal ( first, 0.2 )
            , test "CSS の変数は小数 3 桁" <|
                \_ ->
                    Parallax.fromPointer { x = 1.12345, y = 0, width = 2, height = 2 }
                        |> Parallax.toCss ".cover"
                        |> Expect.equal ".cover{--tilt-x:0.123;--tilt-y:-1}"
            ]
        , describe "[TOP-10] カーソルが身分証（.idcard）の中にあるかを、イベントの対象とその祖先のクラスで決める"
            [ test "例：祖先に idcard があれば中、なければ外、対象がなければ外" <|
                \_ ->
                    List.map (Decode.decodeValue (Parallax.within "idcard"))
                        [ element [ "idcard-title", "idcard-head", "idcard idcard-front", "cover" ]
                        , element [ "work-card", "featured" ]
                        , Encode.null
                        ]
                        |> Expect.equal [ Ok True, Ok False, Ok False ]
            , test "例：className が文字列でない要素（SVG）は、クラスがないものとして祖先をたどる" <|
                \_ ->
                    Encode.object [ ( "className", Encode.object [] ), ( "parentElement", element [ "idcard" ] ) ]
                        |> Decode.decodeValue (Parallax.within "idcard")
                        |> Expect.equal (Ok True)
            , test "例：クラス名の一部が一致するだけ（idcard-stage）では中としない" <|
                \_ ->
                    element [ "idcard-stage", "cover" ]
                        |> Decode.decodeValue (Parallax.within "idcard")
                        |> Expect.equal (Ok False)
            ]
        , describe "[TOP-13] カードの裏の行が順に現れるのは、最初に裏返したときだけ"
            [ test "はじめは裏の CSS を出さない" <|
                \_ -> Parallax.backCss Parallax.backUnseen |> Expect.equal ""
            , test "裏返して現れ終わると、行を止まった状態で見せる CSS を出す" <|
                \_ ->
                    Parallax.backUnseen
                        |> Parallax.backFlipped
                        |> Parallax.backSettled
                        |> Parallax.backCss
                        |> String.contains "transition:none"
                        |> Expect.equal True
            , fuzz (Fuzz.list Fuzz.bool) "現れ終わった後は、何度裏返しても戻らない" <|
                \flips ->
                    let
                        settled =
                            Parallax.backUnseen |> Parallax.backFlipped |> Parallax.backSettled
                    in
                    List.foldl
                        (\flip b ->
                            if flip then
                                Parallax.backFlipped b

                            else
                                Parallax.backSettled b
                        )
                        settled
                        flips
                        |> Expect.equal settled
            , test "裏返す前に「現れ終わった」が来ても、出そろったことにしない" <|
                \_ -> Parallax.backUnseen |> Parallax.backSettled |> Parallax.backCss |> Expect.equal ""
            ]
        ]
