// data-elm-island で指定した Elm のモジュールを、その要素の位置で起動する（ADR-0002）
for (const node of document.querySelectorAll("[data-elm-island]")) {
  const name = node.dataset.elmIsland;
  const island = name.split(".").reduce((scope, key) => scope?.[key], globalThis.Elm);
  if (island === undefined) {
    console.error(`Elm のアイランド ${name} が見つかりません`);
    continue;
  }
  const flags = node.dataset.flags === undefined ? null : JSON.parse(node.dataset.flags);
  island.init({ node, flags });
}
