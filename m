From: =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
Subject: [PATCH v2 0/3] ASoC: cs35l41: Program PLL from DAI set_sysclk op
Date: Mon, 07 Dec 2026 01:33:59 +0100
Message-Id: <20261207-work-cs35l41-pll-v2-v2-0-da06f19d6e5c@dawidwrobel.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/33NQQ6DIBBA0auQWTsNoFLjyns0LhCwTkrFQINtD
 Hdv6gG6/Yv3D0gukkvQswOiy5QorNAzWTEwi17vDslCz0ByqYTkV9xDfKBJdesbgZv3mCWqWTe
 T0u1k5QwVgy26md6nehsrBgulV4ifc5LFr/73skCOXJu66XRbd50arN7J7jFMzl9MeMJYSvkCj
 934crwAAAA=
X-Change-ID: 20261207-work-cs35l41-pll-v2-6fa4b6a5bd2f
To: David Rhodes <david.rhodes@cirrus.com>, 
 Richard Fitzgerald <rf@opensource.cirrus.com>, 
 Charles Keepax <ckeepax@opensource.cirrus.com>, 
 Liam Girdwood <lgirdwood@gmail.com>, Mark Brown <broonie@kernel.org>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, patches@opensource.cirrus.com, 
 =?utf-8?q?Dawid_Wr=C3=B3bel?= <me@dawidwrobel.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2122; i=me@dawidwrobel.com;
 h=from:subject:message-id; bh=StiNBx9GqNxJgTixiFz9CX7CFJiKVN7NQHPQ328erzg=;
 b=owGbwMvMwCV2qrTGfeXVd28ZT6slMWSL/vv9NmzCsVjrOT/y9boq18WXPbQ9d2OS8wmHr8dbh
 BjupQaadpSyMIhxMciKKbLopQXtsQp++f3di9/hMHNYmUCGMHBxCsBERHkZGV7+2rTpSmKQZnPU
 V77Vb5WFRZe4nDzHnuso9qB4vmjEgnCG/5nt3ytv7Mlt1N3r1HA19+IM00MP683zIptCp+yS2vZ
 ZgQEA
X-Developer-Key: i=me@dawidwrobel.com; a=openpgp;
 fpr=B64A778E0E64049A70C831C8B7B81FA12B282A92
X-Endpoint-Received: by B4 Relay for me@dawidwrobel.com/default with auth_id=901
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The cs35l41 ASoC driver programs its PLL only from the component
set_sysclk op, whereas the DAI set_sysclk op leaves the PLL untouched
and configures only the FS monitor. As a result, a machine driver that
calls only snd_soc_dai_set_sysclk() on the codec DAI leaves the PLL at
its 32.768 kHz reset default, and the amplifier never finishes
powering up.

- Patch 1 moves the PLL setup into a helper; no functional change.
- Patch 2 programs the PLL from the DAI set_sysclk op as well.
- Patch 3 skips the PLL setup when the PLL already runs from the
  requested source and rate.

Patch 3 is separate because it changes behaviour on existing boards.
The Intel SOF and MT8189 machine drivers call both set_sysclk ops with
the same clock, so after patch 2 they relock the PLL twice per
hw_params, and patch 3 removes the second relock. It also stops the
relock when the AMD Van Gogh machine driver sets the same component
sysclk again. While I don't immediately see how this optimization
could negatively affect those platforms, I have no means of testing it,
so please drop if you think it's safer.

Tested on a Xiaomi Pad 5 Pro (SM8250) with eight CS35L41 on two TDM
links at a 12.288 MHz bit clock, whose (not yet upstream) machine
driver calls only snd_soc_dai_set_sysclk(): every amplifier powers up
and plays.

Signed-off-by: Dawid Wróbel <me@dawidwrobel.com>
---
Changes in v2:
- Patch 3: compare the PLL settings only when regmap_read() succeeds,
  and program the PLL as before when it fails (Sashiko).
- Link to v1: https://lore.kernel.org/r/20261207-work-cs35l41-pll-v2-v1-0-0ac348a53886@dawidwrobel.com

---
Dawid Wróbel (3):
      ASoC: cs35l41: Factor out PLL setup
      ASoC: cs35l41: Program PLL from DAI set_sysclk op
      ASoC: cs35l41: Skip PLL setup when PLL already runs

 sound/soc/codecs/cs35l41.c | 32 ++++++++++++++++++++++++++------
 1 file changed, 26 insertions(+), 6 deletions(-)
---
base-commit: 92c8b08bb15f44e23aa616700a380293a3eb0c35
change-id: 20261207-work-cs35l41-pll-v2-6fa4b6a5bd2f

Best regards,
-- 
Dawid Wróbel <me@dawidwrobel.com>

