module SliceBoundary exposing (Location(..), locate, mayImport)

{-| スライスの境界の規則（ADR-0002、SB-01〜03）。モジュール名で判定する。

  - `Features.<Slice>` はスライスの公開 API。
  - `Features.<Slice>.…` はスライスの内部。
  - それ以外（`Islands.…` など）はスライスの外。

-}


type Location
    = Outside
    | PublicApi String
    | Internal String


locate : String -> Location
locate moduleName =
    case String.split "." moduleName of
        [ "Features", slice ] ->
            PublicApi slice

        "Features" :: slice :: _ :: _ ->
            Internal slice

        _ ->
            Outside


sliceOf : Location -> Maybe String
sliceOf location =
    case location of
        Outside ->
            Nothing

        PublicApi slice ->
            Just slice

        Internal slice ->
            Just slice


{-| importer が target を import してよいか。

  - スライスの中は自由に import できる。
  - スライスの外からは、公開 API だけを import できる。
  - スライス同士は（公開 API も含めて）import しない。

-}
mayImport : String -> String -> Bool
mayImport importer target =
    case locate target of
        Outside ->
            True

        PublicApi slice ->
            sliceOf (locate importer) |> Maybe.map ((==) slice) |> Maybe.withDefault True

        Internal slice ->
            sliceOf (locate importer) == Just slice
