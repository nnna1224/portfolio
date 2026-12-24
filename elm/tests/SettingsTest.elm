module SettingsTest exposing (suite)

import Expect
import Features.Settings as Settings
import Fuzz
import Test exposing (Test, describe, fuzz, test)


suite : Test
suite =
    describe "Features.Settings"
        [ describe "[SITE-13] 設定は端末に保存した文字列から読み戻せ、読めないときは既定（動きあり）"
            [ fuzz Fuzz.bool "切り替えて保存した設定を、読み戻すと同じ" <|
                \flip ->
                    let
                        s =
                            if flip then
                                Settings.toggleMotion (Settings.decode Nothing)

                            else
                                Settings.decode Nothing
                    in
                    Settings.decode (Just (Settings.encode s)) |> Expect.equal s
            , fuzz Fuzz.string "でたらめな文字列は既定にする" <|
                \junk ->
                    Settings.decode (Just junk)
                        |> Settings.motionOn
                        |> (if junk == "{\"motion\":false}" then
                                Expect.equal False

                            else
                                Expect.equal True
                           )
            , test "保存がなければ動きあり" <|
                \_ -> Settings.decode Nothing |> Settings.motionOn |> Expect.equal True
            , test "項目が足りない・型が違うときも動きあり" <|
                \_ ->
                    [ "{}", "{\"motion\":\"no\"}", "null", "[]" ]
                        |> List.map (Just >> Settings.decode >> Settings.motionOn)
                        |> Expect.equal [ True, True, True, True ]
            ]
        , describe "[SITE-14] 動きを切ると、アニメーション・遷移・View Transitions・カードの傾き・画面に入ったときの動きを止める CSS を出す"
            [ test "動きありなら CSS は空" <|
                \_ -> Settings.decode Nothing |> Settings.toCss |> Expect.equal ""
            , test "動きなしなら、止めるための宣言をすべて含む" <|
                \_ ->
                    let
                        css =
                            Settings.decode Nothing |> Settings.toggleMotion |> Settings.toCss
                    in
                    [ "animation:none!important", "transition:none!important", "::view-transition-group(*)", "--tilt-x:0!important", "[data-reveal]{--in:-1!important}" ]
                        |> List.map (\part -> String.contains part css)
                        |> Expect.equal [ True, True, True, True, True ]
            , fuzz Fuzz.bool "2 回切り替えると元に戻る" <|
                \_ ->
                    Settings.decode Nothing
                        |> Settings.toggleMotion
                        |> Settings.toggleMotion
                        |> Expect.equal (Settings.decode Nothing)
            ]
        ]
