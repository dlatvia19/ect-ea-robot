# Telegram setup for EnigmaSMC EA

The EA talks to Telegram with the Bot API over HTTPS (`WebRequest` to `api.telegram.org`). You need two things: a **bot token** and your **chat id**. Neither goes anywhere except the EA inputs on your own MT5.

## 1. Create the bot (BotFather)

1. In Telegram, open **@BotFather** and send `/newbot`.
2. Give it a name (e.g. `Enigma SMC EA`) and a username ending in `bot` (e.g. `enigma_smc_ea_bot`).
3. BotFather replies with a token like `123456789:AAE...`. **Keep it private** — anyone with it can control your EA. Never post it in a group or a screenshot.
4. Open your new bot in Telegram and send it `/start` (a bot cannot message you first).

> You can reuse an existing bot (for example the trading-signals bot), but a **separate bot for the EA is cleaner**: its commands (`/start`, `/stop`, `/close`) would otherwise clash with the signals bot. If you do reuse one, the EA only reacts to messages in the chat id you put in its inputs.

## 2. Get your chat id

1. Send any message (e.g. `hi`) to your EA bot.
2. In a browser, open `https://api.telegram.org/bot<YOUR_TOKEN>/getUpdates` (replace `<YOUR_TOKEN>` with the token from step 1).
3. Find `"chat":{"id":123456789,...}` in the result — that number is your chat id. (If nothing shows, send the bot another message first.)
4. Alternative: message **@userinfobot** in Telegram — it replies with your id.

## 3. Put them in the EA

In MT5, when you attach `EnigmaSMC_EA` to the chart (or later via the EA's Inputs tab):

- `InpTelegramToken` = the token from BotFather
- `InpTelegramChatId` = your chat id (numbers only, e.g. `5549247124`)
- Leave `InpStartEnabled = false` on live charts.

Also in MT5: **Tools → Options → Expert Advisors → Allow WebRequest for listed URL** and add exactly:

```
https://api.telegram.org
```

Without that entry, MT5 blocks every Telegram call and the EA runs dashboard-only.

## 4. Commands

Send these to the EA bot in Telegram (from the chat id in the inputs — messages from other chats are ignored):

| Command | What it does |
|---|---|
| `/start` | Enable trading. STATE becomes `SCAN`. The EA starts looking for setups. |
| `/stop` | Disable new entries. STATE becomes `STOPPED`. **Open positions are kept** and still managed (breakeven / TP / SL keep working). |
| `/status` | The bot replies with a dashboard snapshot: state, H1 bias, LONG/SHORT scores with breakdown, balance/equity, open P/L, trades today, daily P/L. |
| `/close` | Close the EA's open position on this chart (magic-number checked — it never touches other trades). |

## 5. Automatic messages from the EA

The bot messages you when:

- the EA loads, is started (`/start`) or stopped (`/stop`);
- a setup is entered — direction, lot, entry, SL, TP, score and the score breakdown;
- a position hits TP or SL (with P/L and daily P/L);
- the daily loss limit (3% of equity) is reached — no more trades that day.

## Troubleshooting

- **Bot never replies:** check the token (no extra spaces), the chat id, that you sent `/start` to the bot first, and that `https://api.telegram.org` is in the MT5 WebRequest allow-list. Check the MT5 Experts log — a failed call prints `Telegram send failed, HTTP ...`.
- **EA trades nothing:** normal if no setup scores ≥ 5/7. Check the dashboard: `ANALISIS` with a low score means it is waiting; `STOPPED` means send `/start`.
- **403 / 401 from Telegram:** the token is wrong or revoked — make a new bot with BotFather and update the input.
- **Token leaked:** revoke it immediately with BotFather (`/revoke`) and put the new token in the EA inputs.
