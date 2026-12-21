module SliceBoundaryTest exposing (suite)

import Expect
import Fuzz exposing (Fuzzer)
import Generated.Imports
import SliceBoundary exposing (mayImport)
import Test exposing (Test, describe, fuzz, fuzz2, test)


{-| モジュール名の 1 区切り（大文字で始まる英字）。
-}
segment : Fuzzer String
segment =
    Fuzz.map2 (\head rest -> String.fromList (head :: rest))
        (Fuzz.map Char.fromCode (Fuzz.intRange 65 90))
        (Fuzz.listOfLengthBetween 0 6 (Fuzz.map Char.fromCode (Fuzz.intRange 97 122)))


{-| prefix の下にある、区切りが 1〜3 個のモジュール名。
-}
moduleUnder : String -> Fuzzer String
moduleUnder prefix =
    Fuzz.listOfLengthBetween 1 3 segment
        |> Fuzz.map (\segments -> String.join "." (prefix :: segments))


{-| スライスの公開 API か内部のモジュール。
-}
moduleOfSlice : String -> Fuzzer String
moduleOfSlice slice =
    Fuzz.oneOf
        [ Fuzz.constant ("Features." ++ slice)
        , moduleUnder ("Features." ++ slice)
        ]


outsideModule : Fuzzer String
outsideModule =
    Fuzz.oneOf [ moduleUnder "Islands", moduleUnder "Shared", Fuzz.constant "Main" ]


suite : Test
suite =
    describe "スライスの境界"
        [ fuzz (segment |> Fuzz.andThen (\slice -> Fuzz.pair (moduleOfSlice slice) (moduleOfSlice slice)))
            "[SB-01] スライスの中のモジュールは、同じスライスのどのモジュールでも import できる"
          <|
            \( importer, target ) -> mayImport importer target |> Expect.equal True
        , fuzz2 outsideModule
            segment
            "[SB-02] スライスの外からは公開 API を import できる"
          <|
            \importer slice -> mayImport importer ("Features." ++ slice) |> Expect.equal True
        , fuzz2 outsideModule
            (segment |> Fuzz.andThen (\slice -> moduleUnder ("Features." ++ slice)))
            "[SB-02] スライスの外からはスライスの内部を import できない"
          <|
            \importer target -> mayImport importer target |> Expect.equal False
        , fuzz
            (segment
                |> Fuzz.andThen
                    (\slice ->
                        -- 末尾に区切りを足して、必ず別のスライスにする
                        Fuzz.pair (moduleOfSlice slice) (moduleOfSlice (slice ++ "x"))
                    )
            )
            "[SB-03] スライスは別のスライスを、公開 API も含めて import しない"
          <|
            \( importer, target ) -> mayImport importer target |> Expect.equal False
        , test "[SB-04] elm/src のすべての import が SB-01〜03 を守っている" <|
            \_ ->
                Generated.Imports.all
                    |> List.filter (\( importer, target ) -> not (mayImport importer target))
                    |> Expect.equalLists []
        ]
