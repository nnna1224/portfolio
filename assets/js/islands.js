// data-elm-island で指定した Elm のモジュールを、その要素の位置で起動する（ADR-0002）
for (const node of document.querySelectorAll("[data-elm-island]")) {
  const name = node.dataset.elmIsland;
  const island = name.split(".").reduce((scope, key) => scope?.[key], globalThis.Elm);
  if (island === undefined) {
    console.error(`Elm のアイランド ${name} が見つかりません`);
    continue;
  }
  const flags = node.dataset.flags === undefined ? null : JSON.parse(node.dataset.flags);
  // data-storage を持つアイランドには、その名前で端末に保存した文字列を flags の stored で渡し、
  // ポート store で受けた文字列を保存する（ADR-0011）。保存できない環境（プライベートモードなど）では保存しない
  const key = node.dataset.storage;
  const app = island.init({
    node,
    flags: key === undefined ? flags : { ...flags, stored: load(key) },
  });
  if (key !== undefined && app.ports?.store) {
    app.ports.store.subscribe((value) => save(key, value));
  }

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

function load(key) {
  try {
    return localStorage.getItem(key);
  } catch {
    return null;
  }
}

function save(key, value) {
  try {
    localStorage.setItem(key, value);
  } catch {
    // 保存できなくても、このページの中では設定が効いている
  }
}
