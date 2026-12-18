From: Minase Ray <nemu1.2500.o.o@gmail.com>
Subject: [PATCH v2 0/3] pinctrl: mediatek: mt7623: Fix and sort the pull
 tables
Date: Fri, 18 Dec 2026 11:54:58 +0900
Message-Id: <20261218-mt7623-sort-pull-tables-v2-0-c82592633af8@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBBGr0Jm7RhaIj+uvIdhUdoRaoolnUI0h
 Ltb8AAuX/K+963AFCwxXLMVAi2WrX8lkKcM9KBePaE1iUHmshRS1DjGqpQFsg8Rp9k5jKpzxEg
 XqYwwua7zBtJ6CvSw76N8b3/Mc/ckHffcbgyWow+f43oRu/f/ZREosKlkUSSrNNrc+lFZd9Z+h
 Hbbti80Ne9R0AAAAA==
X-Change-ID: 20261218-mt7623-sort-pull-tables-e52ad1d0c809
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797562498; l=1926;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=XrBarXgJ2f3jPvytG8omhXCUpfCkfyTdM8wDW9VzCfA=;
 b=jrU48SsRW+pKfwcvN2uzi+/CXkTWfKGUtHyG5QKxy8/iZZhRjWwQTQU2EACiYS5U6zxdkFiVL
 fJyF0fWBo98DBtIKZ5FtdTNWBrfYUggzWPvvCRgFTq8o/9zn2bd+6I9
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PUPD, R1 and R0 tables of the MT7623 driver are not sorted by pin
number, so the binary search in mtk_hw_pin_field_lookup() cannot find
pins 105 to 121. Some entries also point to the wrong bits.

Patch 1 fixes the wrong entries and patch 2 sorts the tables. Patch 1
has to come first, because sorting makes the wrong entries of pins 108
to 110 reachable. Patch 3 fixes the same wrong entries in the MT2701
driver, which is the driver that mt7623.dtsi uses.

Pins 119 to 121 and 261 also do not follow the PUPD, R1, R0, SMT layout
in the MT7623 driver, but there the SMT table looks wrong, not the pull
tables. This series leaves them alone.

Only compile tested. Prepared with the help of Claude Code.

Changes in v2:
- Add patch 1, which fixes the wrong entries before the tables are
  sorted. The Sashiko review of v1 pointed out that v1 alone makes pin
  110 write to the wrong register:
  https://sashiko.dev/#/patchset/20261218-mt7623-sort-pull-tables-v1-1-972332186dcd@gmail.com?part=1
- Patch 2 is the v1 patch, rebased on patch 1. Its commit message only
  gains a note that it depends on patch 1.
- Add patch 3 for the MT2701 driver.
- Link to v1: https://patch.msgid.link/20261218-mt7623-sort-pull-tables-v1-1-972332186dcd@gmail.com

Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
Minase Ray (3):
      pinctrl: mediatek: mt7623: Fix pull settings of some MSDC pins
      pinctrl: mediatek: mt7623: Sort the PUPD, R0 and R1 tables
      pinctrl: mediatek: mt2701: Fix pull settings of some MSDC pins

 drivers/pinctrl/mediatek/pinctrl-mt2701.c | 10 ++--
 drivers/pinctrl/mediatek/pinctrl-mt7623.c | 86 +++++++++++++++----------------
 2 files changed, 48 insertions(+), 48 deletions(-)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261218-mt7623-sort-pull-tables-e52ad1d0c809

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

