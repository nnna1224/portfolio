module Features.Parallax.Core exposing
    ( Offset
    , Orientation
    , Pointer
    , center
    , fromPointer
    , fromTilt
    , toCss
    , trackBaseline
    , within
    )

{-| Top の身分証カードの傾き（docs/spec/top.adoc の TOP-09・TOP-10）。副作用のない計算だけを置く。

ずれ（Offset）は横・縦とも -1〜1 にする。どれだけ動かすか（px）は CSS が決める。

-}

import Json.Decode as Decode exposing (Decoder)


{-| 横（x、右が正）と縦（y、下が正）のずれ。どちらも -1〜1。
-}
type alias Offset =
    { x : Float, y : Float }


{-| カーソルの位置と、画面（ビューポート）の大きさ（どれも CSS の px）。
-}
type alias Pointer =
    { x : Float, y : Float, width : Float, height : Float }


{-| 端末の傾き（deviceorientation の beta・gamma、度）と、画面の向き（screen.orientation.angle、度）。
-}
type alias Orientation =
    { beta : Float, gamma : Float, angle : Float }


center : Offset
center =
    { x = 0, y = 0 }


{-| -1〜1 に収める。NaN は 0 にする（Basics.clamp は NaN をそのまま返すため）。
-}
unit : Float -> Float
unit v =
    if isNaN v then
        0

    else
        clamp -1 1 v


{-| 画面の中央で 0、端で ±1。大きさが 0 以下なら中央とみなす。
-}
fromPointer : Pointer -> Offset
fromPointer p =
    if p.width <= 0 || p.height <= 0 then
        center

    else
        { x = unit (p.x / p.width * 2 - 1)
        , y = unit (p.y / p.height * 2 - 1)
        }


{-| この角度（度）だけ傾けると端（±1）になる。
-}
maxTilt : Float
maxTilt =
    20


{-| 基準の傾きからの差を、画面の向きに合わせて横・縦のずれにする。
-}
fromTilt : Orientation -> Orientation -> Offset
fromTilt baseline now =
    let
        db =
            now.beta - baseline.beta

        dg =
            now.gamma - baseline.gamma

        ( dx, dy ) =
            case modBy 360 (round now.angle) of
                90 ->
                    ( db, -dg )

                180 ->
                    ( -dg, -db )

                270 ->
                    ( -db, dg )

                _ ->
                    ( dg, db )
    in
    { x = unit (dx / maxTilt), y = unit (dy / maxTilt) }


{-| 基準の傾きを、今の傾きへ少しずつ寄せる。持ち方を変えても、しばらくすると中央に戻る。
最初の値はそのまま基準にする。
-}
trackBaseline : Maybe Orientation -> Orientation -> Orientation
trackBaseline baseline now =
    case baseline of
        Nothing ->
            now

        Just b ->
            { beta = b.beta + (now.beta - b.beta) * 0.02
            , gamma = b.gamma + (now.gamma - b.gamma) * 0.02
            , angle = now.angle
            }


{-| イベントの対象が、そのクラスを持つ要素（自身か祖先）の中にあるか。
SVG の要素の className は文字列でないので、クラスがないものとして扱う。
-}
within : String -> Decoder Bool
within className =
    Decode.oneOf
        [ Decode.null False
        , Decode.map2 (||)
            (Decode.oneOf
                [ Decode.field "className" Decode.string |> Decode.map (String.words >> List.member className)
                , Decode.succeed False
                ]
            )
            (Decode.oneOf
                [ Decode.field "parentElement" (Decode.lazy (\_ -> within className))
                , Decode.succeed False
                ]
            )
        ]


{-| CSS の変数にする（小数 3 桁）。
-}
toCss : String -> Offset -> String
toCss selector o =
    selector ++ "{--tilt-x:" ++ fixed o.x ++ ";--tilt-y:" ++ fixed o.y ++ "}"


fixed : Float -> String
fixed v =
    String.fromFloat (toFloat (round (v * 1000)) / 1000)
