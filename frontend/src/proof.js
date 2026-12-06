// Historical V2 receipt links, not a live activity feed or current wallet data.
// Kept in sync with contracts/docs/v2-top-up-proof.json by live.test.js.
export const V2_PROOF = {
  trigger: "0xbf5413aa9cea636fd692ee3acebf99cfb7b530a2bdf0512a850c64f32d5fe79c",
  steps: [
    { label: "Top-up 1 · HF 1.625", reaction: "0xfb43afdedb3261213d55d633f395f4d321e325ae6c5bf657b6530b73e762bbb0", callback: "0x3ddaac58bd607b507da3f0364e0fe2dd02ae0a8bbffb6793c6cc10a7380c090b" },
    { label: "Top-up 2 · HF 1.95", reaction: "0x3cf295f3175805980b542e2df7ec77ffb9e23b889a5366ec76fbf4569886e47a", callback: "0xd5c80ab100a8576d080a7617a93c1bce3b812f48fd6def5282557ee078e8af88" },
    { label: "Top-up 3 · HF ≥2.00", reaction: "0x5c6f78a14d5cd6f3671d88b7cbda2d8f4107ad67e1fb53561ec40da3e061ea06", callback: "0x4d8ccd34980ceefefd2557b8ad1a423aa80f11ecd1a21540517e19c90498e714" },
    { label: "Healthy skip · no spend", reaction: "0x0c108332c4e6eca349fef4381bb0681d66e739cb10eef89fa3656161e42c535e", callback: "0xc6aec81bdd0fb13ec24783208c416234c644b96ad32de947142fac742b02ff8a" },
  ],
};
