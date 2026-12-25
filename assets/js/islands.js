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

  // 身分証カードの上のタップとフリック（ADR-0013）。押し始めは、カード（.idcard）の中かどうか（onCard）を添えて送る
  // （カードの外の押し始めは、2 本目の指として判定をやめさせる）。離したとき・取り消しも送る（アイランドが pointerId で押し始めと組にする）
  if (app.ports?.cardPointer) {
    const send = (phase) => (event) => {
      const selection = getSelection();
      app.ports.cardPointer.send({
        phase,
        onCard: event.target.closest?.(".idcard") != null,
        pointerType: event.pointerType,
        pointerId: event.pointerId,
        x: event.clientX,
        y: event.clientY,
        time: event.timeStamp,
        selected: selection !== null && !selection.isCollapsed && selection.toString() !== "",
        onControl: event.target.closest?.("a, button, label, input, summary") != null,
      });
    };
    addEventListener("pointerdown", send("down"));
    addEventListener("pointerup", send("up"));
    addEventListener("pointercancel", send("cancel"));
  }
  // アイランドの指示で、拡大（#idcard-zoom）と裏返し（#idcard-flip）のチェックボックスを押す。
  // 開く・閉じるは、今の状態と違うときだけ押す。開いた直後の 1 回のクリックは捨てる：指のタップに続くクリックは、
  // 拡大で配置が変わった後に当たり判定をし直すので、カードの外の面（閉じる）に当たることがあるため
  if (app.ports?.cardCommand) {
    app.ports.cardCommand.subscribe((command) => {
      const zoom = document.getElementById("idcard-zoom");
      const target = {
        open: zoom?.checked === false ? zoom : null,
        close: zoom?.checked === true ? zoom : null,
        flip: document.getElementById("idcard-flip"),
      }[command];
      target?.click();
      if (command === "open" && target) {
        const swallow = (event) => {
          event.preventDefault();
          event.stopPropagation();
        };
        addEventListener("click", swallow, { capture: true, once: true });
        setTimeout(() => removeEventListener("click", swallow, { capture: true }), 500);
      }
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
