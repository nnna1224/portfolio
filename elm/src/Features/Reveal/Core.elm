module Features.Reveal.Core exposing (Box, State, entered, init, measured, toCss, unseen)

{-| 画面に入ったときに、最初の 1 回だけ現れる（docs/spec/top.adoc の TOP-12）。副作用のない計算だけを置く。

要素ごとに「もう見えたか」を持つ。一度見えた要素は、スクロールで戻っても見えたままにする（もう一度は動かさない）。
CSS の変数 --in を、まだ見えていない要素は 0（隠す）、見えた要素は 1（動いて現れる）にする。

-}

import Dict exposing (Dict)


{-| 要素がもう見えたか。Shown になったら Hidden には戻さない。
-}
type Visibility
    = Hidden
    | Shown


type State
    = State (Dict String Visibility)


{-| 要素の上端（文書の上からの px）と、画面の上端・高さ（同じく px）。
-}
type alias Box =
    { top : Float, viewportTop : Float, viewportHeight : Float }


init : List String -> State
init ids =
    ids
        |> List.map (\id -> ( id, Hidden ))
        |> Dict.fromList
        |> State


{-| 要素の上端が、画面の下端から 64px 上まで来たら見えたとする。画面より上にある要素も見えたとする。
-}
entered : Box -> Bool
entered b =
    b.top <= b.viewportTop + b.viewportHeight - 64


{-| 測った結果を足す。見えたら Shown にし、見えなかったときは何も変えない（Shown は戻らない）。知らない id は無視する。
-}
measured : String -> Bool -> State -> State
measured id seen (State d) =
    if seen then
        State (Dict.update id (Maybe.map (always Shown)) d)

    else
        State d


unseen : State -> List String
unseen (State d) =
    d
        |> Dict.filter (\_ visibility -> visibility == Hidden)
        |> Dict.keys


toCss : State -> String
toCss (State d) =
    d
        |> Dict.toList
        |> List.map (\( id, visibility ) -> "#" ++ id ++ "{--in:" ++ inValue visibility ++ "}")
        |> String.concat


{-| CSS の変数 --in の値。0 は隠す、1 は動いて現れる。
-}
inValue : Visibility -> String
inValue visibility =
    case visibility of
        Hidden ->
            "0"

        Shown ->
            "1"
