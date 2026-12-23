// data-elm-island で指定した Elm のモジュールを、その要素の位置で起動する（ADR-0002）
for (const node of document.querySelectorAll("[data-elm-island]")) {
  const name = node.dataset.elmIsland;
  const island = name.split(".").reduce((scope, key) => scope?.[key], globalThis.Elm);
  if (island === undefined) {
    console.error(`Elm のアイランド ${name} が見つかりません`);
    continue;
  }
  const flags = node.dataset.flags === undefined ? null : JSON.parse(node.dataset.flags);
  const app = island.init({ node, flags });

  // Elm では受け取れない window のイベントを、そのポートを持つアイランドにだけ渡す（ADR-0010）。
  // 傾きのない端末（beta・gamma が null）は何も送らない
  if (app.ports?.deviceOrientation) {
    addEventListener("deviceorientation", (event) => {
      if (event.beta === null || event.gamma === null) return;
      app.ports.deviceOrientation.send({
        beta: event.beta,
        gamma: event.gamma,
        angle: screen.orientation?.angle ?? 0,
      });
    });
  }
}
