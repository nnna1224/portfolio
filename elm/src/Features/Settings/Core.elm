module Features.Settings.Core exposing (Motion(..), Settings, decode, defaults, encode, motionOn, toCss, toggleMotion)

{-| サイト内の設定（docs/spec/site.adoc の SITE-13・SITE-14、ADR-0011）。副作用のない計算だけを置く。

いまは「動き」だけ。音を入れるときは、ここに項目を足す。

-}

import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode


type Motion
    = MotionOn
    | MotionOff


type alias Settings =
    { motion : Motion }


defaults : Settings
defaults =
    { motion = MotionOn }


toggleMotion : Settings -> Settings
toggleMotion s =
    { s
        | motion =
            case s.motion of
                MotionOn ->
                    MotionOff

                MotionOff ->
                    MotionOn
    }


{-| 端末に保存した文字列（JSON）から読む。ない・読めない項目は既定値にする。
-}
decode : Maybe String -> Settings
decode stored =
    stored
        |> Maybe.andThen (Decode.decodeString decoder >> Result.toMaybe)
        |> Maybe.withDefault defaults


decoder : Decoder Settings
decoder =
    Decode.map Settings
        (Decode.oneOf
            [ Decode.field "motion" Decode.bool
                |> Decode.map
                    (\on ->
                        if on then
                            MotionOn

                        else
                            MotionOff
                    )
            , Decode.succeed defaults.motion
            ]
        )


encode : Settings -> String
encode s =
    Encode.encode 0 (Encode.object [ ( "motion", Encode.bool (s.motion == MotionOn) ) ])


{-| 設定を CSS にする。動きを切ったときは、アニメーションと遷移、ページ間の移動の動き、
カードの傾きを止め、画面に入ったときに現れる要素（[data-reveal]）は最初から置いた状態にする。
-}
toCss : Settings -> String
toCss s =
    case s.motion of
        MotionOn ->
            ""

        MotionOff ->
            String.concat
                [ "*,*::before,*::after{animation:none!important;transition:none!important}"
                , "::view-transition-group(*),::view-transition-old(*),::view-transition-new(*){animation:none!important}"
                , ".top{--tilt-x:0!important;--tilt-y:0!important}"
                , "[data-reveal]{--in:-1!important}"
                ]


motionOn : Settings -> Bool
motionOn s =
    s.motion == MotionOn
