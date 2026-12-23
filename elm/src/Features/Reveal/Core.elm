module Features.Reveal.Core exposing (Box, State, entered, init, measured, toCss, unseen)

{-| 画面に入ったときに、最初の 1 回だけ現れる（docs/spec/top.adoc の TOP-12）。副作用のない計算だけを置く。

要素ごとに「もう見えたか」を持つ。一度見えた要素は、スクロールで戻っても見えたままにする（もう一度は動かさない）。
CSS の変数 --in を、まだ見えていない要素は 0（隠す）、見えた要素は 1（動いて現れる）にする。

-}

import Dict exposing (Dict)


type State
    = State (Dict String Bool)


{-| 要素の上端（文書の上からの px）と、画面の上端・高さ（同じく px）。
-}
type alias Box =
    { top : Float, viewportTop : Float, viewportHeight : Float }


init : List String -> State
init ids =
    State (Dict.fromList (List.map (\id -> ( id, False )) ids))


{-| 要素の上端が、画面の下端から 64px 上まで来たら見えたとする。画面より上にある要素も見えたとする。
-}
entered : Box -> Bool
entered b =
    b.top <= b.viewportTop + b.viewportHeight - 64


{-| 測った結果を足す。見えたかどうかは、一度 True になれば戻らない。知らない id は無視する。
-}
measured : String -> Bool -> State -> State
measured id seen (State d) =
    State (Dict.update id (Maybe.map (\was -> was || seen)) d)


unseen : State -> List String
unseen (State d) =
    Dict.foldr
        (\id seen acc ->
            if seen then
                acc

            else
                id :: acc
        )
        []
        d


toCss : State -> String
toCss (State d) =
    Dict.foldr
        (\id seen acc ->
            "#"
                ++ id
                ++ "{--in:"
                ++ (if seen then
                        "1"

                    else
                        "0"
                   )
                ++ "}"
                ++ acc
        )
        ""
        d
