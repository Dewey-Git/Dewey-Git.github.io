/**
 * 灵魂契合题库 · 加载与解密（v14）
 * ------------------------------------------------------------
 * 题库、每题分值、券码、契合凭证全部在 private/quiz.enc.js 里，
 * 由 tools/build-quiz.js 用下面的 256 位随机口令做 PBKDF2(200k) + AES-256-GCM 加密。
 *
 * 安全边界（务必如实理解）：
 *   纯静态站点上，匿名访客要答题，浏览器就必须能解出题目和分值，
 *   所以这把口令必须随页面下发。这是「防随手窥探 / 杜绝弱口令猜测」级保护，
 *   不是密码学意义上的不可破解——能读 JS 并耐心还原的人终究解得开。
 *
 *   v16 起题库里【不再包含】soul 通道的免密钥令牌。解开题库最多知道题目、
 *   分值和券码，拿不到任何能打开私密内容的钥匙。370 / 400 分只发一串
 *   「契合凭证」，由本人核对后手工签发限时 / 一次性分享链接。
 *   真正的私密内容始终由主密钥 / 分享令牌保护，与本题库无关。
 *
 * 改题库 / 改分值 / 换券码：
 *   1. 编辑 data/quiz.json
 *   2. node tools/build-quiz.js   （会同步本文件的 SEAL 与密文）
 *   3. --new-proof 换凭证 / --new-dek 换口令
 */
(function () {
  "use strict";

  var C = window.CardCrypto;

  /* QUIZ-DEK：256 位随机口令（字符码形式，不写成明文字符串）。
   * 由 tools/build-quiz.js 生成并自动写回本行，请勿手工编辑。
   * 它必须随页面下发（静态站上匿名访客要解密题库），但不用于保护私密内容。 */
  var SEAL = [99, 101, 53, 99, 99, 53, 101, 56, 53, 53, 54, 56, 49, 53, 53, 49, 53, 99, 57, 100, 57, 54, 50, 50, 50, 48, 99, 102, 54, 101, 53, 97, 55, 53, 100, 49, 49, 54, 49, 54, 48, 48, 55, 55, 57, 98, 97, 99, 54, 98, 99, 102, 101, 50, 55, 51, 48, 53, 53, 48, 50, 56, 100, 57];

  var PASS = String.fromCharCode.apply(null, SEAL);
  var cache = null;

  function bad(msg) {
    var e = new Error(msg || "bad-bank");
    e.bank = true;
    return e;
  }

  function check(bank) {
    if (!bank || !Array.isArray(bank.pool) || !Array.isArray(bank.final)) {
      throw bad("missing");
    }
    /* v2 起题库只发契合凭证，不再内嵌免密钥令牌。
       挡住旧密文，避免「新页面 + 旧题库」把令牌又露出来。 */
    if (bank.v !== 2 || !bank.redeem || typeof bank.redeem.code !== "string") {
      throw bad("legacy");
    }
    if (bank.pool.length < 60 || bank.final.length < 10) throw bad("size");

    [bank.pool, bank.final].forEach(function (list) {
      list.forEach(function (item) {
        if (!item || typeof item.q !== "string" || !Array.isArray(item.o) || item.o.length < 2) {
          throw bad("shape");
        }
        item.o.forEach(function (opt) {
          if (!Array.isArray(opt) || typeof opt[0] !== "string" || typeof opt[1] !== "number") {
            throw bad("option");
          }
        });
      });
    });
    return bank;
  }

  async function load() {
    if (cache) return cache;
    if (!C || !C.hasSubtle) throw bad("no-crypto");

    if (!window.SOUL_QUIZ_ENC) {
      await C.loadScript("quiz.enc.js");
    }
    if (!window.SOUL_QUIZ_ENC) throw bad("missing");

    var data;
    try {
      data = await C.decryptPayload(window.SOUL_QUIZ_ENC, PASS);
    } catch (e) {
      throw bad("decrypt");
    }

    cache = check(data);
    return cache;
  }

  window.SoulBank = {
    load: load,
    /** 单题满分（每题四个选项，最高 10 分） */
    maxScore: 10
  };
})();
